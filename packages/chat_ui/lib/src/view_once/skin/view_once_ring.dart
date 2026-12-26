import 'dart:math' as math;

import 'package:chat_ui/src/view_once/skin/view_once_burn.dart';
import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chat_ui/src/view_once/skin/view_once_sparks.dart';
import 'package:chat_ui/src/view_once/skin/view_once_style.dart';
import 'package:flutter/widgets.dart';

/// What is left of a view-once item, as a ring around its box that burns down
/// to its top.
class ViewOnceRing extends StatelessWidget {
  /// A ring of [look], in [color] where the look has none of its own.
  const ViewOnceRing({
    required this.look,
    required this.color,
    required this.shows,
    super.key,
  });

  /// Its measures.
  final ViewOnceRingLook look;

  /// The colour of a look without one.
  final Color color;

  /// How much of it shows, 0 to 1; read while painting.
  final ValueGetter<double> shows;

  /// The arc in a box of [size] with [progress] played.
  static ({Rect circle, double start, double sweep}) arcOf(
    Size size,
    ViewOnceRingLook look,
    double progress,
  ) => (
    circle: Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: math.max(0, size.shortestSide / 2 - look.inset),
    ),
    start: -math.pi / 2,
    sweep: -2 * math.pi * (1 - progress),
  );

  @override
  Widget build(BuildContext context) {
    final once = ViewOnceScope.of(context).controller;
    return ViewOnceBurn(
      sparks: look.sparks,
      emits: (size) {
        final progress = once.progress;
        if (progress >= 1 || shows() < 0.5) return null;
        final (:circle, :start, :sweep) = arcOf(size, look, progress);
        final end = start + sweep;
        return (
          from:
              circle.center + Offset.fromDirection(end, circle.width / 2) &
              Size.zero,
          heading: end - math.pi / 2,
        );
      },
      painter: (sparks, repaint) => _RingPainter(
        look: look,
        color: look.color ?? color,
        progress: () => once.progress,
        shows: shows,
        sparks: sparks,
        repaint: repaint,
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.look,
    required this.color,
    required this.progress,
    required this.shows,
    required this.sparks,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final ViewOnceRingLook look;
  final Color color;
  final ValueGetter<double> progress;
  final ValueGetter<double> shows;
  final ViewOnceSparks? sparks;

  @override
  void paint(Canvas canvas, Size size) {
    final shown = shows().clamp(0.0, 1.0);
    if (shown == 0) return;
    final arc = ViewOnceRing.arcOf(size, look, progress());
    final ink = color.withValues(alpha: color.a * shown);
    canvas.save();
    if (look.within case final within?) {
      final side = size.shortestSide + within * 2;
      canvas.clipRect(
        Rect.fromCenter(
          center: size.center(Offset.zero),
          width: side,
          height: side,
        ),
      );
    }
    canvas.drawArc(
      arc.circle,
      arc.start,
      arc.sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = look.cap
        ..strokeWidth = look.width
        ..color = ink,
    );
    sparks?.paint(canvas, ink);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) => true;
}
