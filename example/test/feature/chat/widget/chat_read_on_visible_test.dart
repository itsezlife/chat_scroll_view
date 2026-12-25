/// A chat reads what the reader has seen, and the chat list's count follows
/// at once: a chat opened with unread messages below the fold leaves them
/// unread until they scroll into view; each read shows in the list's count
/// before the read mark reaches the server; a preview reads nothing.
///
/// **Seam:** the app's own initialization with account sync on, the chat
/// list screen it opens on, and the demo server's update log behind it.
library;

import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatListLocalChange$ReadUpTo, ChatListLocalSlot, ChatScrollView;
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/router/app_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show PeekTiming;
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/synced_chat_list.dart';
import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const chatId = ChatId('ada');
  const chat = chatId;
  const posted = 30;

  late Dependencies dependencies;

  AccountSync sync() => dependencies.accountSync;

  // The chat's summary as the list shows it: the server's, the user's
  // changes not confirmed yet over it.
  ChatSummary shown() => sync().localChanges
      .apply(sync().summaries.value)
      .firstWhere((summary) => summary.chat == chat);

  // The chat's summary as the server has it.
  ChatSummary server() =>
      sync().summaries.value.firstWhere((summary) => summary.chat == chat);

  // The read the list shows over the server's, as far as it goes.
  int? readUpTo() =>
      switch (sync().localChanges.changeOf(chat, ChatListLocalSlot.read)) {
        ChatListLocalChange$ReadUpTo(:final upTo) => upTo,
        _ => null,
      };

  Future<void> idle(WidgetTester tester, Duration time) async {
    await tester.runAsync(() => Future<void>.delayed(time));
    await _settle(tester);
  }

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
    await SyncedChatList.until(
      tester,
      'the account',
      () => sync().summaries.value.any((summary) => summary.chat == chat),
    );
    await _settle(tester);
    final unread = server().unreadCount;
    // A peer posts more than a screen of messages while the chat is shut.
    for (var i = 0; i < posted; i++) {
      dependencies.serverLog.postPeer(chatId, body: 'Unread ${i + 1}');
    }
    await SyncedChatList.until(
      tester,
      'the posted messages',
      () => server().unreadCount == unread + posted,
    );
    await _settle(tester);
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey<Object>(chat)));
    for (var i = 0; i < 4; i++) {
      await idle(tester, const Duration(milliseconds: 150));
    }
  }

  testWidgets('opened at the first unread, the messages below the fold stay '
      'unread; the list\'s count drops at once with what scrolls into '
      'view, before the server has the read', (tester) async {
    await pumpList(tester);
    final before = server().unreadCount;
    expect(before, greaterThanOrEqualTo(posted));
    final top = server().topMessage!.id;

    await open(tester);
    expect(find.byType(ChatScreen), findsOneWidget);
    await idle(tester, const Duration(seconds: 1));
    // The rows on screen are read, and the list shows it before the server
    // has it; the newest messages were never on screen and stay unread.
    expect(readUpTo(), lessThan(top));
    expect(shown().unreadCount, greaterThan(0));
    expect(shown().unreadCount, lessThan(before));
    expect(server().readInboxMaxId, lessThan(top));

    // Down to the newest: the list shows the chat read at once, the
    // server's mark still behind it (held in the action log).
    await tester.fling(
      find.byType(ChatScrollView),
      const Offset(0, -3000),
      4000,
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(server().readInboxMaxId, lessThan(top));
    expect(readUpTo(), top);
    expect(shown().unreadCount, 0, reason: 'local first');

    // Back on the list: the row has the count of the local read; the
    // server's answer then takes its place with the same count.
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(ChatListScreen), findsOneWidget);
    expect(shown().unreadCount, 0);
    await SyncedChatList.until(
      tester,
      'the read on the server',
      () => server().readInboxMaxId == top && sync().localChanges.isEmpty,
    );
    expect(server().unreadCount, 0);
    expect(shown().unreadCount, 0);
  });

  testWidgets('a message that comes while a sheet covers the chat at its '
      'tail is read once the sheet closes', (tester) async {
    await pumpList(tester);
    await open(tester);
    await tester.fling(
      find.byType(ChatScrollView),
      const Offset(0, -3000),
      4000,
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await idle(tester, const Duration(seconds: 1));
    expect(shown().unreadCount, 0);

    // A sheet over the chat: the chat cannot be read under it.
    unawaited(
      AppSheet.show<void>(
        tester.element(find.byType(ChatScreen)),
        builder: (_) => const SizedBox(height: 200),
      ),
    );
    await _settle(tester);
    dependencies.serverLog.postPeer(chatId, body: 'While the sheet is up');
    await idle(tester, const Duration(seconds: 1));
    expect(shown().unreadCount, 1, reason: 'not seen under the sheet');

    // The sheet closes over the chat at its tail: the new message is seen.
    await tester.binding.handlePopRoute();
    await idle(tester, const Duration(seconds: 1));
    expect(shown().unreadCount, 0);
    await tester.binding.handlePopRoute();
    await idle(tester, const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('a preview reads nothing; expanded, it reads what is on screen '
      'and no more', (tester) async {
    await pumpList(tester);
    final before = server().unreadCount;
    final top = server().topMessage!.id;
    final rect = tester.getRect(find.byKey(const ValueKey<Object>(chat)));
    final gesture = await tester.startGesture(
      Offset(rect.left + 30, rect.center.dy),
    );
    await tester.pump(PeekTiming.rowHold);
    await tester.pump(const Duration(milliseconds: 1));
    await idle(tester, const Duration(milliseconds: 300));
    await gesture.up();
    await idle(tester, const Duration(seconds: 1));
    expect(find.byType(ChatScreen), findsOneWidget);
    expect(readUpTo(), isNull, reason: 'a preview is not read');
    expect(shown().unreadCount, before);

    await tester.tapAt(tester.getRect(find.byType(ChatScrollView)).center);
    await idle(tester, const Duration(seconds: 1));
    expect(readUpTo(), lessThan(top));
    expect(shown().unreadCount, greaterThan(0));
    expect(shown().unreadCount, lessThan(before));

    await tester.binding.handlePopRoute();
    await idle(tester, const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 4));
  });
}

// A few frames: the list's moves and the surfaces' opens run to their end.
// Not pumpAndSettle: the connection's status line animates while the
// account updates.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
