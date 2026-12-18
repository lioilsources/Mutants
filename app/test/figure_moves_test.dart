import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mutant_core/mutant_core.dart';
import 'package:mutant/services/game_assets.dart';
import 'package:mutant/ui/figure/figure_moves.dart';

void main() {
  test('every slot has a base move with a duration', () {
    for (final slot in Slot.values) {
      final move = FigureMoves.baseMove[slot]!;
      expect(FigureMoves.duration(move), greaterThan(0), reason: move);
    }
  });

  test('unknown moves fall back to the slot base move', () {
    expect(FigureMoves.resolve(Slot.head, 'nope'), 'roar');
    expect(FigureMoves.resolve(Slot.extra, ''), 'flap');
    expect(FigureMoves.resolve(Slot.tail, 'whip'), 'whip');
    expect(FigureMoves.resolve(Slot.torso, 'cheer'), 'cheer');
  });

  test('every move of the vocabulary has its own motion', () {
    final json =
        jsonDecode(File('../mutant_core/assets/moves.json').readAsStringSync())
            as Map<String, dynamic>;
    final moves = (json['moves'] as Map<String, dynamic>).keys.toList();
    expect(moves, hasLength(30));
    for (final move in moves) {
      expect(FigureMoves.resolve(Slot.head, move), move);
      final d = FigureMoves.duration(move);
      final moving = [0.2, 0.35, 0.5, 0.65].any(
        (f) => FigureMoves.pose(move, d * f).values.any((j) => !j.isRest),
      );
      expect(moving, isTrue, reason: move);
    }
  });

  test('moves start and end at rest, so they chain without jumps', () {
    for (final move in FigureMoves.durations.keys) {
      if (move == 'assemble') continue;
      final d = FigureMoves.duration(move);
      for (final t in [0.0, d - 1e-5]) {
        for (final MapEntry(:key, :value) in FigureMoves.pose(
          move,
          t,
        ).entries) {
          expect(value.isRest, isTrue, reason: '$move $key at $t');
        }
      }
      expect(FigureMoves.pose(move, d), isEmpty, reason: move);
    }
  });

  test('assemble starts spread apart and ends assembled', () {
    final first = FigureMoves.pose('assemble', 0);
    expect(first['Head']!.spread, greaterThan(1));
    final last = FigureMoves.pose(
      'assemble',
      FigureMoves.duration('assemble') - 1e-4,
    );
    for (final MapEntry(:key, :value) in last.entries) {
      expect(value.spread, lessThan(0.01), reason: key);
      expect(value.offset.length, lessThan(0.01), reason: key);
    }
  });

  test('wings flap mirrored', () {
    final pose = FigureMoves.pose('flap', 0.2);
    final l = pose['Extra.L']!.rotation;
    final r = pose['Extra.R']!.rotation;
    expect(l.z, closeTo(-r.z, 1e-9));
    expect(l.z.abs(), greaterThan(0.01));
  });

  test('a figure has a 3D model only when its cooked GLB is bundled', () {
    final art = ArtIndex(['assets/figures/drakobot/model/figure.glb']);
    expect(art.model('drakobot'), 'assets/figures/drakobot/model/figure.glb');
    expect(art.model('zralobot'), isNull);
  });
}
