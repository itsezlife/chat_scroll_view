/// A chat's unread reactions, from the chat list's heart to the server's
/// count: opening the chat reads none that is not in view, the side control
/// counts them and goes to the oldest, and what comes into view is read
/// once.
///
/// **Seam:** the app's own initialization with account sync on, the chat
/// screen it opens, and the demo server's update log behind it.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatScrollView;
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const chat = ChatId('ada');

  late Dependencies dependencies;

  SyncSource$Fake log() => dependencies.serverLog;

  Future<void> idle(WidgetTester tester, Duration time) async {
    await tester.runAsync(() => Future<void>.delayed(time));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  void react(int message) => log().peerReacts(
    chat,
    message,
    peer: const UserId(900001),
    reactions: const [Reaction.emoji('❤️')],
    toUser: true,
  );

  Future<void> pumpList(WidgetTester tester) async {
    rootBundle.clear();
    tester.view
      ..physicalSize = const Size(400, 860)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true),
    ))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        App(start: StartDestination.chatList, softKeyboard: keyboard),
      ),
    );
    await idle(tester, const Duration(milliseconds: 600));
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey<Object>(chat)));
    for (var i = 0; i < 4; i++) {
      await idle(tester, const Duration(milliseconds: 150));
    }
    await idle(tester, const Duration(seconds: 1));
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await idle(tester, const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 4));
  }

  // A way to a message far off loads its rows first.
  Future<void> untilUnread(WidgetTester tester, int left) async {
    for (var i = 0; i < 20 && log().unreadReactionsOf(chat) != left; i++) {
      await idle(tester, const Duration(milliseconds: 100));
    }
    expect(log().unreadReactionsOf(chat), left);
    await idle(tester, const Duration(milliseconds: 300));
  }

  final control = find.byType(UnreadReactionsControl);
  UnreadReactionsController controller(WidgetTester tester) =>
      tester.widget<UnreadReactionsControl>(control).controller;
  int count(WidgetTester tester) => controller(tester).state.data.count;

  testWidgets('those out of view stay unread as the chat opens; each press '
      'goes to the oldest, which is read by sight', (tester) async {
    await pumpList(tester);
    react(3);
    react(20);
    await idle(tester, const Duration(milliseconds: 300));
    expect(log().unreadReactionsOf(chat), 2);

    await open(tester);
    expect(log().unreadReactionsOf(chat), 2);
    expect(count(tester), 2);

    await tester.tap(control);
    await tester.tap(control, warnIfMissed: false);
    await untilUnread(tester, 1);
    expect(count(tester), 1);

    await tester.tap(control);
    await untilUnread(tester, 0);
    expect(count(tester), 0);
    await leave(tester);
  });

  testWidgets('one that comes to a message in view is read at once; read '
      'all takes the rest', (tester) async {
    await pumpList(tester);
    react(3);
    react(4);
    await idle(tester, const Duration(milliseconds: 300));
    await open(tester);
    await tester.fling(
      find.byType(ChatScrollView),
      const Offset(0, -3000),
      4000,
    );
    await idle(tester, const Duration(seconds: 1));
    final newest = dependencies.accountSync.summaries.value
        .firstWhere((summary) => summary.chat == chat)
        .topMessage!
        .id;
    react(newest);
    await idle(tester, const Duration(milliseconds: 300));
    await idle(tester, const Duration(milliseconds: 300));
    expect(log().unreadReactionsOf(chat), 2, reason: 'the older two');
    expect(count(tester), 2);

    await tester.longPress(control);
    await idle(tester, const Duration(milliseconds: 100));
    await tester.tap(find.text(TestL10n.chrome.reaction.readAll));
    await tester.pump();
    expect(count(tester), 0, reason: 'at once');
    await untilUnread(tester, 0);
    expect(find.byType(ChromeMenuBody), findsNothing);
    expect(count(tester), 0);
    await leave(tester);
  });
}
