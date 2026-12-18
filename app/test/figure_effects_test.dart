import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mutant_core/mutant_core.dart';
import 'package:mutant/services/share_figure.dart';
import 'package:mutant/ui/figure/figure_effects.dart';
import 'package:mutant/ui/reveal/reveal_overlay.dart';

void main() {
  testWidgets('seal aura and slime gloss animate without errors', (
    tester,
  ) async {
    for (final element in ElementType.values) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: Stack(
              children: [
                SealAura(key: ValueKey(element), element: element, size: 200),
                const SlimeGloss(
                  strength: 2,
                  size: 200,
                  child: SizedBox.square(
                    dimension: 200,
                    child: ColoredBox(color: Colors.orange),
                  ),
                ),
                Pedestal(rarity: Rarity.rare, width: 160, rim: element),
              ],
            ),
          ),
        ),
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(tester.takeException(), isNull, reason: '$element');
    }
  });

  testWidgets('the share card is a portrait PNG', (tester) async {
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawCircle(
        const Offset(50, 50),
        40,
        Paint()..color = Colors.orange,
      );
      final figure = await recorder.endRecording().toImage(100, 120);
      final png = await ShareFigure.card(
        figure: figure,
        name: 'Robotučňák',
        subtitle: 'vzácný',
      );
      // PNG signature, then IHDR width and height.
      expect(png.sublist(1, 4), 'PNG'.codeUnits);
      final header = png.buffer.asByteData();
      expect(header.getUint32(16), ShareFigure.width);
      expect(header.getUint32(20), ShareFigure.height);
    });
  });
}
