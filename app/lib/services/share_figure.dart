import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../theme.dart';

/// Shares a hatched figure as a picture (PLAN-KOLEKCE M6): the figure on
/// its pedestal, captured from the screen, on a card with its name.
abstract final class ShareFigure {
  static const width = 1080;
  static const height = 1350;

  /// Captures [boundary] and opens the system share sheet.
  static Future<void> share({
    required GlobalKey boundary,
    required String name,
    required String subtitle,
    Rect? origin,
  }) async {
    final render =
        boundary.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (render == null) return;
    final figure = await render.toImage(pixelRatio: 3);
    final png = await card(figure: figure, name: name, subtitle: subtitle);
    figure.dispose();
    final dir = await getTemporaryDirectory();
    final safe = name.replaceAll(RegExp(r'[^\w-]+', unicode: true), '_');
    final file = File('${dir.path}/mutant_$safe.png');
    await file.writeAsBytes(png);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: '$name – vylíhl se ve hře Mutant!',
        sharePositionOrigin: origin,
      ),
    );
  }

  /// The share card as PNG bytes: night backdrop with a spotlight, the
  /// figure fitted in the middle, name and [subtitle] below.
  static Future<Uint8List> card({
    required ui.Image figure,
    required String name,
    required String subtitle,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const w = 1080.0, h = 1350.0;
    const all = Rect.fromLTWH(0, 0, w, h);
    canvas
      ..drawRect(all, Paint()..color = MutantColors.night)
      ..drawRect(
        all,
        Paint()
          ..shader = ui.Gradient.radial(
            const Offset(w / 2, h * 0.38),
            w * 0.6,
            [const Color(0x66B57BFF), const Color(0x00B57BFF)],
          ),
      );
    // Fit the figure into the upper three quarters.
    const box = Rect.fromLTWH(60, 80, w - 120, h * 0.72);
    final fw = figure.width.toDouble(), fh = figure.height.toDouble();
    final scale = (box.width / fw).clamp(0.0, box.height / fh);
    final dst = Rect.fromCenter(
      center: box.center,
      width: fw * scale,
      height: fh * scale,
    );
    canvas.drawImageRect(
      figure,
      Rect.fromLTWH(0, 0, fw, fh),
      dst,
      Paint()..filterQuality = FilterQuality.high,
    );
    _text(canvas, name, fredoka(76, 700), h * 0.84, w);
    _text(
      canvas,
      subtitle,
      fredoka(40, 500, color: MutantColors.mist),
      h * 0.84 + 100,
      w,
    );
    _text(
      canvas,
      'Mutant',
      fredoka(32, 600, color: MutantColors.hint),
      h - 70,
      w,
    );
    final image = await recorder.endRecording().toImage(width, height);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  static void _text(
    Canvas canvas,
    String text,
    TextStyle style,
    double top,
    double width,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: width - 80);
    painter.paint(canvas, Offset((width - painter.width) / 2, top));
    painter.dispose();
  }
}
