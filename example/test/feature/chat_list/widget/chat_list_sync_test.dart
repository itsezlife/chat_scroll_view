/// The app composed with account sync: the chat list is the chat list
/// skin over the synced chats, its rows show the server's newest message
/// and unread count, and a peer's post reaches them through the update log.
///
/// **Seam:** the app's own initialization with account sync on, over the
/// test environment, and the chat list screen it opens on.
library;

import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeCounterBadge;
import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:flutter/material.dart';
import 'package:flutter_md/flutter_md.dart' show MarkdownWidget;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_soft_keyboard.dart';
import '../../../support/test_dependencies.dart';

// A row's preview line holding [text]: the markdown the row draws it with.
Finder _preview(String text) => find.byWidgetPredicate(
  (widget) =>
      widget is MarkdownWidget && widget.markdown.markdown.contains(text),
  description: 'a preview with "$text"',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a peer\'s post shows in its chat\'s row with the unread '
      'count, the other rows as they were', (tester) async {
    final keyboard = FakeSoftKeyboard();
    addTearDown(keyboard.dispose);
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true),
    ))!;
    addTearDown(dependencies.dispose);
    final sync = dependencies.accountSync!;
    await tester.pumpWidget(
      dependencies.inject(
        ChatDemoApp(start: StartDestination.chatList, softKeyboard: keyboard),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    await tester.pump();
    final ada = ChatListScreen.demoEntries[1];
    // Ada's history ends with a sticker: the row names it by its emoji, then
    // the word for a sticker in the app's strings.
    expect(_preview('❤️ '), findsOneWidget);

    sync.log!.postPeer(ada.id, body: 'Are you there?');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();

    expect(_preview('Are you there?'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(ValueKey<Object>(CachedChatId(ada.id))),
        matching: find.byWidgetPredicate(
          (widget) => widget is ChromeCounterBadge && widget.count == 1,
        ),
      ),
      findsOneWidget,
    );
    expect(_preview(ChatListScreen.demoEntries[0].preview), findsOneWidget);
    // The row's slide to the top runs to its end, and the list's first
    // page, asked while the list was empty at its first build, is answered
    // after the demo server's latency. A row with a hidden spoiler keeps its
    // dust moving, so the list never settles: the time is pumped instead.
    await tester.pump(const Duration(milliseconds: 300));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  });
}
