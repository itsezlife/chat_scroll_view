import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_open_failed_card.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_scope.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_ui/chat_ui.dart' show ChatOpeningArea, HeldOpenPolicy;
import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/synced_chat_list.dart';
import '../../../support/test_dependencies.dart';

/// A chat opened from the chat list is built at the tap and slides in with
/// its rows already laid out, or after the hold's timeout; taps while it
/// opens open nothing more.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SoftKeyboardPort$Fake keyboard;

  setUp(() => keyboard = SoftKeyboardPort$Fake());
  tearDown(() async => keyboard.dispose());

  Future<void> pumpList(
    WidgetTester tester,
    ChatFixtureLoader load, {
    CachedChatId? requested,
  }) async {
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true),
    ))!;
    addTearDown(dependencies.dispose);
    if (requested != null) {
      dependencies.notifications.opens.request(requested);
    }
    await tester.pumpWidget(
      dependencies.inject(
        App(
          start: StartDestination.chatList,
          softKeyboard: keyboard,
          chats: ChatRepository$Lab(dependencies.chat, source: load),
        ),
      ),
    );
    await SyncedChatList.load(tester);
  }

  final chat = find.byType(ChatScreen, skipOffstage: false);

  double openProgress(WidgetTester tester) =>
      ModalRoute.of(tester.element(chat))!.animation!.value;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('a chat ready within the hold slides in with its rows on the '
      'first frame it shows', (tester) async {
    final source = GeneratedChatDataSource(messageCount: 200);
    await pumpList(tester, () async => source);

    await tester.tap(SyncedChatList.row(BundledAccount.chats.first.id));
    await tester.pump();
    var held = Duration.zero;
    const frame = Duration(milliseconds: 4);
    while (openProgress(tester) == 0) {
      expect(held, lessThan(HeldOpenPolicy.timeout));
      await tester.pump(frame);
      held += frame;
    }

    // The first frame the chat is on screen already shows its messages.
    expect(find.byType(MessageBubble), findsWidgets);
    expect(find.byKey(ChatOpeningArea.spinnerKey), findsNothing);
    expect(find.byKey(ChatOpeningArea.skeletonKey), findsNothing);
    await settle(tester);
    expect(find.byType(ChatScrollView), findsOneWidget);
  });

  testWidgets('a chat slow past the hold slides in anyway, what '
      'stands for its rows there until they land', (tester) async {
    final read = Completer<ChatDataSource>();
    await pumpList(tester, () => read.future);

    await tester.tap(SyncedChatList.row(BundledAccount.chats.first.id));
    await tester.pump();
    await tester.pump(HeldOpenPolicy.timeout - const Duration(milliseconds: 5));
    expect(openProgress(tester), 0);

    await tester.pump(const Duration(milliseconds: 5));
    await tester.pump(const Duration(milliseconds: 16));
    expect(openProgress(tester), greaterThan(0));
    expect(find.byType(MessageBubble), findsNothing);
    final waits = find.byKey(ChatOpeningArea.spinnerKey);
    expect(waits, findsNothing);
    await tester.pump(ChatScope.openingDelay - HeldOpenPolicy.timeout);
    expect(waits, findsOneWidget);

    read.complete(GeneratedChatDataSource(messageCount: 200));
    await settle(tester);
    expect(find.byType(MessageBubble), findsWidgets);
    expect(waits, findsNothing);
  });

  testWidgets('a chat that fails to open within the hold slides in with its '
      'error at once', (tester) async {
    await pumpList(tester, () async => throw StateError('refused'));

    await tester.tap(SyncedChatList.row(BundledAccount.chats.first.id));
    await tester.pump();
    var held = Duration.zero;
    const frame = Duration(milliseconds: 4);
    while (openProgress(tester) == 0) {
      expect(held, lessThan(HeldOpenPolicy.timeout));
      await tester.pump(frame);
      held += frame;
    }
    expect(find.byType(ChatOpenFailedCard), findsOneWidget);
    await settle(tester);
  });

  testWidgets('a burst of taps on a row opens the chat once', (tester) async {
    final read = Completer<ChatDataSource>();
    await pumpList(tester, () => read.future);
    final row = SyncedChatList.row(BundledAccount.chats.first.id);

    await tester.tap(row);
    await tester.tap(row, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 10));
    await tester.tap(row, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(row, warnIfMissed: false);
    expect(chat, findsOneWidget);

    read.complete(GeneratedChatDataSource(messageCount: 200));
    await settle(tester);
    expect(chat, findsOneWidget);

    // One page over the list: one back returns to it.
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(chat, findsNothing);
    expect(SyncedChatList.row(BundledAccount.chats.first.id), findsOneWidget);
  });

  testWidgets('a tap on another chat while one opens is ignored', (
    tester,
  ) async {
    final read = Completer<ChatDataSource>();
    await pumpList(tester, () => read.future);

    await tester.tap(SyncedChatList.row(BundledAccount.chats.first.id));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(
      SyncedChatList.row(BundledAccount.chats[1].id),
      warnIfMissed: false,
    );
    await tester.pump(HeldOpenPolicy.timeout);
    await tester.tap(
      SyncedChatList.row(BundledAccount.chats[1].id),
      warnIfMissed: false,
    );

    read.complete(GeneratedChatDataSource(messageCount: 200));
    await settle(tester);
    expect(chat, findsOneWidget);
    expect(
      tester.widget<ChatScreen>(chat).chatId,
      BundledAccount.chats.first.id,
    );
  });

  testWidgets('a chat asked for before the app was up (a notification that '
      'launched it) opens over the list once the list has it', (tester) async {
    final asked = BundledAccount.chats[1].id;
    await pumpList(
      tester,
      () async => GeneratedChatDataSource(messageCount: 200),
      requested: asked,
    );
    await settle(tester);
    expect(tester.widget<ChatScreen>(chat).chatId, asked);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(chat, findsNothing);
    expect(SyncedChatList.row(asked), findsOneWidget);
  });
}
