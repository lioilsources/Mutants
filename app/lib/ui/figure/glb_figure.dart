import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// 3D figure from a GLB model (PLAN-KOLEKCE §6.4, M4 spike): drag to spin,
/// slow idle turn and bob when left alone. Renders through flutter_scene on
/// Flutter GPU; [fallback] shows while loading or when the GPU path fails.
class GlbFigure extends StatefulWidget {
  const GlbFigure({
    super.key,
    required this.modelPath,
    required this.size,
    required this.fallback,
    this.onFrame,
  });

  /// Source path under `assets/`, e.g. `assets/figures/<id>/model/figure.glb`.
  final String modelPath;
  final double size;
  final Widget fallback;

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

  /// Yaw in radians; drag adds to it, idle turn creeps it forward.
  double _yaw = 0;
  double _spin = 0;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await Scene.initializeStaticResources();
      final model = await loadScene(widget.modelPath);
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
            : PerspectiveCamera.framing(
                vm.Aabb3.centerAndHalfExtents(
                  vm.Vector3.zero(),
                  bounds.max - bounds.center,
                ),
                direction: vm.Vector3(0, 0.25, -1),
                margin: 1.0,
              );
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _tick(Duration elapsed, double dt) {
    widget.onFrame?.call(Duration(microseconds: (dt * 1e6).round()));
    final pivot = _pivot;
    if (pivot == null) return;
    if (!_dragging) {
      // Fling decays, then a slow idle turn takes over.
      _spin *= math.pow(0.04, dt).toDouble();
      _yaw += (_spin + 0.35) * dt;
    }
    final t = elapsed.inMicroseconds / 1e6;
    pivot.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), _yaw);
    pivot.position = vm.Vector3(0, math.sin(t * 2.2) * 0.015, 0);
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null || _pivot == null) return widget.fallback;
    return GestureDetector(
      onHorizontalDragStart: (_) => _dragging = true,
      onHorizontalDragUpdate: (d) =>
          _yaw += d.delta.dx / widget.size * math.pi,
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
          errorBuilder: (context, error, retry) => widget.fallback,
        ),
      ),
    );
  }
}
