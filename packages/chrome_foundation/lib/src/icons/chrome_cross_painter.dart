import 'package:chrome_foundation/src/icons/chrome_stroke_glyph.dart';
import 'package:flutter/rendering.dart';

/// A close glyph: two strokes crossing in an [extent] square centred in the
/// canvas, [strokeWidth] wide with round ends, in [color].
///
/// A stroke glyph stroked as one path, so a translucent colour covers the
/// crossing once.
class ChromeCrossPainter extends CustomPainter {
  /// A cross in [color].
  const ChromeCrossPainter(
    this.color, {
    this.extent = 12,
    this.strokeWidth = 2,
  });

  /// The colour of the strokes.
  final Color color;

  /// The side of the square the cross spans.
  final double extent;

  /// The width of the strokes.
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: extent,
      height: extent,
    );
    canvas.drawPath(
      ChromeStrokeGlyph.polylines([
        [box.topLeft, box.bottomRight],
        [box.topRight, box.bottomLeft],
      ]).path,
      ChromeStrokeGlyph.strokePaint(color, weight: strokeWidth),
    );
  }

  @override
  bool shouldRepaint(ChromeCrossPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.extent != extent ||
      oldDelegate.strokeWidth != strokeWidth;
}
