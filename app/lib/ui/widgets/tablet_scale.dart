import 'package:flutter/material.dart';

/// Scales the whole phone layout up on tablets.
///
/// The screens are designed for a phone (~400 logical px on the short side).
/// On an iPad they would keep phone-sized cards and text in a sea of empty
/// space, so the app is laid out at a phone-like size and scaled to fill the
/// screen. Hit testing follows the transform; the device pixel ratio is raised
/// by the same factor; 3D figures read it from MediaQuery to stay sharp.
class TabletScale extends StatelessWidget {
  const TabletScale({super.key, required this.child});

  final Widget child;

  /// Short side the layouts are designed for.
  static const designShortSide = 430.0;

  /// Below this short side the device is a phone and keeps its own layout
  /// (a 440 pt Pro Max must not be scaled by 2 %).
  static const minTabletShortSide = 600.0;

  /// Upper bound, so a 13" iPad does not get comically large cards.
  static const maxScale = 1.6;

  static double scaleFor(Size size) => size.shortestSide < minTabletShortSide
      ? 1.0
      : (size.shortestSide / designShortSide).clamp(1.0, maxScale);

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final s = scaleFor(mq.size);
    if (s == 1.0) return child;
    final size = mq.size / s;
    return MediaQuery(
      data: mq.copyWith(
        size: size,
        devicePixelRatio: mq.devicePixelRatio * s,
        padding: mq.padding / s,
        viewPadding: mq.viewPadding / s,
        viewInsets: mq.viewInsets / s,
        systemGestureInsets: mq.systemGestureInsets / s,
      ),
      child: FittedBox(
        alignment: Alignment.topLeft,
        child: SizedBox(width: size.width, height: size.height, child: child),
      ),
    );
  }
}
