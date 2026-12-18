import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mutant_core/mutant_core.dart';

import '../../theme.dart';

/// One burst of element particles around a figure while a part shows its
/// move (PLAN-KOLEKCE §5.3 step 4). Each element moves differently: fire
/// embers rise, water splashes and falls, ice flakes drift, lightning
/// flashes, leaves swirl, pebbles bounce, shadow wisps swell.
/// Plays once; replay by giving it a new key.
class ElementParticles extends StatefulWidget {
  const ElementParticles({
    super.key,
    required this.element,
    required this.size,
    this.duration = defaultDuration,
  });

  static const defaultDuration = Duration(milliseconds: 1300);

  final ElementType? element;
  final double size;
  final Duration duration;

  @override
  State<ElementParticles> createState() => _ElementParticlesState();
}

class _ElementParticlesState extends State<ElementParticles>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: ElementParticlesPainter(
            element: widget.element,
            progress: _c,
          ),
        ),
      ),
    );
  }
}

/// Paints the burst at `progress` 0..1; nothing at 1.
class ElementParticlesPainter extends CustomPainter {
  ElementParticlesPainter({required this.element, required this.progress})
    : super(repaint: progress);

  final ElementType? element;
  final Animation<double> progress;

  static const count = 18;

  /// Stable pseudo-random 0..1 for particle [i], channel [k].
  static double rand(int i, int k) {
    final x = math.sin(i * 12.9898 + k * 78.233) * 43758.5453;
    return x - x.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0 || t >= 1) return;
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final color = MutantColors.element(element);
    final paint = Paint()..isAntiAlias = true;
    for (var i = 0; i < count; i++) {
      // Stagger starts over the first 30 %; each particle lives 70 %.
      final start = rand(i, 0) * 0.3;
      final q = (t - start) / 0.7;
      if (q <= 0 || q >= 1) continue;
      final fade = math.sin(math.pi * q);
      final a = rand(i, 1) * 2 * math.pi;
      final r1 = rand(i, 2);
      final r2 = rand(i, 3);
      switch (element) {
        case ElementType.fire:
          // Embers rise from the base and flicker yellow → orange.
          final p =
              c +
              Offset(
                (r1 - 0.5) * s * 0.6 + math.sin(q * 9 + i) * s * 0.03,
                s * 0.35 - q * s * (0.45 + 0.3 * r2),
              );
          paint.color = Color.lerp(
            const Color(0xFFFFE082),
            color,
            q,
          )!.withValues(alpha: fade);
          canvas.drawCircle(p, s * (0.018 + 0.012 * r2) * (1 - 0.5 * q), paint);
        case ElementType.water:
          // Droplets burst upward and fall back under gravity.
          final vx = (r1 - 0.5) * s * 0.7;
          final vy = -s * (0.55 + 0.35 * r2);
          final p = c + Offset(vx * q, s * 0.1 + vy * q + s * 1.1 * q * q);
          paint.color = color.withValues(alpha: fade);
          canvas.drawOval(
            Rect.fromCenter(center: p, width: s * 0.022, height: s * 0.032),
            paint,
          );
        case ElementType.ice:
          // Six-armed flakes drift down, turning.
          final p =
              c +
              Offset(
                (r1 - 0.5) * s * 0.9 + math.sin(q * 4 + i) * s * 0.04,
                -s * 0.45 + q * s * (0.5 + 0.3 * r2),
              );
          _flake(
            canvas,
            p,
            s * (0.02 + 0.015 * r2),
            q * 3 + a,
            color.withValues(alpha: fade),
          );
        case ElementType.lightning:
          // A few bolts flash briefly; the rest are sparks.
          if (i < 3) {
            final flash = q < 0.35 ? 1.0 : 0.0;
            if (flash > 0) _bolt(canvas, c, a, s, i, color);
          } else {
            final p = c + Offset.fromDirection(a, s * (0.15 + 0.35 * q));
            paint.color = Color.lerp(
              Colors.white,
              color,
              q,
            )!.withValues(alpha: fade);
            canvas.drawCircle(p, s * 0.012, paint);
          }
        case ElementType.plant:
          // Leaves spiral outward and sway.
          final p =
              c + Offset.fromDirection(a + q * 2.5, s * (0.12 + 0.36 * q));
          paint.color = Color.lerp(
            color,
            const Color(0xFFC5E1A5),
            r2,
          )!.withValues(alpha: fade);
          canvas
            ..save()
            ..translate(p.dx, p.dy)
            ..rotate(a + q * 6 + math.sin(q * 10) * 0.4)
            ..drawOval(
              Rect.fromCenter(
                center: Offset.zero,
                width: s * 0.05,
                height: s * 0.022,
              ),
              paint,
            )
            ..restore();
        case ElementType.stone:
          // Pebbles are thrown out low, fall and bounce once on the ground.
          final ground = s * 0.42;
          final vx = (r1 - 0.5) * s * 0.9;
          var y = s * 0.3 - s * (0.6 + 0.3 * r2) * q + s * 1.4 * q * q;
          if (y > ground) y = ground - (y - ground) * 0.3;
          final p = Offset(c.dx + vx * q, c.dy + y);
          paint.color = Color.lerp(
            color,
            const Color(0xFF6D4C41),
            r2,
          )!.withValues(alpha: math.min(1, fade * 2));
          _pebble(canvas, p, s * (0.016 + 0.014 * r2), a + q * 4, paint);
        case ElementType.shadow:
          // Wisps rise slowly and swell as they fade.
          final p =
              c +
              Offset(
                (r1 - 0.5) * s * 0.7 + math.sin(q * 5 + i) * s * 0.05,
                s * 0.2 - q * s * 0.35,
              );
          paint
            ..color = color.withValues(alpha: 0.55 * fade)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.015);
          canvas.drawCircle(p, s * (0.02 + 0.05 * q), paint);
          paint.maskFilter = null;
        case null:
          final p = c + Offset.fromDirection(a, s * (0.2 + 0.32 * q));
          paint.color = color.withValues(alpha: fade);
          canvas.drawCircle(p, s * 0.02, paint);
      }
    }
  }

  static void _flake(
    Canvas canvas,
    Offset p,
    double r,
    double turn,
    Color color,
  ) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = r * 0.25
      ..strokeCap = StrokeCap.round;
    for (var k = 0; k < 3; k++) {
      final d = Offset.fromDirection(turn + k * math.pi / 3, r);
      canvas.drawLine(p - d, p + d, paint);
    }
  }

  static void _bolt(
    Canvas canvas,
    Offset c,
    double angle,
    double s,
    int seed,
    Color color,
  ) {
    final path = Path()..moveTo(c.dx, c.dy);
    var p = c;
    const steps = 5;
    for (var k = 1; k <= steps; k++) {
      final along = Offset.fromDirection(angle, s * 0.48 / steps);
      final side = Offset.fromDirection(
        angle + math.pi / 2,
        (rand(seed, 10 + k) - 0.5) * s * 0.08,
      );
      p = p + along + side;
      path.lineTo(p.dx, p.dy);
    }
    canvas
      ..drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.02
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.01),
      )
      ..drawPath(
        path,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.006,
      );
  }

  static void _pebble(
    Canvas canvas,
    Offset p,
    double r,
    double turn,
    Paint paint,
  ) {
    final path = Path();
    for (var k = 0; k < 5; k++) {
      final v = p + Offset.fromDirection(turn + k * 2 * math.pi / 5, r);
      k == 0 ? path.moveTo(v.dx, v.dy) : path.lineTo(v.dx, v.dy);
    }
    canvas.drawPath(path..close(), paint);
  }

  @override
  bool shouldRepaint(ElementParticlesPainter old) =>
      old.element != element || old.progress != progress;
}
