import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/policy/row/media_voice_row_look.dart';

/// A [MediaOnceMark], drawn: the mark on the control of an item played once.
/// It fills its box, which is the mark's disc.
class MediaOnceMarkView extends StatelessWidget {
  /// The [mark] in [color] on a [disc].
  const MediaOnceMarkView({
    required this.mark,
    required this.disc,
    required this.color,
    super.key,
  });

  /// Its sizes.
  final MediaOnceMark mark;

  /// The disc's colour.
  final Color disc;

  /// The digit's and the ring's.
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _OncePainter(mark, disc: disc, color: color),
    child: Center(
      child: Text(
        '1',
        textScaler: TextScaler.noScaling,
        style: ChromeTypography.of(context).copyWith(
          fontSize: mark.textSize,
          height: 1,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    ),
  );
}

class _OncePainter extends CustomPainter {
  const _OncePainter(this.mark, {required this.disc, required this.color});

  final MediaOnceMark mark;
  final Color disc;
  final Color color;

  // A gap is half as long again as a dash.
  static const double _gap = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    canvas.drawCircle(centre, mark.radius, Paint()..color = disc);
    final ring = Rect.fromCircle(center: centre, radius: mark.ring);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = mark.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(ring, math.pi / 2, math.pi, false, stroke);
    final dash = math.pi / (mark.dashes + (mark.dashes + 1) * _gap);
    for (var index = 0; index < mark.dashes; index++) {
      canvas.drawArc(
        ring,
        -math.pi / 2 + dash * (_gap + index * (1 + _gap)),
        dash,
        false,
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_OncePainter oldDelegate) =>
      oldDelegate.mark != mark ||
      oldDelegate.disc != disc ||
      oldDelegate.color != color;
}
