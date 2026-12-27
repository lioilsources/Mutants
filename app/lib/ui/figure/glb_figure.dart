import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'figure_moves.dart';
import 'figure_view.dart';

/// 3D figure from a GLB model (PLAN-KOLEKCE §6.4): drag to spin, slow idle
/// turn when left alone. A jointed GLB (§6.1) breathes in [FigureMoves.idle]
/// and plays moves from [controller]; a plain mesh just bobs. Renders through
/// flutter_scene on Flutter GPU; [fallback] shows while loading or when the
/// GPU path fails.
class GlbFigure extends StatefulWidget {
  const GlbFigure({
    super.key,
    required this.modelPath,
    required this.size,
    required this.fallback,
    this.controller,
    this.startWith,
    this.onFrame,
  });

  /// Source path under `assets/`, e.g. `assets/figures/<id>/model/figure.glb`.
  final String modelPath;
  final double size;
  final Widget fallback;
  final FigureController? controller;

  /// A move to play once on load, e.g. `assemble` in the reveal.
  final String? startWith;

  /// Called every rendered frame with the time since the previous one.
  final void Function(Duration delta)? onFrame;

  @override
  State<GlbFigure> createState() => _GlbFigureState();
}

class _GlbFigureState extends State<GlbFigure> {
  final Scene _scene = Scene();
  Node? _pivot;
  PerspectiveCamera? _camera;
  Object? _error;

  /// Joint nodes by name with their rest positions; empty for a plain mesh.
  final _joints = <String, (Node, vm.Vector3)>{};
  String? _move;
  double? _moveStart;
  double _now = 0;

  /// Yaw in radians; drag adds to it, idle turn creeps it forward.
  double _yaw = 0;
  double _spin = 0;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_onPlay);
    _load();
  }

  @override
  void didUpdateWidget(GlbFigure old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?.removeListener(_onPlay);
      widget.controller?.addListener(_onPlay);
    }
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onPlay);
    super.dispose();
  }

  void _onPlay() {
    final c = widget.controller!;
    _play(FigureMoves.resolve(c.slot, c.move ?? ''));
  }

  void _play(String move) {
    _move = move;
    _moveStart = null; // set on the next tick
  }

  /// Frames the model's bounding sphere (so it never clips while spinning)
  /// but shifts the view so the feet sit on the widget's bottom edge, like a
  /// 2D standee standing on the reveal pedestal.
  static PerspectiveCamera _standingCamera(vm.Vector3 halfExtents) {
    const fov = 45 * vm.degrees2Radians;
    final radius = math.max(halfExtents.length, 1e-4);
    final distance = radius / math.sin(fov / 2);
    final halfView = distance * math.tan(fov / 2);
    // Lift the view so the bottom edge meets the feet, minus a small gap
    // for the idle bob.
    final lift = math.max(0.0, halfView - halfExtents.y - 0.02);
    final centre = vm.Vector3(0, lift, 0);
    final dir = vm.Vector3(0, 0.25, -1).normalized();
    return PerspectiveCamera(
      fovRadiansY: fov,
      position: centre + dir * distance,
      target: centre,
      fovNear: math.max(distance - radius * 1.5, distance * 1e-3),
      fovFar: distance + radius * 3,
    );
  }

  Future<void> _load() async {
    try {
      await Scene.initializeStaticResources();
      final model = await loadScene(widget.modelPath);
      for (final name in FigureJoints.all) {
        final node = model.getChildByName(name);
        if (node != null) _joints[name] = (node, node.position.clone());
      }
      if (_joints.isNotEmpty && widget.startWith != null) {
        _play(widget.startWith!);
      }
      // Pivot at the model's centre so the figure spins in place.
      final bounds = model.combinedLocalBounds;
      final pivot = Node()..add(model);
      if (bounds != null) model.position = -bounds.center;
      _scene.add(pivot);
      if (!mounted) return;
      setState(() {
        _pivot = pivot;
        _camera = bounds == null
            ? PerspectiveCamera()
            : _standingCamera(bounds.max - bounds.center);
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _tick(Duration elapsed, double dt) {
    widget.onFrame?.call(Duration(microseconds: (dt * 1e6).round()));
    final pivot = _pivot;
    if (pivot == null) return;
    if (widget.controller?.still.value ?? false) {
      // Posing for a picture: face front, no move.
      _move = null;
      _yaw = 0;
      _spin = 0;
    } else if (!_dragging) {
      // Fling decays, then a slow idle turn takes over.
      _spin *= math.pow(0.04, dt).toDouble();
      _yaw += (_spin + 0.35) * dt;
    }
    final t = elapsed.inMicroseconds / 1e6;
    _now = t;
    pivot.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), _yaw);
    if (_joints.isEmpty) {
      pivot.position = vm.Vector3(0, math.sin(t * 2.2) * 0.015, 0);
      return;
    }
    _pose(t);
  }

  void _pose(double t) {
    final move = _move;
    var pose = const <String, JointPose>{};
    if (move != null) {
      final start = _moveStart ??= _now;
      pose = FigureMoves.pose(move, t - start);
      if (t - start >= FigureMoves.duration(move)) _move = null;
    }
    final idle = FigureMoves.idle(t);
    for (final MapEntry(key: name, value: (node, rest)) in _joints.entries) {
      final j = (idle[name] ?? JointPose()).then(pose[name] ?? JointPose());
      node.position = rest * (1 + j.spread) + j.offset;
      node.rotation = j.rotation;
      node.scale = vm.Vector3.all(j.scale);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null || _pivot == null) return widget.fallback;
    return GestureDetector(
      onHorizontalDragStart: (_) => _dragging = true,
      onHorizontalDragUpdate: (d) => _yaw += d.delta.dx / widget.size * math.pi,
      onHorizontalDragEnd: (d) {
        _dragging = false;
        _spin = d.velocity.pixelsPerSecond.dx / widget.size * math.pi;
      },
      child: SizedBox.square(
        dimension: widget.size,
        child: SceneView(
          _scene,
          camera: _camera,
          onTick: _tick,
          // MediaQuery, not the view: TabletScale raises the ratio so the
          // scaled-up figure renders at full resolution on tablets.
          pixelRatio: MediaQuery.devicePixelRatioOf(context),
          // Compile shaders before the first visible frame (0.1–0.35 s).
          warmUp: true,
          errorBuilder: (context, error, retry) => widget.fallback,
        ),
      ),
    );
  }
}
