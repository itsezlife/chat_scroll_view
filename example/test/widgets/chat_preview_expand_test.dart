/// The real chat screen in a chat preview's card and through its expand:
/// the rows stay where they were on the screen until the card's bounce is
/// over (at the tail and scrolled away), then come down to the composer; a
/// press held in the card does nothing (no message menu, no selection, no
/// expand); a tap on a row expands and follows no link.
///
/// **Seam:** `ChatListPreview.show` from a page of the app's chrome, its
/// chat the real chat screen on a generated source, its expand pushing
/// `ChatPageRoute.expanded`; read back through the rows' painted rects.
library;

import 'package:chat_composer/chat_composer.dart' show ComposerView;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatScrollView;
import 'package:chat_scroll_view_example/src/app/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/dependencies.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/view/chat_page_route.dart';
import 'package:chat_scroll_view_example/src/features/chat/view/widget_chat_screen.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/chat_header.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_chat_theme.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_markdown_theme.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_message.dart'
    show DemoMessageBubble;
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_soft_keyboard.dart';
import '../support/test_dependencies.dart';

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
        dataSourceLoader: () async =>
            GeneratedChatDataSource(messageCount: 120),
        softKeyboard: keyboard,
        title: chat.title,
      ),
      onAction: (context, chat, action) {},
      onExpand: (chat, screen) => Navigator.of(
        list,
      ).push(ChatPageRoute<void>.expanded(builder: (_) => screen)),
    );
    await tester.pumpWidget(
      dependencies.inject(
        MaterialApp(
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

  double topOf(WidgetTester tester, int id) => tester.getRect(bubble(id)).top;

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

  for (final (name, scrolled) in [('at the tail', false), ('scrolled', true)]) {
    testWidgets('$name, the expand keeps the first visible row where it was '
        '(within 0.5) through the bounce, then it settles', (tester) async {
      await pumpList(tester);
      await preview(tester);
      if (scrolled) {
        await tester.drag(
          find.byType(ChatScrollView),
          const Offset(0, 300),
          warnIfMissed: false,
        );
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }
      final row = firstVisibleRow(tester);
      final before = topOf(tester, row);

      await tester.tapAt(tester.getRect(find.byType(ChatScrollView)).center);
      await tester.pump();
      expect(find.byType(ComposerView), findsOneWidget, reason: 'full now');
      for (var t = 0; t < 12; t++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          unbounced(tester, topOf(tester, row)),
          moreOrLessEquals(before, epsilon: 0.5),
          reason: 'frame $t of the expand',
        );
      }
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(bounce(tester), 1);
      final route = ModalRoute.of(
        tester.element(find.byType(WidgetChatScreen)),
      );
      expect(route, isA<ChatPageRoute<void>>());
      expect(route!.isCurrent, isTrue);
      if (!scrolled) {
        // Settled: the newest row sits on the composer, not where the
        // card's bottom was.
        expect(topOf(tester, row), greaterThan(before));
      }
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
