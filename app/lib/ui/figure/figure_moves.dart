import 'dart:math' as math;

import 'package:mutant_core/mutant_core.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Joint nodes of a figure GLB (PLAN-KOLEKCE §6.1):
/// `Root > Torso > {Head, Front.L, Front.R, Back.L, Back.R, Tail, Extra.L, Extra.R}`.
/// Each origin sits in its joint; the figure faces +Z and its left is +X.
abstract final class FigureJoints {
  static const root = 'Root';
  static const torso = 'Torso';
  static const head = 'Head';
  static const tail = 'Tail';
  static const limbs = [
    head,
    'Front.L',
    'Front.R',
    'Back.L',
    'Back.R',
    tail,
    'Extra.L',
    'Extra.R',
  ];
  static const all = [root, torso, ...limbs];
}

/// Offset of one joint from its rest pose.
class JointPose {
  JointPose({
    vm.Quaternion? rotation,
    vm.Vector3? offset,
    this.scale = 1,
    this.spread = 0,
  }) : rotation = rotation ?? vm.Quaternion.identity(),
       offset = offset ?? vm.Vector3.zero();

  /// Rotation about the joint.
  final vm.Quaternion rotation;

  /// Added to the rest position.
  final vm.Vector3 offset;
  final double scale;

  /// Pushes the joint away from its parent: position = rest * (1 + spread).
  final double spread;

  /// Within a hair of the rest pose.
  bool get isRest =>
      spread.abs() < 1e-5 &&
      (scale - 1).abs() < 1e-5 &&
      offset.length < 1e-5 &&
      1 - rotation.w.abs() < 1e-6;

  /// [other] applied on top of this pose.
  JointPose then(JointPose other) => JointPose(
    rotation: rotation * other.rotation,
    offset: offset + other.offset,
    scale: scale * other.scale,
    spread: spread + other.spread,
  );
}

/// Moves as rotations about the joints (§6.2). They are code, not baked
/// clips, so one set drives every figure. M4 has one base move per slot plus
/// `idle`, `assemble` and `cheer`; any other move falls back to its slot's base.
abstract final class FigureMoves {
  static const baseMove = {
    Slot.head: 'roar',
    Slot.torso: 'puff',
    Slot.front: 'slash',
    Slot.back: 'hop',
    Slot.tail: 'whip',
    Slot.extra: 'flap',
  };

  static const durations = {
    'roar': 1.4,
    'puff': 1.4,
    'slash': 1.2,
    'hop': 1.1,
    'whip': 1.3,
    'flap': 1.5,
    'cheer': 1.8,
    'assemble': 1.5,
  };

  /// The move a figure plays for [move] in [slot]: itself when known, else
  /// the slot's base move.
  static String resolve(Slot? slot, String move) {
    if (durations.containsKey(move)) return move;
    return baseMove[slot] ?? 'cheer';
  }

  static double duration(String move) => durations[move] ?? 0;

  static vm.Quaternion _rx(double a) =>
      vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), a);
  static vm.Quaternion _ry(double a) =>
      vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), a);
  static vm.Quaternion _rz(double a) =>
      vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), a);

  /// 0 → 1 → 0 over the move, smooth at both ends.
  static double _bell(double p) =>
      math.pow(math.sin(math.pi * p), 2).toDouble();

  /// Looping rest motion at [t] seconds.
  static Map<String, JointPose> idle(double t) {
    final breathe = math.sin(t * 2.0);
    return {
      FigureJoints.torso: JointPose(scale: 1 + 0.012 * breathe),
      FigureJoints.head: JointPose(rotation: _ry(0.12 * math.sin(t * 1.3))),
      FigureJoints.tail: JointPose(rotation: _ry(0.22 * math.sin(t * 1.9))),
      'Front.L': JointPose(rotation: _rx(-0.06 * breathe)),
      'Front.R': JointPose(rotation: _rx(-0.06 * breathe)),
      'Extra.L': JointPose(rotation: _rz(0.08 * math.sin(t * 2.6))),
      'Extra.R': JointPose(rotation: _rz(-0.08 * math.sin(t * 2.6))),
    };
  }

  /// Pose of [move] at [t] seconds since it started; empty once it is over.
  static Map<String, JointPose> pose(String move, double t) {
    final d = duration(move);
    if (d == 0 || t < 0 || t >= d) return const {};
    final p = t / d;
    final b = _bell(p);
    switch (move) {
      case 'roar':
        // Head throws back, then shakes.
        return {
          FigureJoints.head: JointPose(
            rotation: _rx(-0.45 * b) * _ry(0.18 * b * math.sin(p * 30)),
          ),
          FigureJoints.torso: JointPose(rotation: _rx(-0.08 * b)),
        };
      case 'puff':
        return {FigureJoints.torso: JointPose(scale: 1 + 0.16 * b)};
      case 'slash':
        // Both arms swing up in front, then chop down.
        final swing = -1.3 * math.sin(math.pi * p) * (p < 0.6 ? 1 : 1.2);
        return {
          'Front.L': JointPose(rotation: _rx(swing)),
          'Front.R': JointPose(rotation: _rx(swing * 0.9)),
          FigureJoints.torso: JointPose(
            rotation: _ry(0.15 * math.sin(2 * math.pi * p)),
          ),
        };
      case 'hop':
        return _hop(p, 0.22);
      case 'whip':
        return {
          FigureJoints.tail: JointPose(
            rotation: _ry(0.9 * b * math.sin(p * 4 * math.pi)),
          ),
          FigureJoints.torso: JointPose(
            rotation: _ry(-0.1 * b * math.sin(p * 4 * math.pi)),
          ),
        };
      case 'flap':
        final up = 0.7 * b * math.sin(p * 6 * math.pi);
        return {
          'Extra.L': JointPose(rotation: _rz(up)),
          'Extra.R': JointPose(rotation: _rz(-up)),
          FigureJoints.root: JointPose(offset: vm.Vector3(0, 0.05 * b, 0)),
        };
      case 'cheer':
        final arms = -2.3 * b;
        final wave = 0.25 * b * math.sin(p * 8 * math.pi);
        return {
          ..._hop(p, 0.12),
          'Front.L': JointPose(rotation: _rx(arms) * _rz(wave)),
          'Front.R': JointPose(rotation: _rx(arms) * _rz(-wave)),
          'Extra.L': JointPose(
            rotation: _rz(0.5 * b * math.sin(p * 6 * math.pi)),
          ),
          'Extra.R': JointPose(
            rotation: _rz(-0.5 * b * math.sin(p * 6 * math.pi)),
          ),
          FigureJoints.tail: JointPose(
            rotation: _ry(0.5 * b * math.sin(p * 6 * math.pi)),
          ),
        };
      case 'assemble':
        // Limbs fly in one after another and click into their joints.
        final out = <String, JointPose>{};
        for (final (i, name) in FigureJoints.limbs.indexed) {
          final start = i * 0.06;
          final q = ((p - start) / 0.55).clamp(0.0, 1.0);
          final e = 1 - math.pow(1 - q, 3).toDouble();
          out[name] = JointPose(
            spread: 1.6 * (1 - e),
            rotation: _ry((1 - e) * (i.isEven ? 1.2 : -1.2)),
          );
        }
        final land = (p / 0.3).clamp(0.0, 1.0);
        out[FigureJoints.torso] = JointPose(
          offset: vm.Vector3(0, 0.4 * math.pow(1 - land, 2).toDouble(), 0),
        );
        return out;
    }
    return const {};
  }

  static Map<String, JointPose> _hop(double p, double height) {
    // Crouch, jump, land: legs fold back on the way up.
    final air = p < 0.2
        ? 0.0
        : (p > 0.85 ? 0.0 : math.sin(math.pi * (p - 0.2) / 0.65));
    final crouch = p < 0.2
        ? math.sin(math.pi * p / 0.2)
        : (p > 0.85 ? math.sin(math.pi * (p - 0.85) / 0.15) : 0.0);
    return {
      FigureJoints.root: JointPose(
        offset: vm.Vector3(0, height * air - 0.03 * crouch, 0),
      ),
      'Back.L': JointPose(rotation: _rx(0.5 * air)),
      'Back.R': JointPose(rotation: _rx(0.5 * air)),
      FigureJoints.torso: JointPose(scale: 1 - 0.05 * crouch),
    };
  }
}
