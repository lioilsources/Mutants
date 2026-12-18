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
/// clips, so one set drives every figure: the whole vocabulary of
/// `moves.json` plus `idle`, `assemble` and `cheer`. A move missing here falls
/// back to its slot's base move.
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
    'howl': 1.4,
    'chomp': 1.0,
    'headspin': 1.2,
    'headbutt': 1.1,
    'scan': 1.3,
    'hide': 1.3,
    'wobble': 1.3,
    'snap': 1.1,
    'drill': 1.3,
    'clap': 1.2,
    'pound': 1.2,
    'stomp': 1.2,
    'roll': 1.3,
    'scuttle': 1.2,
    'sting': 1.1,
    'smash': 1.1,
    'fan': 1.3,
    'wag': 1.1,
    'splash': 1.1,
    'hover': 1.4,
    'charge': 1.1,
    'slice': 1.3,
    'beam': 1.3,
    'bristle': 1.2,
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

  /// 0 → 1 with zero slope at both ends.
  static double _smooth(double p) => p * p * (3 - 2 * p);

  /// A half-sine pulse over [from]..[to], zero outside it.
  static double _pulse(double p, double from, double to) =>
      p <= from || p >= to ? 0 : math.sin(math.pi * (p - from) / (to - from));

  /// Wind up over the first [split] of the move, then strike: negative
  /// while winding up, positive while striking, zero at both ends.
  static double _windup(double p, double split, double back) =>
      -back * _pulse(p, 0, split) + _pulse(p, split, 1);

  static vm.Vector3 _v(double x, double y, double z) => vm.Vector3(x, y, z);

  static Map<String, JointPose> _pair(
    String side,
    vm.Quaternion left,
    vm.Quaternion right,
  ) => {
    '$side.L': JointPose(rotation: left),
    '$side.R': JointPose(rotation: right),
  };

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
      // Head (§6.2).
      case 'howl':
        // Muzzle up to the moon, held with a tremble.
        final up =
            _smooth((p / 0.3).clamp(0, 1)) *
            _smooth(((1 - p) / 0.25).clamp(0, 1));
        return {
          FigureJoints.head: JointPose(
            rotation: _rx(-0.75 * up + 0.04 * up * math.sin(p * 40)),
          ),
          FigureJoints.torso: JointPose(rotation: _rx(-0.12 * up)),
        };
      case 'chomp':
        // Three quick bites forward.
        final bite = b * math.sin(p * 3 * math.pi).abs();
        return {
          FigureJoints.head: JointPose(
            rotation: _rx(0.35 * bite),
            offset: _v(0, 0, 0.04 * bite),
          ),
        };
      case 'headspin':
        return {
          FigureJoints.head: JointPose(rotation: _ry(2 * math.pi * _smooth(p))),
        };
      case 'headbutt':
        final w = _windup(p, 0.45, 0.6);
        return {
          FigureJoints.head: JointPose(rotation: _rx(0.5 * w)),
          FigureJoints.torso: JointPose(rotation: _rx(0.18 * w)),
          FigureJoints.root: JointPose(offset: _v(0, 0, 0.08 * w)),
        };
      case 'scan':
        return {
          FigureJoints.head: JointPose(
            rotation: _ry(0.65 * b * math.sin(p * 4 * math.pi)),
            scale: 1 + 0.06 * b * math.sin(p * 8 * math.pi).abs(),
          ),
        };
      // Torso.
      case 'hide':
        // Everything tucks into the shell, waits, pops back out.
        final tuck =
            _smooth((p / 0.25).clamp(0, 1)) *
            _smooth(((1 - p) / 0.25).clamp(0, 1));
        return {
          for (final limb in FigureJoints.limbs)
            limb: JointPose(spread: -0.45 * tuck, scale: 1 - 0.25 * tuck),
          FigureJoints.torso: JointPose(scale: 1 - 0.05 * tuck),
          FigureJoints.root: JointPose(offset: _v(0, -0.04 * tuck, 0)),
        };
      case 'wobble':
        final rock = b * math.sin(p * 4 * math.pi);
        return {
          FigureJoints.root: JointPose(rotation: _rz(0.16 * rock)),
          FigureJoints.head: JointPose(rotation: _rz(-0.12 * rock)),
          ..._pair('Front', _rz(0.3 * rock), _rz(0.3 * rock)),
        };
      // Front.
      case 'snap':
        final open = b * math.sin(p * 5 * math.pi).abs();
        final lift = _rx(-0.8 * b);
        return _pair(
          'Front',
          _rz(0.45 * open) * lift,
          _rz(-0.45 * open) * lift,
        );
      case 'drill':
        // Arms point forward and spin about their own axis.
        final spin = _ry(12 * math.pi * _smooth(p));
        final aim = _rx(-1.45 * b);
        return {
          ..._pair('Front', aim * spin, aim * _ry(-12 * math.pi * _smooth(p))),
          FigureJoints.torso: JointPose(
            rotation: _rz(0.03 * b * math.sin(p * 60)),
          ),
        };
      case 'clap':
        final close = 0.5 * b * math.sin(p * 3 * math.pi).abs();
        final aim = _rx(-1.1 * b);
        return _pair('Front', _ry(-close) * aim, _ry(close) * aim);
      case 'pound':
        // Arms beat the chest in turn, the chest booms.
        final l = b * math.max(0.0, math.sin(p * 6 * math.pi));
        final r = b * math.max(0.0, -math.sin(p * 6 * math.pi));
        return {
          ..._pair(
            'Front',
            _ry(-0.6 * b) * _rx(-0.7 * b - 0.5 * l),
            _ry(0.6 * b) * _rx(-0.7 * b - 0.5 * r),
          ),
          FigureJoints.torso: JointPose(scale: 1 + 0.05 * (l + r)),
          FigureJoints.head: JointPose(rotation: _rx(-0.2 * b)),
        };
      // Back.
      case 'stomp':
        final l = b * math.max(0.0, math.sin(p * 4 * math.pi));
        final r = b * math.max(0.0, -math.sin(p * 4 * math.pi));
        return {
          ..._pair('Back', _rx(-0.7 * l), _rx(-0.7 * r)),
          FigureJoints.root: JointPose(
            rotation: _rz(0.07 * (r - l)),
            offset: _v(0, 0.025 * (l + r), 0),
          ),
        };
      case 'roll':
        // Drives off to one side and back, treads rumbling.
        final rumble = 0.08 * b * math.sin(p * 50);
        return {
          FigureJoints.root: JointPose(
            offset: _v(
              0.22 * math.sin(2 * math.pi * p) * math.sin(math.pi * p),
              0.006 * b * math.sin(p * 70),
              0,
            ),
          ),
          ..._pair('Back', _rx(rumble), _rx(-rumble)),
          FigureJoints.torso: JointPose(
            rotation: _rz(-0.08 * math.sin(2 * math.pi * p) * b),
          ),
        };
      case 'scuttle':
        final step = b * math.sin(p * 10 * math.pi);
        return {
          FigureJoints.root: JointPose(
            offset: _v(
              0.12 * b * math.sin(p * 2 * math.pi),
              0.015 * step.abs(),
              0,
            ),
          ),
          ..._pair('Back', _rz(0.45 * step), _rz(0.45 * step)),
          ..._pair('Front', _rz(-0.3 * step), _rz(-0.3 * step)),
        };
      // Tail. Positive rx lifts a tail that points backwards.
      case 'sting':
        final jab = _pulse(p, 0.5, 0.8);
        return {
          FigureJoints.tail: JointPose(
            rotation: _rx(1.0 * b + 0.6 * jab),
            offset: _v(0, 0, 0.05 * jab),
          ),
          FigureJoints.torso: JointPose(rotation: _rx(0.06 * jab)),
        };
      case 'smash':
        final w = _windup(p, 0.55, 1.3);
        final quake = _pulse(p, 0.75, 1) * math.sin(p * 80);
        return {
          FigureJoints.tail: JointPose(rotation: _rx(-0.7 * w)),
          FigureJoints.root: JointPose(
            offset: _v(0.01 * quake, 0.01 * quake.abs(), 0),
          ),
        };
      case 'fan':
        final open =
            _smooth((p / 0.35).clamp(0, 1)) *
            _smooth(((1 - p) / 0.3).clamp(0, 1));
        return {
          FigureJoints.tail: JointPose(
            rotation: _rx(1.2 * open) * _rz(0.08 * open * math.sin(p * 20)),
            scale: 1 + 0.35 * open,
          ),
        };
      case 'wag':
        return {
          FigureJoints.tail: JointPose(
            rotation: _ry(0.7 * b * math.sin(p * 10 * math.pi)),
          ),
          FigureJoints.root: JointPose(
            rotation: _ry(-0.06 * b * math.sin(p * 10 * math.pi)),
          ),
        };
      case 'splash':
        final slap = _windup(p, 0.5, 1);
        return {
          FigureJoints.tail: JointPose(rotation: _rx(-0.8 * slap)),
          ..._hop(p, 0.05),
        };
      // Extra. Wings stick out sideways; rz lifts the left one.
      case 'hover':
        final buzz = 0.35 * b * math.sin(p * 16 * math.pi);
        return {
          ..._pair('Extra', _rz(buzz), _rz(-buzz)),
          FigureJoints.root: JointPose(offset: _v(0, 0.14 * b, 0)),
          ..._pair('Back', _rx(0.35 * b), _rx(0.35 * b)),
        };
      case 'charge':
        final w = _windup(p, 0.4, 0.5);
        return {
          FigureJoints.root: JointPose(offset: _v(0, 0, 0.14 * w)),
          FigureJoints.torso: JointPose(rotation: _rx(0.2 * w)),
          FigureJoints.head: JointPose(rotation: _rx(0.25 * w)),
          ..._pair('Extra', _rx(0.3 * w), _rx(0.3 * w)),
        };
      case 'slice':
        // The fin circles like a shark's above the water.
        final a = 2 * math.pi * _smooth(p);
        return {
          FigureJoints.root: JointPose(
            offset: _v(0.08 * math.sin(a), 0, 0.08 * (math.cos(a) - 1)),
            rotation: _rz(0.08 * b * math.sin(a)),
          ),
          ..._pair('Extra', _ry(0.4 * b), _ry(-0.4 * b)),
        };
      case 'beam':
        final pulse = b * math.sin(p * 6 * math.pi).abs();
        return {
          'Extra.L': JointPose(scale: 1 + 0.3 * pulse),
          'Extra.R': JointPose(scale: 1 + 0.3 * pulse),
          FigureJoints.head: JointPose(rotation: _rx(-0.18 * b)),
        };
      case 'bristle':
        final shiver = 0.05 * b * math.sin(p * 70);
        return {
          'Extra.L': JointPose(
            spread: 0.3 * b,
            scale: 1 + 0.2 * b,
            rotation: _rz(shiver),
          ),
          'Extra.R': JointPose(
            spread: 0.3 * b,
            scale: 1 + 0.2 * b,
            rotation: _rz(-shiver),
          ),
          FigureJoints.torso: JointPose(
            scale: 1 + 0.05 * b,
            rotation: _rz(shiver * 0.5),
          ),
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
