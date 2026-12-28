import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/motion/media_round_motion.dart';
import 'package:message_media/src/policy/row/media_round_ring_look.dart';
import 'package:message_media/src/policy/row/media_round_row_look.dart';

/// Paints the frame of a round video's ring that its motion stands at.
@internal
class MediaRoundRingPainter extends CustomPainter {
  /// The ring of [look] at [motion], [opacity] of it.
  MediaRoundRingPainter({
    required this.motion,
    required this.look,
    this.opacity = 1,
  }) : super(repaint: motion);

  /// Where the ring is.
  final ValueListenable<MediaRoundMotion> motion;

  /// What it looks like.
  final MediaRoundRingLook look;

  /// The opacity over all of it.
  final double opacity;

  static Color _faded(Color color, double by) =>
      color.withValues(alpha: color.a * by.clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    final frame = look.frameOf(motion.value);
    final all = frame.opacity * opacity;
    if (all <= 0) return;
    final box = Offset.zero & size;
    final rect = box.deflate(frame.inset);
    if (frame.shadeOpacity > 0) {
      canvas.drawOval(
        box,
        Paint()
          ..shader = ui.Gradient.radial(
            box.center,
            size.shortestSide / 2,
            [
              look.shade.withValues(alpha: 0),
              look.shade.withValues(alpha: frame.shadeOpacity * all),
            ],
            [look.shadeFrom, 1],
          ),
      );
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = frame.stroke
      ..strokeCap = StrokeCap.round;
    if (frame.trackOpacity > 0) {
      canvas.drawOval(
        rect,
        line..color = _faded(look.color, frame.trackOpacity * all),
      );
    }
    void arc(double sweep, double by) {
      if (by <= 0) return;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * sweep,
        false,
        line..color = _faded(look.color, by * all),
      );
    }

    arc(frame.leavingSweep, frame.leavingOpacity);
    arc(frame.sweep, 1 - frame.leavingOpacity);
    if (frame.knobOpacity > 0) {
      canvas.drawCircle(
        frame.knobIn(size.shortestSide),
        frame.knobRadius,
        Paint()..color = _faded(look.knobColor, frame.knobOpacity * all),
      );
    }
  }

  @override
  bool shouldRepaint(MediaRoundRingPainter oldDelegate) =>
      oldDelegate.motion != motion ||
      oldDelegate.look != look ||
      oldDelegate.opacity != opacity;
}

/// Paints the mark after the time: the dot of an item nobody saw yet, the
/// bars that take its place.
@internal
class MediaRoundMarkPainter extends CustomPainter {
  /// The mark of [look] at [motion], with a dot where it [hasDot].
  MediaRoundMarkPainter({
    required this.motion,
    required this.look,
    required this.hasDot,
  }) : super(repaint: motion);

  /// How far the bars have taken the dot's place, and how far they moved.
  final ValueListenable<MediaRoundMotion> motion;

  /// Where both stand.
  final MediaRoundClockLook look;

  /// Whether there is a dot.
  final bool hasDot;

  // The time's own box ends where the mark's begins, so a mark is laid from
  // the time's right.
  @override
  void paint(Canvas canvas, Size size) {
    final at = motion.value;
    final share = look.bars == null ? 0.0 : at.bars;
    if (hasDot && share < 1) {
      canvas.drawCircle(
        look.dotAt,
        look.dotRadius * (1 - share),
        Paint()
          ..color = look.color.withValues(alpha: look.color.a * (1 - share)),
      );
    }
    if (look.bars case final bars? when share > 0) {
      final paint = Paint()
        ..color = look.color.withValues(alpha: look.color.a * share);
      final middle = Offset(size.height / 2 - 2, size.height / 2 - 2);
      canvas
        ..save()
        ..translate(look.barsAt.dx, look.barsAt.dy)
        ..translate(middle.dx, middle.dy)
        ..scale(share)
        ..translate(-middle.dx, -middle.dy);
      for (final bar in bars.rectsAt(at.playedFor, home: at.barsHome)) {
        canvas.drawRect(bar, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(MediaRoundMarkPainter oldDelegate) =>
      oldDelegate.motion != motion ||
      oldDelegate.look != look ||
      oldDelegate.hasDot != hasDot;
}

/// Paints a play glyph that fills its box.
@internal
class MediaRoundPlayPainter extends CustomPainter {
  /// A glyph in [color].
  const MediaRoundPlayPainter(this.color);

  /// Its colour.
  final Color color;

  // The glyph is a sixth narrower than it is high, and stands a little to
  // the right, where a triangle looks centred.
  static const double _width = 5 / 6;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width * _width;
    final left = (size.width - width) / 2 + size.width / 12;
    canvas.drawPath(
      Path()
        ..moveTo(left, 0)
        ..lineTo(left + width, size.height / 2)
        ..lineTo(left, size.height)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(MediaRoundPlayPainter oldDelegate) =>
      oldDelegate.color != color;
}
