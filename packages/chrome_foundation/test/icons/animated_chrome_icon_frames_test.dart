import 'dart:typed_data';

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/src/icons/lucide/lucide_glyphs.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphnext/morphnext.dart';

import 'lucide_font_support.dart';

const Color _ink = Color(0xFF000000);
const double _size = 48;

// A device frame at 30 frames a second, the rate of the recordings that
// showed the old icon's marks lingering.
const Duration _frame = Duration(microseconds: 33333);

final GlobalKey _boundary = GlobalKey();

Widget _frameOf(
  Widget icon,
  LucideHostBundle bundle, {
  Map<ChromeIconId, ChromeIconPainter>? icons,
}) => withLucideHostBundle(
  Directionality(
    textDirection: TextDirection.ltr,
    child: ChromeIconScope(
      icons: icons ?? const {},
      child: Center(
        child: RepaintBoundary(key: _boundary, child: icon),
      ),
    ),
  ),
  bundle,
);

Future<Uint8List> _capture(WidgetTester tester) async {
  final boundary =
      _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    try {
      return await StrokeGlyphPixels.coverageOfImage(image);
    } finally {
      image.dispose();
    }
  }))!;
}

/// Pixels where [a] and [b] differ by more than [tolerance] (of 255).
int _difference(Uint8List a, Uint8List b, {int tolerance = 0}) =>
    StrokeGlyphPixels.protrusion(a, b, tolerance: tolerance) +
    StrokeGlyphPixels.protrusion(b, a, tolerance: tolerance);

/// Runs the morph from [from] to [to] frame by frame and returns the frames
/// drawn from the one the animation ended on, whether the font morph drew
/// them as outlines, and the target drawn alone.
Future<({List<Uint8List> after, bool outlines, Uint8List target})> _morph(
  WidgetTester tester,
  ChromeIconId from,
  ChromeIconId to, {
  Map<ChromeIconId, ChromeIconPainter>? icons,
}) async {
  final bundle = LucideHostBundle();
  Widget animated(ChromeIconId id) => _frameOf(
    AnimatedChromeIcon(id, size: _size, color: _ink),
    bundle,
    icons: icons,
  );
  await tester.pumpWidget(animated(from));
  await tester.pumpWidget(animated(to));
  // The font morph reads its outlines off the bundle (real I/O) before its
  // spring starts; the stroke morph starts at once.
  final morphing = find.descendant(
    of: find.byType(AnimatedMorphIcon),
    matching: find.byType(CustomPaint),
  );
  if (find.byType(AnimatedMorphIcon).evaluate().isNotEmpty) {
    for (var tries = 0; morphing.evaluate().isEmpty; tries++) {
      expect(tries, lessThan(200), reason: 'the font morph starts');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
  }
  var frames = 0;
  while (tester.hasRunningAnimations) {
    await tester.pump(_frame);
    expect(++frames, lessThan(90), reason: 'the morph settles');
  }
  final outlines = morphing.evaluate().isNotEmpty;
  final after = [await _capture(tester)];
  for (var i = 0; i < 8; i++) {
    await tester.pump(_frame);
    after.add(await _capture(tester));
  }
  await tester.pumpWidget(
    _frameOf(
      ChromeIcon(to, size: _size, color: _ink),
      bundle,
      icons: icons,
    ),
  );
  return (after: after, outlines: outlines, target: await _capture(tester));
}

void main() {
  setUpAll(loadLucideFont);

  group('stroke morph', () {
    const icons = {
      ChromeIconId.emoji: ChromeIconPainter.stroke(LucideGlyphs.smile),
      ChromeIconId.keyboard: ChromeIconPainter.stroke(LucideGlyphs.keyboard),
      ChromeIconId.gif: ChromeIconPainter.stroke(LucideGlyphs.imagePlay),
    };
    for (final (from, to) in [
      (ChromeIconId.keyboard, ChromeIconId.emoji),
      (ChromeIconId.emoji, ChromeIconId.keyboard),
      (ChromeIconId.keyboard, ChromeIconId.gif),
      (ChromeIconId.gif, ChromeIconId.keyboard),
    ]) {
      testWidgets('${from.value} to ${to.value}: the frame the morph ends on '
          'is the target exactly', (tester) async {
        final run = await _morph(tester, from, to, icons: icons);
        for (final (i, frame) in run.after.indexed) {
          expect(_difference(frame, run.target), 0, reason: 'frame +$i');
        }
      });
    }
  });

  group('font morph', () {
    for (final (from, to) in [
      (ChromeIconId.keyboard, ChromeIconId.emoji),
      (ChromeIconId.emoji, ChromeIconId.keyboard),
      (ChromeIconId.attach, ChromeIconId.gif),
      (ChromeIconId.gif, ChromeIconId.keyboard),
    ]) {
      testWidgets('${from.value} to ${to.value}: the stock glyphs morph '
          'through morphnext and end on the target', (tester) async {
        final run = await _morph(tester, from, to);
        expect(
          run.outlines,
          isTrue,
          reason: 'the outlines morph, not a swap of plain icons',
        );
        // Settled, the morph draws the target's outline as a path where
        // the icon alone draws it as text, which the text rasteriser draws a
        // little heavier: the settled frame covers nothing the target does
        // not (a mark of the old icon would), and it is the frame that
        // stays.
        for (final (i, frame) in run.after.indexed) {
          expect(
            StrokeGlyphPixels.protrusion(frame, run.target, tolerance: 96),
            0,
            reason: 'frame +$i',
          );
          expect(_difference(frame, run.after.first), 0, reason: 'frame +$i');
        }
      });
    }
  });
}
