import 'dart:math' as math;

import 'package:chat_ui/src/view_once/skin/view_once_burn.dart';
import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chat_ui/src/view_once/skin/view_once_sparks.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The mark in a viewer's bar that says its photo or video is seen once: a
/// one in a ring that stands still, with sparks off the ring's top while it
/// is looked at.
class ViewOnceSeal extends StatelessWidget {
  /// The mark of the surface around it.
  const ViewOnceSeal({super.key});

  @override
  Widget build(BuildContext context) {
    final once = ViewOnceScope.of(context);
    final look = once.style.seal;
    final sparks = look.sparksFor.covers(isIncoming: once.request.isIncoming)
        ? look.sparks
        : null;
    return SizedBox.square(
      dimension: look.size,
      child: ViewOnceBurn(
        sparks: sparks,
        emits: (size) => (
          from:
              size.center(Offset(0, -size.width / 2 * look.ringShare)) &
              Size.zero,
          heading: -math.pi,
        ),
        painter: (sparks, repaint) =>
            _SparksPainter(sparks: sparks, color: look.color, repaint: repaint),
        child: ChromeIcon(
          ChromeIconId.viewOnce,
          size: look.size,
          color: look.color,
        ),
      ),
    );
  }
}

class _SparksPainter extends CustomPainter {
  const _SparksPainter({
    required this.sparks,
    required this.color,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final ViewOnceSparks? sparks;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => sparks?.paint(canvas, color);

  @override
  bool shouldRepaint(_SparksPainter oldDelegate) => true;
}
