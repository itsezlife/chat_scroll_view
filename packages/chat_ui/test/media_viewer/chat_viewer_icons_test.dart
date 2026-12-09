/// The chat viewer's own icons: the settings button's speed badge, which
/// rolls as the speed changes, and the stroke glyphs of the loop and the
/// message rows.
///
/// **Seam:** `ChatViewerSettingsIcon` and `ChatViewerGlyph.icon` pumped in an
/// icon theme, read through the frames they schedule and what they paint.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: IconTheme(
    data: const IconThemeData(size: 24, color: Color(0xFFFFFFFF)),
    child: Center(child: child),
  ),
);

void main() {
  group('the speed badge', () {
    test('says the speed, none at normal speed', () {
      for (final (speed, badge) in const [
        (1.0, ''),
        (1.0004, ''),
        (1.5, '1.5x'),
        (2.0, '2x'),
        (0.2, '0.2x'),
      ]) {
        expect(ChatViewerSettingsIcon.badgeOf(speed), badge, reason: '$speed');
      }
    });

    testWidgets('rolls to a new speed and settles; the same speed again '
        'moves nothing', (tester) async {
      await tester.pumpWidget(_host(const ChatViewerSettingsIcon(speed: 1)));
      expect(find.byType(ChromeIcon), findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.pumpWidget(_host(const ChatViewerSettingsIcon(speed: 1.5)));
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.pumpWidget(_host(const ChatViewerSettingsIcon(speed: 1.5)));
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.pumpWidget(_host(const ChatViewerSettingsIcon(speed: 2)));
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pumpAndSettle();
    });

    testWidgets('draws its pill once a speed other than normal shows, and '
        'none at normal speed', (tester) async {
      RenderCustomPaint badge() => tester.renderObject<RenderCustomPaint>(
        find
            .descendant(
              of: find.byType(ChatViewerSettingsIcon),
              matching: find.byType(CustomPaint),
            )
            .first,
      );
      await tester.pumpWidget(_host(const ChatViewerSettingsIcon(speed: 1)));
      expect(badge(), isNot(paints..rrect()));

      await tester.pumpWidget(_host(const ChatViewerSettingsIcon(speed: 1.5)));
      await tester.pumpAndSettle();
      expect(
        badge(),
        paints
          ..rrect()
          ..rrect(color: const Color(0xFFFFFFFF)),
      );
    });
  });

  testWidgets('the glyphs draw in the icon theme\'s colour at its size', (
    tester,
  ) async {
    for (final glyph in ChatViewerGlyph.values) {
      await tester.pumpWidget(_host(glyph.icon));
      final paint = find.descendant(
        of: find.byType(Center),
        matching: find.byType(CustomPaint),
      );
      expect(tester.getSize(paint), const Size.square(24), reason: glyph.name);
      expect(
        tester.renderObject<RenderCustomPaint>(paint),
        paints..path(color: const Color(0xFFFFFFFF)),
        reason: glyph.name,
      );
    }
  });
}
