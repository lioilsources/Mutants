import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mutant_core/mutant_core.dart';

import '../../theme.dart';

/// Element aura of a sealed figure (PLAN-KOLEKCE §3.4): a soft glow that
/// breathes behind the figure with a few motes circling it. Shape stays.
class SealAura extends StatefulWidget {
  const SealAura({super.key, required this.element, required this.size});

  final ElementType element;
  final double size;

  @override
  State<SealAura> createState() => _SealAuraState();
}

class _SealAuraState extends State<SealAura>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: SealAuraPainter(
          color: MutantColors.element(widget.element),
          progress: _c,
        ),
      ),
    ),
  );
}

class SealAuraPainter extends CustomPainter {
  SealAuraPainter({required this.color, required this.progress})
    : super(repaint: progress);

  final Color color;
  final Animation<double> progress;

  static const motes = 7;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value * 2 * math.pi;
    final s = size.width;
    // The glow sits on the figure's body, a little below the centre.
    final c = Offset(s / 2, s * 0.56);
    final breathe = 0.5 + 0.5 * math.sin(t * 2);
    final r = s * (0.36 + 0.03 * breathe);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: 0.42 + 0.12 * breathe),
            color.withValues(alpha: 0.12),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.6, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final mote = Paint()..color = color.withValues(alpha: 0.85);
    for (var i = 0; i < motes; i++) {
      final a = t + i * 2 * math.pi / motes;
      // A tilted ellipse, so motes pass in front of and behind the body.
      final p = c + Offset(math.cos(a) * s * 0.34, math.sin(a) * s * 0.09);
      canvas.drawCircle(p, s * (0.008 + 0.006 * (1 + math.sin(a)) / 2), mote);
    }
  }

  @override
  bool shouldRepaint(SealAuraPainter old) =>
      old.color != color || old.progress != progress;
}

/// "Slizový lesk" of a figure built with wildcards (§3.3): a wet green sheen
/// slides over the figure itself and slime drips off it. [strength] is the
/// number of wildcard slots (1–2).
class SlimeGloss extends StatefulWidget {
  const SlimeGloss({
    super.key,
    required this.strength,
    required this.size,
    required this.child,
  });

  final int strength;
  final double size;
  final Widget child;

  static const slime = Color(0xFF9CFF57);

  @override
  State<SlimeGloss> createState() => _SlimeGlossState();
}

class _SlimeGlossState extends State<SlimeGloss>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A thin glint: a wide or strong band washes the whole figure into a
    // flat see-through green.
    final alpha = widget.strength >= 2 ? 0.3 : 0.22;
    return Stack(
      alignment: Alignment.center,
      children: [
        AnimatedBuilder(
          animation: _c,
          child: widget.child,
          // srcATop paints the sheen only where the figure has pixels.
          builder: (context, child) => ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (rect) {
              final x = -1.6 + 3.2 * _c.value;
              return LinearGradient(
                begin: Alignment(x - 0.5, -1),
                end: Alignment(x + 0.5, 1),
                colors: [
                  SlimeGloss.slime.withValues(alpha: 0.06),
                  SlimeGloss.slime.withValues(alpha: 0.06),
                  SlimeGloss.slime.withValues(alpha: alpha),
                  Colors.white.withValues(alpha: alpha),
                  SlimeGloss.slime.withValues(alpha: 0.06),
                  SlimeGloss.slime.withValues(alpha: 0.06),
                ],
                stops: const [0, 0.4, 0.47, 0.53, 0.6, 1],
              ).createShader(rect);
            },
            child: child,
          ),
        ),
        IgnorePointer(
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: SlimeDripPainter(
              progress: _c,
              drops: 2 + 2 * widget.strength,
            ),
          ),
        ),
      ],
    );
  }
}

class SlimeDripPainter extends CustomPainter {
  SlimeDripPainter({required this.progress, required this.drops})
    : super(repaint: progress);

  final Animation<double> progress;
  final int drops;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final paint = Paint()..color = SlimeGloss.slime.withValues(alpha: 0.85);
    for (var i = 0; i < drops; i++) {
      // Each drop swells, falls from the figure's lower body to the feet.
      final q = (progress.value + i / drops) % 1;
      final x = s * (0.32 + 0.36 * ((i * 0.618) % 1));
      final hang = (q / 0.5).clamp(0.0, 1.0);
      final fall = ((q - 0.5) / 0.5).clamp(0.0, 1.0);
      final y = s * (0.6 + 0.35 * fall * fall);
      final r = s * 0.012 * (0.5 + 0.5 * hang) * (1 - 0.4 * fall);
      paint.color = SlimeGloss.slime.withValues(alpha: 0.85 * (1 - fall));
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, y),
          width: r * 2,
          height: r * (2.4 + fall),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(SlimeDripPainter old) =>
      old.progress != progress || old.drops != drops;
}
