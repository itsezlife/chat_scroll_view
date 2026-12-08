import 'dart:io';
import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/src/icons/lucide/lucide_glyphs.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/generate_lucide_glyphs.dart' as generator;

const Color _ink = Color(0xFF000000);
const Size _box = Size.square(24);
const List<double> _ratios = [1, 2, 3];

Future<int> _protrusion(
  void Function(Canvas canvas, Size size) actual,
  void Function(Canvas canvas, Size size) ideal,
  double ratio,
) async => StrokeGlyphPixels.protrusion(
  await StrokeGlyphPixels.coverage(actual, _box, pixelRatio: ratio),
  await StrokeGlyphPixels.coverage(ideal, _box, pixelRatio: ratio),
);

void _segments(Canvas canvas, List<(Offset, Offset)> segments) {
  // The way a glyph is often hand-drawn: a drawLine per segment.
  final paint = ChromeStrokeGlyph.strokePaint(_ink);
  for (final (a, b) in segments) {
    canvas.drawLine(a, b, paint);
  }
}

void main() {
  group('path data', () {
    test('parses absolute M, L, C and Z', () {
      const glyph = ChromeStrokeGlyph.pathData(
        'M2 2L22 2C22 12 12 22 2 22Z M12,12 L13,13',
      );
      final metrics = glyph.path.computeMetrics().toList();
      expect(metrics, hasLength(2));
      expect(metrics.first.isClosed, isTrue);
      expect(metrics.last.isClosed, isFalse);
      expect(glyph.path.getBounds(), const Rect.fromLTRB(2, 2, 22, 22));
    });

    test('rejects relative commands', () {
      expect(
        () => const ChromeStrokeGlyph.pathData('m2 2l20 0').path,
        throwsFormatException,
      );
    });

    test('glyphs of equal data are equal', () {
      expect(
        const ChromeStrokeGlyph.pathData('M1 1L2 2'),
        ChromeStrokeGlyph.pathData(['M1 1', 'L2 2'].join()),
      );
      // Built at run time, so the two are equal without being identical.
      List<List<Offset>> strokes() => List.generate(
        1,
        (_) => List.generate(2, (i) => Offset(i.toDouble(), i.toDouble())),
      );
      expect(
        ChromeStrokeGlyph.polylines(strokes()),
        ChromeStrokeGlyph.polylines(strokes()),
      );
    });

    test('the checked-in Lucide glyphs match a fresh generation', () {
      expect(
        generator.generate(Directory('tool/lucide/icons')),
        File('lib/src/icons/lucide/lucide_glyphs.dart').readAsStringSync(),
        reason: 'run `dart tool/generate_lucide_glyphs.dart`',
      );
    });

    test('the generator turns circles and arcs into closed cubics', () {
      final data = generator.svgToPathData(
        '<circle cx="12" cy="12" r="10" /> '
        '<path d="M2 12a10 10 0 0 1 20 0" />',
      );
      final glyph = ChromeStrokeGlyph.pathData(data);
      final metrics = glyph.path.computeMetrics().toList();
      expect(metrics, hasLength(2));
      expect(metrics[0].isClosed, isTrue);
      expect(metrics[0].length, closeTo(2 * math.pi * 10, 0.5));
      expect(metrics[1].length, closeTo(math.pi * 10, 0.5));
      expect(glyph.path.getBounds().top, closeTo(2, 0.01));
    });
  });

  group('lerp', () {
    const arrow = ChromeStrokeGlyph.polylines([
      [Offset(12, 5), Offset(5, 12), Offset(12, 19)],
      [Offset(5, 12), Offset(19, 12)],
    ]);
    const cross = ChromeStrokeGlyph.polylines([
      [Offset(6, 6), Offset(12, 12), Offset(18, 18)],
      [Offset(18, 6), Offset(6, 18)],
    ]);

    test('is the glyphs themselves at the ends', () {
      expect(ChromeStrokeGlyph.lerp(arrow, cross, 0), same(arrow));
      expect(ChromeStrokeGlyph.lerp(arrow, cross, 1), same(cross));
    });

    test('moves glyphs of one shape point by point', () {
      final mid = ChromeStrokeGlyph.lerp(arrow, cross, 0.5);
      expect(
        mid,
        const ChromeStrokeGlyph.polylines([
          [Offset(9, 5.5), Offset(8.5, 12), Offset(15, 18.5)],
          [Offset(11.5, 9), Offset(12.5, 15)],
        ]),
      );
    });

    test('resamples glyphs of different shapes', () {
      final mid = ChromeStrokeGlyph.lerp(
        LucideGlyphs.smile,
        LucideGlyphs.keyboard,
        0.5,
      );
      final strokes = switch (mid) {
        ChromeStrokeGlyph$Polylines(:final strokes) => strokes,
        _ => fail('a resampled morph is polylines'),
      };
      final contours = math.max(
        LucideGlyphs.smile.path.computeMetrics().length,
        LucideGlyphs.keyboard.path.computeMetrics().length,
      );
      expect(strokes, hasLength(contours));
      expect(
        strokes.map((s) => s.length),
        everyElement(ChromeStrokeGlyph.morphSamples),
      );
      final bounds = mid.path.getBounds();
      expect(const Rect.fromLTWH(0, 0, 24, 24).contains(bounds.center), isTrue);
    });

    test('pairs outline with outline, not with a mark at the centre', () {
      // The face's circle (63 long) goes to the keyboard's frame, so
      // mid-morph the glyph keeps its size; paired with a key's dot it
      // would shrink to a point and the frame would grow from nothing.
      final mid = ChromeStrokeGlyph.lerp(
        LucideGlyphs.smile,
        LucideGlyphs.keyboard,
        0.5,
      );
      final bounds = mid.path.getBounds();
      expect(bounds.width, greaterThan(18));
      expect(bounds.height, greaterThan(14));
    });
  });

  group('unpaired contours', () {
    // The glyphs whose morphs left the old icon's marks on screen past the
    // morph: a keyboard's keys have no partner in a face or a picture.
    final pairs = {
      'keyboard to smile': (LucideGlyphs.keyboard, LucideGlyphs.smile),
      'smile to keyboard': (LucideGlyphs.smile, LucideGlyphs.keyboard),
      'keyboard to image-play': (LucideGlyphs.keyboard, LucideGlyphs.imagePlay),
      'image-play to keyboard': (LucideGlyphs.imagePlay, LucideGlyphs.keyboard),
    };

    // How far [point] is from [glyph]'s strokes' centre lines, in grid
    // units, measured on the outline sampled every hundredth of a unit.
    double distanceToInk(ChromeStrokeGlyph glyph, Offset point) {
      var best = double.infinity;
      for (final metric in glyph.path.computeMetrics()) {
        for (var d = 0.0; d <= metric.length; d += 0.01) {
          final p = metric.getTangentForOffset(d)!.position;
          best = math.min(best, (p - point).distance);
        }
      }
      return best;
    }

    double farthestFromInk(ChromeStrokeGlyph frame, ChromeStrokeGlyph ink) {
      var worst = 0.0;
      for (final metric in frame.path.computeMetrics()) {
        for (var d = 0.0; d <= metric.length; d += 0.25) {
          final p = metric.getTangentForOffset(d)!.position;
          worst = math.max(worst, distanceToInk(ink, p));
        }
      }
      return worst;
    }

    for (final MapEntry(key: name, value: (from, to)) in pairs.entries) {
      test('$name: the morph ends on the target and starts on the source', () {
        expect(ChromeStrokeGlyph.lerp(from, to, 1), same(to));
        expect(ChromeStrokeGlyph.lerp(from, to, 0), same(from));
        // A hundredth from either end, every stroke of the frame lies on
        // the end glyph's strokes, give or take a hundredth of the way it
        // travels and the corners its resampled outline cuts (under half a
        // unit; a stroke is 2 wide): nothing of the other glyph is left
        // over as a dot of its own. A contour that collapsed into its own
        // centre stays well over a unit away from the ink to the very end.
        expect(
          farthestFromInk(ChromeStrokeGlyph.lerp(from, to, 0.99), to),
          lessThan(0.5),
        );
        expect(
          farthestFromInk(ChromeStrokeGlyph.lerp(from, to, 0.01), from),
          lessThan(0.5),
        );
      });

      test('$name: the last frames of an eased morph draw only the '
          'target', () async {
        // The icon morph's motion: 350 ms eased out, at 30 frames a second.
        // Its last three frames are within a thousandth of the end, where
        // the paired contours have arrived (a few hundredths of a pixel off):
        // they cover nothing the target does not. A contour left without a
        // partner must have arrived too, not stay a dot of its own until the
        // morph's last frame (the geometry above holds the earlier ones).
        // The morph's frames are resampled outlines, which cut the target's
        // curves a little: a frame is held to the target and to its
        // resampled outline drawn together.
        const curve = Curves.easeOutQuint;
        final settled = ChromeStrokeGlyph.polylines(to.samples(to.grid));
        final ideal = await StrokeGlyphPixels.coverage(
          (canvas, size) {
            to.paint(canvas, size, _ink);
            settled.paint(canvas, size, _ink);
          },
          _box,
          pixelRatio: 3,
        );
        for (var frame = 8; frame <= 10; frame++) {
          final t = curve.transform(frame / 10.5);
          final morph = ChromeStrokeGlyph.lerp(from, to, t);
          final drawn = await StrokeGlyphPixels.coverage(
            (canvas, size) => morph.paint(canvas, size, _ink),
            _box,
            pixelRatio: 3,
          );
          expect(
            StrokeGlyphPixels.protrusion(drawn, ideal),
            0,
            reason: 'frame $frame (t $t)',
          );
        }
      });
    }
  });

  group('joints', () {
    for (final ratio in _ratios) {
      // A quarter unit is under the antialiasing at 1x.
      if (ratio > 1) {
        test('separate segments bulge at a corner at ${ratio}x', () async {
          // The cause the primitive removes: two segments whose round caps
          // meet a quarter unit apart at the tip.
          final bump = await _protrusion(
            (canvas, _) => _segments(canvas, [
              (const Offset(5, 12.25), const Offset(12, 5)),
              (const Offset(5, 11.75), const Offset(12, 19)),
            ]),
            (canvas, size) => const ChromeStrokeGlyph.polylines([
              [Offset(12, 5), Offset(5, 12), Offset(12, 19)],
            ]).paint(canvas, size, _ink),
            ratio,
          );
          expect(bump, greaterThan(0));
        });
      }

      test('Lucide glyphs keep their corners joined at ${ratio}x', () async {
        // The generated data keeps each polyline one contour, so its corners
        // are joins, not caps: drawn, it covers nothing its polylines do not.
        final cases = {
          LucideGlyphs.arrowLeft: const ChromeStrokeGlyph.polylines([
            [Offset(12, 19), Offset(5, 12), Offset(12, 5)],
            [Offset(19, 12), Offset(5, 12)],
          ]),
          LucideGlyphs.check: const ChromeStrokeGlyph.polylines([
            [Offset(20, 6), Offset(9, 17), Offset(4, 12)],
          ]),
          LucideGlyphs.x: const ChromeStrokeGlyph.polylines([
            [Offset(18, 6), Offset(6, 18)],
            [Offset(6, 6), Offset(18, 18)],
          ]),
        };
        for (final MapEntry(key: lucide, value: ideal) in cases.entries) {
          final bump = await _protrusion(
            (canvas, size) => lucide.paint(canvas, size, _ink),
            (canvas, size) => ideal.paint(canvas, size, _ink),
            ratio,
          );
          expect(bump, 0, reason: '$lucide');
        }
      });
    }
  });

  group('paint', () {
    test('scales the grid and the stroke with the size', () async {
      const line = ChromeStrokeGlyph.polylines([
        [Offset(4, 12), Offset(20, 12)],
      ]);
      final coverage = await StrokeGlyphPixels.coverage(
        (canvas, size) => line.paint(canvas, const Size.square(48), _ink),
        const Size.square(48),
      );
      int at(int x, int y) => coverage[y * 48 + x];
      // On 48 the stroke is 4 wide about y 24: rows 22 to 25 covered.
      expect(at(24, 22), 255);
      expect(at(24, 25), 255);
      expect(at(24, 20), 0);
      expect(at(24, 27), 0);
      // The ends (8 and 40) with their round caps.
      expect(at(7, 24), greaterThan(0));
      expect(at(4, 24), 0);
    });

    test('a one-point stroke draws a dot', () async {
      const dot = ChromeStrokeGlyph.polylines([
        [Offset(12, 12)],
      ]);
      final coverage = await StrokeGlyphPixels.coverage(
        (canvas, size) => dot.paint(canvas, size, _ink),
        _box,
      );
      expect(coverage[12 * 24 + 12], greaterThan(0));
    });

    test('a stroke that ends where it starts is a closed ring', () async {
      final ring = [
        for (var i = 0; i <= 12; i++)
          const Offset(12, 12) + Offset.fromDirection(i * math.pi / 6, 8),
      ];
      final glyph = ChromeStrokeGlyph.polylines([ring]);
      expect(glyph.path.computeMetrics().single.isClosed, isTrue);
      // Left open, its two round caps would overlap at the start.
      for (final ratio in _ratios) {
        final bump = await _protrusion(
          (canvas, size) => glyph.paint(canvas, size, _ink),
          (canvas, size) => canvas.drawPath(
            Path()..addPolygon(ring, true),
            ChromeStrokeGlyph.strokePaint(_ink),
          ),
          ratio,
        );
        expect(bump, 0, reason: '${ratio}x');
      }
    });

    testWidgets('a stroke icon draws turned and scaled in its box', (
      tester,
    ) async {
      const line = ChromeStrokeGlyph.polylines([
        [Offset(4, 12), Offset(20, 12)],
      ]);
      final key = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(
              key: key,
              child: const ChromeIconScope(
                icons: {
                  ChromeIconId('line'): ChromeIconPainter.stroke(
                    line,
                    turn: math.pi / 2,
                    scale: 0.5,
                  ),
                },
                child: ChromeIcon(ChromeIconId('line'), size: 48, color: _ink),
              ),
            ),
          ),
        ),
      );
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final coverage = (await tester.runAsync(() async {
        final image = await boundary.toImage();
        final alpha = await StrokeGlyphPixels.coverageOfImage(image);
        image.dispose();
        return alpha;
      }))!;
      int at(int x, int y) => coverage[y * 48 + x];
      // Halved and turned upright: from y 16 to 32 down the middle, 2 wide.
      expect(at(24, 20), 255);
      expect(at(23, 28), 255);
      expect(at(24, 12), 0);
      expect(at(12, 24), 0);
      expect(at(36, 24), 0);
    });
  });
}
