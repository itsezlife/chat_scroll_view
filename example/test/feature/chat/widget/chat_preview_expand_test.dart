/// The real chat screen in a chat preview's card and through its expand:
/// in the card the chat keeps no room for a composer (its rows reach the
/// card's bottom edge); the expand relayouts it as the full chat in the
/// frame the card snaps, the composer's room reserved in that frame and its
/// rows moved up over it, keeping their distance to the band's bottom edge
/// (at the tail and scrolled away), and nothing moves after; a press
/// held in the card does nothing (no message menu, no selection, no
/// expand); a tap on a row expands and follows no link.
///
/// **Seam:** `ChatListPreview.show` from a page of the app's chrome, its
/// chat the real chat screen on a generated source, its expand pushing
/// `AppPageRoute.expanded`; read back through the rows' painted rects.
library;

import 'package:chat_composer/chat_composer.dart' show ComposerView;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatScrollView;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/demo_chat_theme.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_viewport_insets.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/demo_markdown_theme.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart'
    show DemoMessageBubble;
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_soft_keyboard.dart';
import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;
  late BuildContext list;
  late ChatListPreview site;
  late PeekController peeks;

  Future<void> pumpList(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(400, 860)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final keyboard = FakeSoftKeyboard();
    addTearDown(keyboard.dispose);
    dependencies = (await tester.runAsync(createTestDependencies))!;
    addTearDown(dependencies.dispose);
    peeks = PeekController();
    addTearDown(peeks.dispose);
    site = ChatListPreview(
      peeks: peeks,
      chat: (context, chat) => WidgetChatScreen(
        dependencies: dependencies,
        chatId: const ChatId('chat'),
        chats: ChatRepository$Lab(
          dependencies,
          source: () async => GeneratedChatDataSource(messageCount: 120),
        ),
        softKeyboard: keyboard,
        title: chat.title,
      ),
      onAction: (context, chat, action) {},
      onExpand: (chat, screen) => Navigator.of(
        list,
      ).push(AppPageRoute<void>.expanded(builder: (_) => screen)),
    );
    await tester.pumpWidget(
      dependencies.inject(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AppChrome(
            dependencies: dependencies,
            child: DemoMarkdownTheme(child: DemoChatTheme(child: child!)),
          ),
          home: Builder(
            builder: (context) {
              list = context;
              return const ColoredBox(color: Color(0xFF202020));
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  // Shows the card, lets the chat lay out its rows and the card open, and
  // lifts: the card is pinned with its menu.
  Future<PeekSession<ChatSummary>> preview(WidgetTester tester) async {
    final session = site.show(
      list,
      chat: ChatSummary(chat: const CachedChatId('ada'), title: 'Ada'),
      actions: const [ChatPreviewAction.markRead],
    )!;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    session.end();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      find.byType(DemoMessageBubble),
      findsWidgets,
      reason: 'the rows are in',
    );
    return session;
  }

  Finder bubble(int id) => find
      .byWidgetPredicate(
        (widget) => widget is DemoMessageBubble && widget.message.id == id,
      )
      .first;

  // The message nearest the top of the history below the header, at least
  // partly shown: its id, the same row through the expand.
  int firstVisibleRow(WidgetTester tester) {
    final history = tester.getRect(find.byType(ChatScrollView));
    final header = tester.getRect(find.byType(ChatHeader));
    final rows =
        tester
            .widgetList<DemoMessageBubble>(find.byType(DemoMessageBubble))
            .map((bubble) => bubble.message.id)
            .where((id) {
              final rect = tester.getRect(bubble(id));
              return rect.bottom > header.bottom && rect.top < history.bottom;
            })
            .toList()
          ..sort(
            (a, b) => tester
                .getRect(bubble(a))
                .top
                .compareTo(tester.getRect(bubble(b)).top),
          );
    return rows.first;
  }

  // The bounce's scale now (1 outside it), about the window's centre.
  double bounce(WidgetTester tester) => tester
      .widgetList<Transform>(
        find.ancestor(
          of: find.byType(WidgetChatScreen),
          matching: find.byType(Transform),
        ),
      )
      .map((t) => t.transform.getMaxScaleOnAxis())
      .fold(1, (a, b) => a * b);

  // [y] on the screen as it would be with no bounce.
  double unbounced(WidgetTester tester, double y) =>
      430 + (y - 430) / bounce(tester);

  // The message lowest on the screen above the history's bottom: its id.
  int lastVisibleRow(WidgetTester tester) {
    final history = tester.getRect(find.byType(ChatScrollView));
    final rows =
        tester
            .widgetList<DemoMessageBubble>(find.byType(DemoMessageBubble))
            .map((bubble) => bubble.message.id)
            .where((id) => tester.getRect(bubble(id)).top < history.bottom)
            .toList()
          ..sort(
            (a, b) => tester
                .getRect(bubble(b))
                .bottom
                .compareTo(tester.getRect(bubble(a)).bottom),
          );
    return rows.first;
  }

  double bottomOf(WidgetTester tester, int id) =>
      tester.getRect(bubble(id)).bottom;

  // The bottom inset the chat's viewport reserves now.
  double bottomPadding(WidgetTester tester) => tester
      .widget<ChatScrollView>(find.byType(ChatScrollView))
      .bottomPadding!
      .value;

  for (final (name, scrolled) in [('at the tail', false), ('scrolled', true)]) {
    testWidgets('$name, the expand moves the rows with the band\'s bottom '
        'edge in the frame the card snaps, the back with them, and nothing '
        'moves after (within 0.5)', (tester) async {
      await pumpList(tester);
      await preview(tester);
      if (scrolled) {
        // Well away from the tail: a row a little off it is brought back
        // to the tail as the chat moves into its route, by the viewport.
        await tester.drag(
          find.byType(ChatScrollView),
          const Offset(0, 900),
          warnIfMissed: false,
        );
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }
      final row = lastVisibleRow(tester);
      final card = tester.getRect(find.byType(ChatScrollView));
      // No composer room in the card: the band's edge is the card's.
      expect(find.byType(ComposerView), findsNothing);
      expect(
        bottomPadding(tester),
        ChatViewportInsets.previewGap,
        reason: 'no composer room in a card, only the preview\'s gap',
      );
      // The row's distance to the band's bottom edge, the preview's gap
      // over the card's edge.
      final gap = card.bottom - bottomPadding(tester) - bottomOf(tester, row);
      if (!scrolled) {
        expect(
          gap,
          moreOrLessEquals(0, epsilon: 0.5),
          reason: 'the newest row the preview\'s gap over the card\'s edge',
        );
      }
      expect(find.byKey(ChatHeader.backKey), findsNothing);

      await tester.tapAt(card.center);
      // The frame the card snaps to the window: the composer is laid out
      // in its room, the back is there, and the rows have moved over it.
      await tester.pump();
      expect(find.byType(ComposerView), findsOneWidget, reason: 'full now');
      expect(find.byKey(ChatHeader.backKey), findsOneWidget);
      final composer = tester.getRect(find.byType(ComposerView));
      expect(composer.height, greaterThan(0));
      expect(
        bottomPadding(tester),
        moreOrLessEquals(860 - composer.top, epsilon: 0.5),
        reason: 'the composer\'s true room, not a seed',
      );
      final snapped = unbounced(tester, bottomOf(tester, row));
      expect(
        860 - bottomPadding(tester) - snapped,
        moreOrLessEquals(gap, epsilon: 0.5),
        reason: 'as far from the band\'s edge as from the card\'s',
      );
      for (var t = 0; t < 16; t++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          unbounced(tester, bottomOf(tester, row)),
          moreOrLessEquals(snapped, epsilon: 0.5),
          reason: 'frame $t of the expand',
        );
      }
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(bounce(tester), 1);
      expect(
        bottomOf(tester, row),
        moreOrLessEquals(snapped, epsilon: 0.5),
        reason: 'no settle after the bounce',
      );
      final route = ModalRoute.of(
        tester.element(find.byType(WidgetChatScreen)),
      );
      expect(route, isA<AppPageRoute<void>>());
      expect(route!.isCurrent, isTrue);
      Navigator.of(tester.element(find.byType(WidgetChatScreen))).pop();
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    });
  }

  testWidgets('a press held on a row does nothing: no menu, no selection, '
      'no expand; a tap then expands and follows no link', (tester) async {
    await pumpList(tester);
    final session = await preview(tester);
    final row = firstVisibleRow(tester);
    final press = await tester.startGesture(tester.getCenter(bubble(row)));
    await tester.pump(const Duration(milliseconds: 800));
    await press.up();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(session.phase.value, const PeekPhase.pinned(menu: true));
    expect(find.byType(ComposerView), findsNothing);
    expect(find.textContaining('Opening:'), findsNothing);

    await tester.tap(bubble(row));
    await tester.pump();
    expect(session.phase.value, const PeekPhase.expanding());
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.textContaining('Opening:'), findsNothing);
    Navigator.of(tester.element(find.byType(WidgetChatScreen))).pop();
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  });
}
