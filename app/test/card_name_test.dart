import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mutant/ui/hand/card_face.dart';

double wordWidth(String word, TextStyle style) {
  final p = TextPainter(
    text: TextSpan(text: word, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  final w = p.width;
  p.dispose();
  return w;
}

void main() {
  test('short names keep the base size', () {
    expect(nameStyle('Oko', 100, Colors.white).fontSize, 15);
  });

  test('a long word shrinks until it fits the card', () {
    final style = nameStyle('Palice ankylosaura', 100, Colors.white);
    expect(style.fontSize, lessThan(15));
    expect(wordWidth('ankylosaura', style), lessThanOrEqualTo(77));
  });
}
