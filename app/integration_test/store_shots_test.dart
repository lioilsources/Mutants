// Store screenshots (tools/store_shots/shoot.sh): runs the real app – the
// setup screen, a bot game as with MUTANT_DEMO, the collection it filled – and
// prints `SHOT <name>` whenever a screen is ready; the script then captures
// the simulator. Nothing here is part of the app build.
//
// Names: 01-table-*, 02-reveal-*, 03-collection, 04-moves-*, 05-seal-*,
// 06-setup. Several candidates per scene; tools/store_shots/scenes.json picks
// the one that goes to the store.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mutant/app.dart';
import 'package:mutant/host/local_host.dart';
import 'package:mutant/host/seat.dart';
import 'package:mutant/services/bestiary_store.dart';
import 'package:mutant/services/engine_loader.dart';
import 'package:mutant/services/game_assets.dart';
import 'package:mutant/theme.dart';
import 'package:mutant/ui/collection/collection_screen.dart';
import 'package:mutant/ui/table/table_screen.dart';
import 'package:mutant/ui/widgets/tablet_scale.dart';
import 'package:mutant_core/mutant_core.dart';

/// Hatched creatures to wait for before the collection is shot.
const _hatchTarget = int.fromEnvironment('SHOTS_HATCHES', defaultValue: 10);

/// Upper bound of the bot game in minutes.
const _gameMinutes = int.fromEnvironment('SHOTS_MINUTES', defaultValue: 14);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('store screenshots', (tester) async {
    final engine = await loadEngineFromBundle();
    GameAssets.instance = await loadGameAssets();
    // A fresh bestiary every run; the simulator's saved one stays untouched.
    final store = BestiaryStore.inMemory();

    // 06 – setup: players and bots.
    await tester.pumpWidget(MutantApp(engine: engine, store: store));
    await _settle(4);
    await tester.tap(find.text('Přidat hráče'));
    await _settle(1);
    await _shot('06-setup');

    // 01, 02, 05 – a bot game (= MUTANT_DEMO): table, reveals, seals.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildMutantTheme(),
        // As in MutantApp: tablets get the scaled phone layout.
        builder: (context, child) => TabletScale(child: child!),
        home: TableScreen(
          engine: engine,
          store: store,
          seats: const [SeatMode.hasty, SeatMode.careful, SeatMode.passer],
          demo: true,
        ),
      ),
    );
    final host =
        (tester.state(find.byType(TableScreen)) as dynamic).host as GameHost;
    await _playGame(host);

    // 03 – the collection the game filled.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildMutantTheme(),
        // As in MutantApp: tablets get the scaled phone layout.
        builder: (context, child) => TabletScale(child: child!),
        home: CollectionScreen(store: store, engine: engine),
      ),
    );
    await _settle(3);
    await _shot('03-collection');

    // 04 – an owned 3D figure plays its moves in the shelf detail.
    final progress = CollectionProgress(engine.collection!, store.bestiary);
    final owned = [
      for (final s in progress.shelves)
        if (s.state == ShelfState.owned &&
            GameAssets.instance.art.model(s.mutant.id) != null)
          s.mutant.id,
    ];
    for (final id in owned.take(3)) {
      final tile = find.byKey(ValueKey('shelf-$id'));
      await tester.scrollUntilVisible(
        tile,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await _settle(1);
      await tester.tap(tile);
      await _settle(4); // the 3D model loads
      final chips = find.byType(ActionChip);
      for (final i in [2, 3, 5]) {
        if (i >= chips.evaluate().length) continue;
        // The capture lags stdout by a few seconds, so the move is replayed
        // until it surely has been taken.
        _print('SHOT 04-moves-$id-$i');
        for (var k = 0; k < 8; k++) {
          await tester.tap(chips.at(i));
          await Future<void>.delayed(const Duration(milliseconds: 700));
        }
        await _settle(1);
      }
      await tester.pageBack();
      await _settle(2);
    }
    _print('SHOTS_DONE');
    await tester.pumpWidget(const SizedBox.shrink());
  }, timeout: const Timeout(Duration(minutes: _gameMinutes + 10)));
}

/// Watches the bot game and asks for shots of the table mid-build and of
/// reveals (sealed or slimy ones as 05).
Future<void> _playGame(GameHost host) async {
  final end = DateTime.now().add(const Duration(minutes: _gameMinutes));
  var tables = 0;
  var lastTableHatch = -1;
  var plainReveals = 0;
  var specialReveals = 0;
  String? revealId;
  var revealStart = DateTime.now();
  final revealShots = <int>{};

  while (DateTime.now().isBefore(end)) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final state = host.state;
    final pending = host.pendingHatch;

    if (pending == null) {
      revealId = null;
      if (host.state.hatchedCount >= _hatchTarget &&
          specialReveals > 0 &&
          tables >= 3) {
        break;
      }
      final hand = state.players[host.viewedSeat].hand.length;
      if (tables < 6 &&
          state.hatchedCount != lastTableHatch &&
          state.silhouette.slots.length >= 3 &&
          state.silhouette.slots.length <= 5 &&
          hand >= 3 &&
          state.hazard == null) {
        lastTableHatch = state.hatchedCount;
        tables++;
        _print('SHOT 01-table-$tables');
        await Future<void>.delayed(const Duration(milliseconds: 600));
      }
      continue;
    }

    if (pending.mutantId == null || pending.premature) continue;
    if (revealId != pending.id) {
      revealId = pending.id;
      revealStart = DateTime.now();
      revealShots.clear();
    }
    final special = pending.seal != null || pending.wildSlots.isNotEmpty;
    final kind = special ? '05-seal' : '02-reveal';
    final n = special ? specialReveals + 1 : plainReveals + 1;
    if (!special && plainReveals >= 4) continue;
    if (special && specialReveals >= 4) continue;
    final t = DateTime.now().difference(revealStart).inMilliseconds;
    // Collect + assemble + turn take 5 s, then each part plays a move
    // (the in-between times catch a move with its caption for 04).
    for (final at in [6000, 6700, 7400, 8100, 8800, 9500, 10200, 14000]) {
      if (t >= at && revealShots.add(at)) {
        _print('SHOT $kind-$n-$at');
        if (at == 14000) {
          special ? specialReveals++ : plainReveals++;
        }
      }
    }
  }
}

Future<void> _settle(int seconds) =>
    Future<void>.delayed(Duration(seconds: seconds));

/// Static screens: the script reads stdout with a delay of a few seconds,
/// so the screen is held long enough for the capture.
Future<void> _shot(String name) async {
  _print('SHOT $name');
  await _settle(8);
}

// ignore: avoid_print
void _print(String line) => print(line);
