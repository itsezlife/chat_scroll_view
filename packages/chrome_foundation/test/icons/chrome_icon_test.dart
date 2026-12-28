import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/src/icons/lucide/lucide_glyphs.dart';
import 'package:chrome_foundation/src/icons/lucide/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphnext/morphnext.dart';

Widget _host(Widget child, {ChromeMotionSpeed? speed}) => Directionality(
  textDirection: TextDirection.ltr,
  child: ChromeMotionScope(
    speed: speed,
    child: Center(child: child),
  ),
);

// Material font glyphs for the emoji toggle and send: a host's own font,
// for the tests of the font forms that need no font loading.
const Map<ChromeIconId, ChromeIconPainter> _fonts = {
  ChromeIconId.emoji: ChromeIconPainter.font(Icons.emoji_emotions_outlined),
  ChromeIconId.keyboard: ChromeIconPainter.font(Icons.keyboard_alt_outlined),
  ChromeIconId.send: ChromeIconPainter.font(Icons.send_rounded),
};

void _fill(Canvas canvas, Size size, Color color) =>
    canvas.drawRect(Offset.zero & size, Paint()..color = color);

Widget _fontHost(Widget child, {ChromeMotionSpeed? speed}) => _host(
  ChromeIconScope(icons: _fonts, child: child),
  speed: speed,
);

// Stroke glyphs for the emoji toggle and the move pair: a host's stroke
// icons, for the tests of the stroke morph.
const Map<ChromeIconId, ChromeIconPainter> _strokes = {
  ChromeIconId.emoji: ChromeIconPainter.stroke(LucideGlyphs.smile),
  ChromeIconId.keyboard: ChromeIconPainter.stroke(LucideGlyphs.keyboard),
  ChromeIconId.gif: ChromeIconPainter.stroke(LucideGlyphs.imagePlay),
  ChromeIconId.moveUp: ChromeIconPainter.stroke(LucideGlyphs.arrowUpToLine),
  ChromeIconId.moveDown: ChromeIconPainter.stroke(LucideGlyphs.arrowDownToLine),
};

Widget _strokeHost(Widget child) =>
    _host(ChromeIconScope(icons: _strokes, child: child));

void main() {
  group('ChromeIcon', () {
    testWidgets('draws the stock font glyph for an id', (tester) async {
      await tester.pumpWidget(
        _host(
          const ChromeIcon(
            ChromeIconId.send,
            size: 20,
            color: Color(0xFF123456),
          ),
        ),
      );
      final icon = tester.widget<Icon>(find.byType(Icon));
      expect(icon.icon, LucideIcons.sendHorizontal);
      expect(icon.size, 20);
      expect(icon.color, const Color(0xFF123456));
      expect(tester.getSize(find.byType(ChromeIcon)), const Size(20, 20));
    });

    testWidgets('a stroke painter strokes its glyph as one path', (
      tester,
    ) async {
      await tester.pumpWidget(
        _strokeHost(
          const ChromeIcon(
            ChromeIconId.emoji,
            size: 20,
            color: Color(0xFF123456),
          ),
        ),
      );
      expect(find.byType(Icon), findsNothing);
      // One path, stroked 2 wide in the glyph's grid (scaled with the icon).
      expect(
        find.descendant(
          of: find.byType(ChromeIcon),
          matching: find.byType(CustomPaint),
        ),
        paints..path(
          color: const Color(0xFF123456),
          style: PaintingStyle.stroke,
          strokeWidth: 2,
        ),
      );
    });

    testWidgets('a font painter draws its glyph as an icon', (tester) async {
      await tester.pumpWidget(
        _fontHost(
          const ChromeIcon(
            ChromeIconId.send,
            size: 20,
            color: Color(0xFF123456),
          ),
        ),
      );
      final icon = tester.widget<Icon>(find.byType(Icon));
      expect(icon.icon, Icons.send_rounded);
      expect(icon.size, 20);
      expect(icon.color, const Color(0xFF123456));
    });

    testWidgets('an unknown id draws the fallback glyph', (tester) async {
      late ChromeIconPainter painter;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) {
              painter = ChromeIconScope.of(
                context,
              ).painterFor(const ChromeIconId('missing'));
              return const ChromeIcon(ChromeIconId('missing'));
            },
          ),
        ),
      );
      expect(painter, ChromeIconRegistry.fallback);
      expect(tester.widget<Icon>(find.byType(Icon)).icon, LucideIcons.circle);
    });

    testWidgets('a stroke painter draws turned, scaled and weighted', (
      tester,
    ) async {
      const glyph = ChromeStrokeGlyph.polylines([
        [Offset(4, 12), Offset(20, 12)],
      ]);
      await tester.pumpWidget(
        _host(
          const ChromeIconScope(
            icons: {
              ChromeIconId('line'): ChromeIconPainter.stroke(
                glyph,
                weight: 1.5,
                turn: math.pi / 2,
                scale: 0.5,
              ),
            },
            child: ChromeIcon(ChromeIconId('line'), size: 48),
          ),
        ),
      );
      final paint = find.descendant(
        of: find.byType(ChromeIcon),
        matching: find.byType(CustomPaint),
      );
      // Turned a quarter about the centre and halved: the horizontal line
      // stands upright, 16 long on the 48 box (32 at full scale). The path is
      // in grid units, under the canvas transform.
      expect(paint, paints..path(strokeWidth: 1.5));
    });

    testWidgets('a scope registration supplies a custom painter', (
      tester,
    ) async {
      Color? paintedWith;
      Size? paintedSize;
      await tester.pumpWidget(
        _host(
          ChromeIconScope(
            icons: {
              const ChromeIconId('host-dot'): ChromeIconPainter.paint((
                canvas,
                size,
                color,
              ) {
                paintedWith = color;
                paintedSize = size;
              }),
            },
            child: const ChromeIcon(
              ChromeIconId('host-dot'),
              size: 30,
              color: Color(0xFF00FF00),
            ),
          ),
        ),
      );
      expect(paintedWith, const Color(0xFF00FF00));
      expect(paintedSize, const Size(30, 30));
      expect(find.byType(Icon), findsNothing);
    });

    testWidgets('an inner scope adds to the outer one', (tester) async {
      await tester.pumpWidget(
        _host(
          const ChromeIconScope(
            icons: {ChromeIconId('outer'): ChromeIconPainter.font(Icons.star)},
            child: ChromeIconScope(
              icons: {ChromeIconId('inner'): ChromeIconPainter.font(Icons.add)},
              child: Column(
                children: [
                  ChromeIcon(ChromeIconId('outer')),
                  ChromeIcon(ChromeIconId('inner')),
                ],
              ),
            ),
          ),
        ),
      );
      final glyphs = tester
          .widgetList<Icon>(find.byType(Icon))
          .map((i) => i.icon);
      expect(glyphs, [Icons.star, Icons.add]);
    });

    testWidgets('a font painter draws its glyph turned and scaled', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const ChromeIconScope(
            icons: {
              ChromeIconId('tilted'): ChromeIconPainter.font(
                Icons.send,
                turn: math.pi / 15,
                scale: 22 / 24,
              ),
            },
            child: ChromeIcon(ChromeIconId('tilted'), size: 24),
          ),
        ),
      );
      final icon = tester.widget<Icon>(find.byType(Icon));
      expect(icon.icon, Icons.send);
      expect(icon.size, 22);
      expect(_turnOf(tester), closeTo(math.pi / 15, 1e-9));
      // The icon box keeps the requested size, so the layout does not move.
      expect(tester.getSize(find.byType(ChromeIcon)), const Size(24, 24));
    });

    testWidgets('an upright, unscaled font painter adds no transform', (
      tester,
    ) async {
      await tester.pumpWidget(_fontHost(const ChromeIcon(ChromeIconId.send)));
      expect(
        find.descendant(
          of: find.byType(ChromeIcon),
          matching: find.byType(Transform),
        ),
        findsNothing,
      );
    });

    testWidgets('without a scope the stock registry applies', (tester) async {
      late ChromeIconRegistry seen;
      await tester.pumpWidget(
        Builder(
          builder: (c) {
            seen = ChromeIconScope.of(c);
            return const SizedBox();
          },
        ),
      );
      expect(seen, ChromeIconRegistry.stock);
    });

    testWidgets('exposes a semantic label only when given', (tester) async {
      await tester.pumpWidget(
        _host(const ChromeIcon(ChromeIconId.send, semanticLabel: 'Send')),
      );
      expect(find.bySemanticsLabel('Send'), findsOneWidget);
      await tester.pumpWidget(_host(const ChromeIcon(ChromeIconId.send)));
      expect(find.bySemanticsLabel('Send'), findsNothing);
    });
  });

  // For a caller that paints and has no widget to put.
  for (final (name, painter, scale) in [
    ('a font glyph', const ChromeIconPainter.font(Icons.square), 1.0),
    (
      'a scaled one',
      const ChromeIconPainter.font(Icons.square, scale: 0.5),
      0.5,
    ),
    ('strokes', const ChromeIconPainter.stroke(LucideGlyphs.smile), 1.0),
    ('a callback', const ChromeIconPainter.paint(_fill), 1.0),
  ]) {
    test('$name is drawn on a canvas, in its box', () {
      final canvas = TestRecordingCanvas();
      painter.draw(canvas, const Size(40, 40), const Color(0xFF00FF00));
      final scales = [
        for (final call in canvas.invocations)
          if (call.invocation.memberName == #scale)
            call.invocation.positionalArguments.first,
      ];
      expect(scales.firstOrNull ?? 1, scale);
      expect(
        canvas.invocations.map((call) => call.invocation.memberName),
        anyElement(anyOf(#drawParagraph, #drawPath, #drawRect)),
      );
    });
  }

  group('AnimatedChromeIcon', () {
    testWidgets('morphs between two font ids without remounting', (
      tester,
    ) async {
      Widget app(ChromeIconId id) =>
          _fontHost(AnimatedChromeIcon(id, size: 24));
      await tester.pumpWidget(app(ChromeIconId.emoji));
      final firstState = tester.state(find.byType(AnimatedMorphIcon));
      expect(
        tester.widget<AnimatedMorphIcon>(find.byType(AnimatedMorphIcon)).icon,
        Icons.emoji_emotions_outlined,
      );

      await tester.pumpWidget(app(ChromeIconId.keyboard));
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        tester.widget<AnimatedMorphIcon>(find.byType(AnimatedMorphIcon)).icon,
        Icons.keyboard_alt_outlined,
      );
      expect(
        tester.state(find.byType(AnimatedMorphIcon)),
        same(firstState),
        reason: 'the same state morphs; a remount would pop',
      );
      await tester.pumpAndSettle();
    });

    for (final (from, to) in [
      (ChromeIconId.emoji, ChromeIconId.keyboard),
      (ChromeIconId.attach, ChromeIconId.gif),
    ]) {
      testWidgets('stock ${from.value} morphs into ${to.value} through the '
          'font morph', (tester) async {
        Widget app(ChromeIconId id) => _host(AnimatedChromeIcon(id, size: 24));
        await tester.pumpWidget(app(from));
        final first = tester.state(find.byType(AnimatedMorphIcon));
        await tester.pumpWidget(app(to));
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          tester.widget<AnimatedMorphIcon>(find.byType(AnimatedMorphIcon)).icon,
          switch (ChromeIconRegistry.stock.painterFor(to)) {
            ChromeIconPainter$Font(:final icon) => icon,
            _ => fail('${to.value} is not a font glyph'),
          },
        );
        expect(tester.state(find.byType(AnimatedMorphIcon)), same(first));
        await tester.pumpAndSettle();
      });
    }

    testWidgets('morphs between two stroke ids without a cross-fade', (
      tester,
    ) async {
      Widget app(ChromeIconId id) =>
          _strokeHost(AnimatedChromeIcon(id, size: 24));
      await tester.pumpWidget(app(ChromeIconId.emoji));
      final paint = find.descendant(
        of: find.byType(AnimatedChromeIcon),
        matching: find.byType(CustomPaint),
      );
      final first = tester.element(paint);

      await tester.pumpWidget(app(ChromeIconId.keyboard));
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.hasRunningAnimations, isTrue);
      expect(paint, findsOneWidget, reason: 'one glyph morphing, not two');
      expect(tester.element(paint), same(first), reason: 'no remount');
      expect(
        tester
            .widgetList<FadeTransition>(find.byType(FadeTransition))
            .map((f) => f.opacity.value),
        everyElement(1.0),
      );
      // Mid-morph the strokes are the resampled mix: one path still.
      expect(paint, paints..path(style: PaintingStyle.stroke));

      await tester.pumpAndSettle();
      expect(tester.element(paint), same(first));
    });

    testWidgets('a stroke morph follows the iconMorph motion role', (
      tester,
    ) async {
      Widget app(ChromeIconId id) => _strokeHost(AnimatedChromeIcon(id));
      await tester.pumpWidget(app(ChromeIconId.moveUp));
      await tester.pumpWidget(app(ChromeIconId.moveDown));
      final duration = const ChromeMotion.standard().iconMorph.duration;
      await tester.pump();
      await tester.pump(duration - const Duration(milliseconds: 1));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pump(const Duration(milliseconds: 2));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('a turned glyph morphs into an upright one and turns back', (
      tester,
    ) async {
      Widget app(ChromeIconId id) => _host(
        ChromeIconScope(
          icons: const {
            ChromeIconId('tilted-send'): ChromeIconPainter.font(
              Icons.send,
              turn: math.pi / 15,
            ),
            ChromeIconId('check'): ChromeIconPainter.font(Icons.check),
          },
          child: AnimatedChromeIcon(id, size: 24),
        ),
      );
      await tester.pumpWidget(app(const ChromeIconId('tilted-send')));
      final firstState = tester.state(find.byType(AnimatedMorphIcon));
      expect(_turnOf(tester), closeTo(math.pi / 15, 1e-9));

      await tester.pumpWidget(app(const ChromeIconId('check')));
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        tester.state(find.byType(AnimatedMorphIcon)),
        same(firstState),
        reason: 'one morphing glyph, not a cross-fade of two',
      );
      // No cross-fade: one child, fully opaque.
      expect(find.byType(AnimatedMorphIcon), findsOneWidget);
      expect(
        tester
            .widgetList<FadeTransition>(find.byType(FadeTransition))
            .map((f) => f.opacity.value),
        everyElement(1.0),
      );
      final mid = _turnOf(tester);
      expect(mid, greaterThan(0));
      expect(mid, lessThan(math.pi / 15));

      await tester.pumpAndSettle();
      expect(_turnOf(tester), closeTo(0, 1e-9));
      expect(
        tester.widget<AnimatedMorphIcon>(find.byType(AnimatedMorphIcon)).icon,
        Icons.check,
      );
    });

    testWidgets('an upright glyph morphs into a turned one', (tester) async {
      Widget app(ChromeIconId id) => _host(
        ChromeIconScope(
          icons: const {
            ChromeIconId('tilted-send'): ChromeIconPainter.font(
              Icons.send,
              turn: math.pi / 15,
            ),
            ChromeIconId('check'): ChromeIconPainter.font(Icons.check),
          },
          child: AnimatedChromeIcon(id, size: 24),
        ),
      );
      await tester.pumpWidget(app(const ChromeIconId('check')));
      final firstState = tester.state(find.byType(AnimatedMorphIcon));

      await tester.pumpWidget(app(const ChromeIconId('tilted-send')));
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        tester.state(find.byType(AnimatedMorphIcon)),
        same(firstState),
        reason: 'the state survives the turn leaving zero; a remount pops',
      );
      final mid = _turnOf(tester);
      expect(mid, greaterThan(0));
      expect(mid, lessThan(math.pi / 15));

      await tester.pumpAndSettle();
      expect(_turnOf(tester), closeTo(math.pi / 15, 1e-9));
      expect(tester.state(find.byType(AnimatedMorphIcon)), same(firstState));
    });

    testWidgets('instant speed swaps the glyph without a morph widget', (
      tester,
    ) async {
      Widget app(ChromeIconId id) =>
          _fontHost(AnimatedChromeIcon(id), speed: ChromeMotionSpeed.instant);
      await tester.pumpWidget(app(ChromeIconId.emoji));
      await tester.pumpWidget(app(ChromeIconId.keyboard));
      expect(find.byType(AnimatedMorphIcon), findsNothing);
      expect(
        tester.widget<Icon>(find.byType(Icon)).icon,
        Icons.keyboard_alt_outlined,
      );
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('a custom painter on either side cross-fades', (tester) async {
      var paints = 0;
      Widget app(ChromeIconId id) => _host(
        ChromeIconScope(
          icons: {
            ..._fonts,
            const ChromeIconId('host-dot'): ChromeIconPainter.paint((_, _, _) {
              paints++;
            }),
          },
          child: AnimatedChromeIcon(id),
        ),
      );
      await tester.pumpWidget(app(ChromeIconId.emoji));
      await tester.pumpWidget(app(const ChromeIconId('host-dot')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(FadeTransition), findsWidgets);
      expect(
        find.byType(AnimatedMorphIcon),
        findsOneWidget,
        reason: 'the outgoing font glyph is still fading out',
      );
      await tester.pumpAndSettle();
      expect(find.byType(AnimatedMorphIcon), findsNothing);
      expect(paints, greaterThan(0));
    });

    testWidgets('the fade follows the fade motion role', (tester) async {
      Widget app(ChromeIconId id) => _host(
        ChromeIconScope(
          icons: {
            const ChromeIconId('host-dot'): ChromeIconPainter.paint(
              (_, _, _) {},
            ),
          },
          child: AnimatedChromeIcon(id),
        ),
      );
      await tester.pumpWidget(app(ChromeIconId.emoji));
      await tester.pumpWidget(app(const ChromeIconId('host-dot')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 199));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pump(const Duration(milliseconds: 2));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}

/// The rotation of the single icon under test, in radians.
double _turnOf(WidgetTester tester) {
  final transforms = tester.widgetList<Transform>(
    find.ancestor(
      of: find
          .byWidgetPredicate((w) => w is Icon || w is AnimatedMorphIcon)
          .first,
      matching: find.byType(Transform),
    ),
  );
  var turn = 0.0;
  for (final t in transforms) {
    final m = t.transform.storage;
    turn += math.atan2(m[1], m[0]);
  }
  return turn;
}
