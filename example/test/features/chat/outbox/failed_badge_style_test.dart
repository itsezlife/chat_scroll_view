/// A failed message's error badge per platform: on Android a small red
/// square with "!" takes the status glyph's place beside the time; on iOS
/// a red circle sits outside the bubble, past its trailing edge and level
/// with its bottom, and the time shows no status; on the desktop a red
/// circle sits beside the time.
///
/// **Seam:** `DemoErrorBadgeStyle` (the presets and the per-platform
/// choice) and a failed `DemoMessageBubble` bound to a `DemoOutbox` (fake
/// transfers, a rejecting fake server), observed through the widget tree.
library;

import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/app/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_error_badge.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_message.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_message_meta.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const chat = 'c1';

  group('the presets', () {
    test('Android: a 14 px square with 1 px corners in the time, red', () {
      const style = DemoErrorBadgeStyle.android();
      expect(style.placement, DemoErrorBadgePlacement.time);
      expect(style.size, 14);
      expect(style.cornerRadius, 1);
      expect(style.color(Brightness.light), const Color(0xFFDB3535));
      expect(style.color(Brightness.dark), const Color(0xFFDB3535));
      expect(style.hitSize, 24);
      expect(style.opensMenu, isTrue);
    });

    test('iOS: a 22 px circle beside the bubble, 2 px off it, red by '
        'theme', () {
      const style = DemoErrorBadgeStyle.ios();
      expect(style.placement, DemoErrorBadgePlacement.besideBubble);
      expect(style.size, 22);
      expect(style.cornerRadius, 11);
      expect(style.gap, 2);
      expect(style.color(Brightness.light), const Color(0xFFFF3B30));
      expect(style.color(Brightness.dark), const Color(0xFFEB5545));
      expect(style.hitSize, 22);
      expect(style.opensMenu, isTrue);
    });

    test('desktop: a 16 px circle in the time, which a click does not '
        'open', () {
      const style = DemoErrorBadgeStyle.desktop();
      expect(style.placement, DemoErrorBadgePlacement.time);
      expect(style.size, 16);
      expect(style.cornerRadius, 8);
      expect(style.hitSize, 24);
      expect(style.opensMenu, isFalse);
    });
  });

  group('the choice', () {
    Future<DemoErrorBadgeStyle> styleAt(
      WidgetTester tester,
      AppPlatformPolicy platform, {
      Size size = const Size(400, 800),
    }) async {
      late DemoErrorBadgeStyle style;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: size),
          child: Builder(
            builder: (context) {
              style = DemoErrorBadgeStyle.of(context, platform: platform);
              return const SizedBox();
            },
          ),
        ),
      );
      return style;
    }

    testWidgets('follows the platform family', (tester) async {
      expect(
        await styleAt(tester, const AppPlatformPolicy.android()),
        const DemoErrorBadgeStyle.android(),
      );
      expect(
        await styleAt(tester, const AppPlatformPolicy.iOS()),
        const DemoErrorBadgeStyle.ios(),
      );
      expect(
        await styleAt(tester, const AppPlatformPolicy.desktop()),
        const DemoErrorBadgeStyle.desktop(),
      );
    });

    testWidgets('a wide browser window is the desktop', (tester) async {
      expect(
        await styleAt(
          tester,
          const AppPlatformPolicy.web(),
          size: const Size(1200, 800),
        ),
        const DemoErrorBadgeStyle.desktop(),
      );
    });
  });

  group('a failed text message', () {
    Future<void> pumpFailed(
      WidgetTester tester, {
      TextDirection direction = TextDirection.ltr,
    }) async {
      final server = DemoChatServer(peerDelay: Duration.zero);
      final demo = DemoOutbox(transfers: FakeOutboxTransfers(), server: server);
      addTearDown(demo.dispose);
      final source = GeneratedChatDataSource(messageCount: 0);
      final bound = demo.chat(chat);
      await bound.attach(source);
      server.script(chat, DemoServerScript.reject);
      final message = bound.sendText('failed')!;
      // The server answers on a timer.
      await tester.pump(const Duration(milliseconds: 50));
      expect(bound.isFailedAt(message.position), isTrue);
      final selection = ChatSelectionController();
      addTearDown(selection.dispose);
      await tester.pumpWidget(
        ChromeThemeScope(
          palette: const ChromePalette.light(),
          child: MaterialApp(
            home: Scaffold(
              body: Directionality(
                textDirection: direction,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: DemoMessageBubble(
                    message: source.getMessage(message.position)!,
                    selection: selection,
                    outbox: bound,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Rect bubbleRect(WidgetTester tester) =>
        tester.getRect(find.byType(ChatMessageChangeTransition));

    Rect drawn(WidgetTester tester) => tester.getRect(
      find.descendant(
        of: find.byType(DemoErrorBadge),
        matching: find.byType(DecoratedBox),
      ),
    );

    BoxDecoration decorationOf(WidgetTester tester) =>
        tester
                .widget<DecoratedBox>(
                  find.descendant(
                    of: find.byType(DemoErrorBadge),
                    matching: find.byType(DecoratedBox),
                  ),
                )
                .decoration
            as BoxDecoration;

    testWidgets(
      'on Android sits in the bubble, after the time',
      (tester) async {
        await pumpFailed(tester);

        final badge = drawn(tester);
        final time = tester.getRect(find.byType(DemoMessageMeta));
        expect(badge.size, const Size.square(14));
        expect(badge.left, greaterThanOrEqualTo(time.right));
        expect(bubbleRect(tester).contains(badge.center), isTrue);
        expect(decorationOf(tester).color, const Color(0xFFDB3535));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    for (final direction in TextDirection.values) {
      testWidgets('on iOS sits outside the bubble, past its trailing edge '
          'and level with its bottom (${direction.name})', (tester) async {
        await pumpFailed(tester, direction: direction);

        final bubble = bubbleRect(tester);
        final badge = drawn(tester);
        expect(badge.size, const Size.square(22));
        expect(badge.bottom, bubble.bottom);
        switch (direction) {
          case TextDirection.ltr:
            expect(badge.left, bubble.right + 2);
          case TextDirection.rtl:
            expect(badge.right, bubble.left - 2);
        }
        expect(decorationOf(tester).shape, BoxShape.circle);
        expect(decorationOf(tester).color, const Color(0xFFFF3B30));
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    testWidgets(
      'on the desktop sits in the bubble, a circle after the time',
      (tester) async {
        await pumpFailed(tester);

        final badge = drawn(tester);
        final time = tester.getRect(find.byType(DemoMessageMeta));
        expect(badge.size, const Size.square(16));
        expect(badge.left, greaterThanOrEqualTo(time.right));
        expect(bubbleRect(tester).contains(badge.center), isTrue);
        expect(decorationOf(tester).shape, BoxShape.circle);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  });
}
