import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mutant/ui/widgets/tablet_scale.dart';

void main() {
  test('phones keep scale 1, tablets scale up to the cap', () {
    expect(TabletScale.scaleFor(const Size(402, 874)), 1.0);
    expect(TabletScale.scaleFor(const Size(440, 956)), 1.0);
    expect(TabletScale.scaleFor(const Size(599, 900)), 1.0);
    expect(TabletScale.scaleFor(const Size(744, 1133)), TabletScale.maxScale);
    expect(TabletScale.scaleFor(const Size(1032, 1376)), TabletScale.maxScale);
    expect(TabletScale.scaleFor(const Size(645, 860)), closeTo(1.5, 0.001));
    expect(
      TabletScale.scaleFor(const Size(600, 900)),
      closeTo(600 / 430, 0.001),
    );
  });

  testWidgets('tablet sees a phone-sized layout and taps still land', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1032, 1376);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Size? seen;
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => TabletScale(child: child!),
        home: Builder(
          builder: (context) {
            seen = MediaQuery.sizeOf(context);
            return Align(
              alignment: Alignment.bottomRight,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: const SizedBox(width: 40, height: 40),
              ),
            );
          },
        ),
      ),
    );

    expect(seen!.width, closeTo(1032 / 1.6, 0.01));
    expect(seen!.height, closeTo(1376 / 1.6, 0.01));
    await tester.tapAt(const Offset(1032 - 20, 1376 - 20));
    expect(taps, 1);
  });
}
