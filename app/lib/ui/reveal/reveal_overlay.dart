import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mutant_core/mutant_core.dart';

import '../../host/local_host.dart';
import '../../services/bestiary_store.dart';
import '../../services/share_figure.dart';
import '../../services/game_assets.dart';
import '../../theme.dart';
import '../figure/element_particles.dart';
import '../figure/figure_effects.dart';
import '../figure/figure_view.dart';
import '../hand/card_face.dart';
import '../hatch/creature_card.dart';
import '../hatch/rename_dialog.dart';

enum RevealPhase { collect, assemble, turn, show, free }

/// Reveal of a collection mutant (PLAN-KOLEKCE §5.3). The game clock is
/// stopped while it runs; a tap skips to the next step.
class RevealOverlay extends StatefulWidget {
  const RevealOverlay({
    super.key,
    required this.record,
    required this.mutant,
    required this.host,
    required this.store,
  });

  final CreatureRecord record;
  final MutantDef mutant;
  final GameHost host;
  final BestiaryStore store;

  static const collectMs = 1500;
  static const assembleMs = 1500;
  static const turnMs = 2000;
  static const moveMs = 1350;

  @override
  State<RevealOverlay> createState() => _RevealOverlayState();
}

class _RevealOverlayState extends State<RevealOverlay>
    with SingleTickerProviderStateMixin {
  final _figure = FigureController();
  late final AnimationController _clock = AnimationController(vsync: this);
  RevealPhase _phase = RevealPhase.collect;
  Timer? _timer;
  int _shownSlot = -1;
  double _dragTurn = 0;

  /// The part whose move plays now and how many moves played so far; a new
  /// count restarts the element particles.
  Slot? _playing;
  int _plays = 0;

  /// The figure on its pedestal, captured for sharing.
  final _stageKey = GlobalKey();

  ElementType? get _sealElement => switch (record.seal) {
    final id? => widget.host.catalog[id].element,
    null => null,
  };

  CreatureRecord get record => widget.record;
  bool get halfBaked => record.premature;

  @override
  void initState() {
    super.initState();
    _enter(RevealPhase.collect);
  }

  void _enter(RevealPhase phase) {
    _timer?.cancel();
    setState(() {
      _phase = phase;
      _shownSlot = -1;
    });
    final ms = switch (phase) {
      RevealPhase.collect => RevealOverlay.collectMs,
      RevealPhase.assemble => RevealOverlay.assembleMs,
      RevealPhase.turn => RevealOverlay.turnMs,
      RevealPhase.show || RevealPhase.free => 0,
    };
    if (ms > 0) {
      _clock
        ..duration = Duration(milliseconds: ms)
        ..forward(from: 0);
      _timer = Timer(Duration(milliseconds: ms), _next);
    } else if (phase == RevealPhase.show) {
      _showSlot(0);
    } else {
      _figure.cheer();
    }
  }

  void _showSlot(int index) {
    if (!mounted) return;
    if (index >= Slot.values.length) return _enter(RevealPhase.free);
    final slot = Slot.values[index];
    setState(() => _shownSlot = index);
    _playPart(slot);
    _timer = Timer(
      const Duration(milliseconds: RevealOverlay.moveMs),
      () => _showSlot(index + 1),
    );
  }

  String _partOf(Slot slot) => widget.mutant.parts[slot]!;

  /// Plays [slot]'s move with a burst of its part's element.
  void _playPart(Slot slot) {
    setState(() {
      _playing = slot;
      _plays++;
    });
    _figure.play(slot, _moveOf(slot));
  }

  ElementType? _elementOf(Slot slot) =>
      widget.host.catalog[_partOf(slot)].element ?? record.element;

  String _moveOf(Slot slot) => GameAssets.instance.moveOf(_partOf(slot), slot);

  void _next() {
    if (!mounted) return;
    final next = switch (_phase) {
      RevealPhase.collect => RevealPhase.assemble,
      RevealPhase.assemble => RevealPhase.turn,
      RevealPhase.turn => halfBaked ? RevealPhase.free : RevealPhase.show,
      RevealPhase.show || RevealPhase.free => RevealPhase.free,
    };
    if (next != _phase) _enter(next);
  }

  Future<void> _rename() async {
    final name = await showRenameDialog(context, record.name);
    if (name == null) return;
    widget.store.rename(record.id, name);
    widget.host.renamePendingHatch(name);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clock.dispose();
    _figure.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _phase == RevealPhase.free ? null : _next,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: MutantColors.night.withValues(alpha: 0.94),
          image: switch (GameAssets.instance.art.backdrop('reveal_stage')) {
            final path? => DecorationImage(
              image: AssetImage(path),
              fit: BoxFit.cover,
              opacity: 0.55,
            ),
            null => null,
          },
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final figureSize = math.min(
                box.maxWidth - 48,
                box.maxHeight * 0.46,
              );
              return Column(
                children: [
                  const SizedBox(height: 12),
                  Text(switch (_phase) {
                    RevealPhase.collect => 'Líhne se…',
                    _ when halfBaked => 'Nedopečený!',
                    _ => 'Vylíhl se!',
                  }, style: text.displaySmall),
                  Expanded(
                    child: Center(
                      child: _phase == RevealPhase.collect
                          ? _CollectCards(
                              record: record,
                              host: widget.host,
                              clock: _clock,
                            )
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              child: _stage(figureSize),
                            ),
                    ),
                  ),
                  _caption(text),
                  if (_phase == RevealPhase.free) _freeControls(),
                  if (_phase != RevealPhase.free)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text(
                        'Ťukni pro přeskočení',
                        style: text.bodySmall,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _stage(double size) {
    final look = halfBaked ? FigureLook.grey : FigureLook.painted;
    Widget figure = FigureView(
      key: const ValueKey('reveal-figure'),
      mutant: widget.mutant,
      catalog: widget.host.catalog,
      look: look,
      controller: _figure,
      size: size,
      startWith: 'assemble',
      sealElement: halfBaked ? null : _sealElement,
      slime: halfBaked ? 0 : record.wildSlots.length,
    );
    // A 3D figure turns and takes drags itself; only scale and fade here.
    final is3d = FigureView.uses3d(widget.mutant.id, _figure, look);
    figure = AnimatedBuilder(
      animation: _clock,
      child: figure,
      builder: (context, child) {
        var scale = 1.0;
        var turn = is3d ? 0.0 : _dragTurn;
        var opacity = 1.0;
        if (_phase == RevealPhase.assemble) {
          final t = Curves.easeOutBack.transform(_clock.value);
          scale = 0.3 + 0.7 * t;
          opacity = _clock.value.clamp(0, 1);
        } else if (_phase == RevealPhase.turn && !is3d) {
          turn = Curves.easeInOut.transform(_clock.value) * 2 * math.pi;
        }
        return Opacity(
          opacity: opacity,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(turn)
              ..scaleByDouble(scale, scale, 1, 1),
            child: child,
          ),
        );
      },
    );
    if (_phase == RevealPhase.free && !is3d) {
      figure = GestureDetector(
        onHorizontalDragUpdate: (d) =>
            setState(() => _dragTurn += d.delta.dx / size * math.pi),
        onHorizontalDragEnd: (_) => setState(() => _dragTurn = 0),
        child: figure,
      );
    }
    final playing = _playing;
    // The figure's feet sink into the pedestal top, so it stands on it
    // instead of floating above it.
    final pedestalHeight = Pedestal.heightFor(size * 0.8);
    final sink = size * Pedestal.footSink;
    final stage = Stack(
      alignment: Alignment.bottomCenter,
      children: [
        if (_phase != RevealPhase.assemble)
          Pedestal(
            rarity: halfBaked ? null : record.rarity,
            width: size * 0.8,
            rim: halfBaked ? null : _sealElement,
          ),
        Padding(
          padding: EdgeInsets.only(bottom: pedestalHeight - sink),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (playing != null &&
                  !halfBaked &&
                  (_phase == RevealPhase.show || _phase == RevealPhase.free))
                ElementParticles(
                  key: ValueKey('particles-$_plays'),
                  element: _elementOf(playing),
                  size: size,
                ),
              figure,
            ],
          ),
        ),
      ],
    );
    return RepaintBoundary(key: _stageKey, child: stage);
  }

  Future<void> _share(BuildContext button) async {
    final box = button.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    // Pose the figure facing front for a frame or two before the capture.
    _figure.still.value = true;
    try {
      await WidgetsBinding.instance.endOfFrame;
      await WidgetsBinding.instance.endOfFrame;
      await ShareFigure.share(
        boundary: _stageKey,
        name: record.name,
        subtitle: widget.host.engine.names.rarityLabel(record.rarity),
        origin: origin,
      );
    } finally {
      if (mounted) _figure.still.value = false;
    }
  }

  Widget _caption(TextTheme text) {
    final names = widget.host.engine.names;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: KeyedSubtree(
        key: ValueKey('$_phase-$_shownSlot'),
        child: switch (_phase) {
          RevealPhase.collect ||
          RevealPhase.assemble => const SizedBox(height: 72),
          RevealPhase.show when _shownSlot >= 0 => SizedBox(
            height: 72,
            child: Text(
              GameAssets.instance.moveLabel(_partOf(Slot.values[_shownSlot])),
              style: text.headlineSmall?.copyWith(color: MutantColors.hint),
            ),
          ),
          _ => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                Text(record.name, style: text.headlineSmall),
                const SizedBox(height: 4),
                if (halfBaked)
                  Text(
                    'Nestihli jsme ho dopéct – zkuste ho postavit celého',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium,
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RarityPips(
                        rarity: record.rarity,
                        color: MutantColors.chalk,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        names.rarityLabel(record.rarity),
                        style: text.titleSmall,
                      ),
                    ],
                  ),
                if (record.wildSlots.isNotEmpty && !halfBaked)
                  Text(
                    'Slizový lesk: postavený s mutagenem',
                    style: text.bodySmall?.copyWith(color: SlimeGloss.slime),
                  ),
                const SizedBox(height: 4),
                Text(
                  'Tvůrci: ${record.creators.map((c) => c.name).join(', ')}',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
        },
      ),
    );
  }

  Widget _freeControls() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        children: [
          if (!halfBaked)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                for (final slot in Slot.values)
                  ActionChip(
                    label: Text(GameAssets.instance.moveLabel(_partOf(slot))),
                    onPressed: () => _playPart(slot),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _rename,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: const Text('Přejmenovat'),
                ),
              ),
              const SizedBox(width: 8),
              if (!halfBaked)
                Builder(
                  builder: (button) => IconButton.outlined(
                    key: const ValueKey('share-figure'),
                    tooltip: 'Sdílet obrázek',
                    onPressed: () => _share(button),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(52, 52),
                    ),
                    icon: const Icon(Icons.ios_share),
                  ),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: widget.host.acknowledgeHatch,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: const Text('Další mutant'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Step 1: the cards from the silhouette fly into the incubator, then a flash.
class _CollectCards extends StatelessWidget {
  const _CollectCards({
    required this.record,
    required this.host,
    required this.clock,
  });

  final CreatureRecord record;
  final GameHost host;
  final Animation<double> clock;

  @override
  Widget build(BuildContext context) {
    final ids = [for (final slot in Slot.values) ...?record.parts[slot]];
    return LayoutBuilder(
      builder: (context, box) => AnimatedBuilder(
        animation: clock,
        builder: (context, _) {
          final t = Curves.easeInCubic.transform(
            (clock.value / 0.8).clamp(0, 1),
          );
          final flash = ((clock.value - 0.75) / 0.25).clamp(0.0, 1.0);
          return Stack(
            alignment: Alignment.center,
            children: [
              for (final (i, id) in ids.indexed)
                Transform.translate(
                  offset: Offset.fromDirection(
                    i / ids.length * 2 * math.pi - math.pi / 2,
                    (1 - t) * math.min(box.maxWidth, box.maxHeight) * 0.34,
                  ),
                  child: Transform.scale(
                    scale: 1 - 0.6 * t,
                    child: CardFace(
                      def: host.catalog[id],
                      catalog: host.catalog,
                      width: 72,
                    ),
                  ),
                ),
              Opacity(
                opacity: math.sin(flash * math.pi),
                child: Container(
                  width: box.maxWidth * 0.8,
                  height: box.maxWidth * 0.8,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [MutantColors.chalk, Color(0x00F4EEFF)],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Podstavec: its colour is the rarity; null = unpainted grey.
class Pedestal extends StatelessWidget {
  const Pedestal({
    super.key,
    required this.rarity,
    required this.width,
    this.rim,
  });

  final Rarity? rarity;
  final double width;

  /// Seal element: a glowing rim in its colour (PLAN-KOLEKCE §3.4).
  final ElementType? rim;

  static double heightFor(double width) => width * 0.12;

  /// How far a figure's feet sink into the pedestal top, as a share of the
  /// figure size; 3D framing leaves a gap of about 4 % under the feet.
  static const footSink = 0.045;

  static Color colorOf(Rarity? rarity) => switch (rarity) {
    null => const Color(0xFF8E87A3),
    Rarity.common => const Color(0xFFB9ACD9),
    Rarity.uncommon => const Color(0xFF6EE7B7),
    Rarity.rare => const Color(0xFF42A5F5),
    Rarity.epic => const Color(0xFFB57BFF),
    Rarity.legendary => const Color(0xFFFFC94A),
    Rarity.mythic => const Color(0xFFFF7EB6),
  };

  @override
  Widget build(BuildContext context) {
    final color = colorOf(rarity);
    return Container(
      width: width,
      height: heightFor(width),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.all(
          Radius.elliptical(width / 2, width * 0.06),
        ),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color, Color.lerp(color, MutantColors.ink, 0.5)!],
        ),
        border: rim == null
            ? null
            : Border.all(
                color: MutantColors.element(rim),
                width: math.max(2, width * 0.015),
              ),
        boxShadow: rim == null
            ? null
            : [
                BoxShadow(
                  color: MutantColors.element(rim).withValues(alpha: 0.6),
                  blurRadius: width * 0.06,
                ),
              ],
      ),
    );
  }
}
