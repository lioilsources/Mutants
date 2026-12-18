import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mutant_core/mutant_core.dart';
import 'package:mutant/ui/figure/element_particles.dart';

void main() {
  testWidgets('every element bursts and then clears', (tester) async {
    for (final element in [...ElementType.values, null]) {
      await tester.pumpWidget(
        Center(
          child: ElementParticles(
            key: ValueKey(element),
            element: element,
            size: 200,
          ),
        ),
      );
      for (var ms = 0; ms <= 1400; ms += 100) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull, reason: '$element');
    }
  });

  test('particle jitter is stable and in 0..1', () {
    for (var i = 0; i < 50; i++) {
      final r = ElementParticlesPainter.rand(i, 2);
      expect(r, inInclusiveRange(0, 1));
      expect(ElementParticlesPainter.rand(i, 2), r);
    }
  });
}
