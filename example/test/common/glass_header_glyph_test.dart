import 'dart:math' as math;

import 'package:chat_scroll_view_example/src/common/widgets/glass_header.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// The back morph's silhouette is held to its ideal: the arrow's head as one
// polyline through the tip with a round join, the shaft as a second stroke,
// both turned about the morph's pivot. Separate segments meeting at the tip
// leave caps and doubled antialiasing outside that shape: the bump.
void main() {
  const box = Size.square(24);
  const ink = Color(0xFF000000);

  // The ideal glyph at [r] on the 24 grid, before the turn: the head through
  // a single tip, the shaft along the axis.
  ChromeStrokeGlyph ideal(double r) {
    double lerp(double a, double b) => a + (b - a) * r;
    final endY = lerp(7, 8) - 0.5 * (1 - r);
    final startX = lerp(-7.25, 0);
    return ChromeStrokeGlyph.polylines([
      [Offset(0, -endY), Offset(startX, 0), Offset(0, endY)],
      [Offset(lerp(-6.75, -8), 0), Offset(8 - (1 - r), 0)],
    ]);
  }

  void paintIdeal(Canvas canvas, double r) {
    canvas
      ..translate(12 - 0.66, 12)
      ..rotate(r * 135 * math.pi / 180);
    final path = ideal(r).path;
    canvas.drawPath(path, ChromeStrokeGlyph.strokePaint(ink));
  }

  for (final progress in [0.0, 0.35, 0.7, 1.0]) {
    for (final ratio in [1.0, 2.0, 3.0]) {
      testWidgets('the back morph at $progress has no bump at ${ratio}x', (
        tester,
      ) async {
        final key = GlobalKey();
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: IconTheme(
              data: const IconThemeData(color: ink),
              child: Center(
                child: RepaintBoundary(
                  key: key,
                  child: SizedBox.fromSize(
                    size: box,
                    child: GlassHeaderBackMorph(progress: progress),
                  ),
                ),
              ),
            ),
          ),
        );
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final protrusion = await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: ratio);
          final actual = await StrokeGlyphPixels.coverageOfImage(image);
          image.dispose();
          final expected = await StrokeGlyphPixels.coverage(
            (canvas, _) => paintIdeal(canvas, progress),
            box,
            pixelRatio: ratio,
          );
          return StrokeGlyphPixels.protrusion(actual, expected);
        });
        expect(protrusion, 0);
      });
    }
  }
}
