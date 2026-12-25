import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_ui/chat_ui.dart' show HeldOpenPolicy;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_soft_keyboard.dart';
import '../../../support/test_dependencies.dart';

/// A chat opened from the chat list is built at the tap and slides in with
/// its rows already laid out, or after the hold's timeout; taps while it
/// opens open nothing more.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSoftKeyboard keyboard;

  setUp(() => keyboard = FakeSoftKeyboard());
  tearDown(() async => keyboard.dispose());

  Future<void> pumpList(WidgetTester tester, ChatDataSourceLoader load) async {
    final dependencies = (await tester.runAsync(createTestDependencies))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        ChatDemoApp(
          start: StartDestination.chatList,
          softKeyboard: keyboard,
          chatDataSourceLoader: load,
        ),
      ),
    );
    await tester.pump();
  }

  final chat = find.byType(WidgetChatScreen, skipOffstage: false);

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

    await tester.tap(find.byKey(ChatListScreen.tileKey(0)));
    await tester.pump();
    var held = Duration.zero;
    const frame = Duration(milliseconds: 4);
    while (openProgress(tester) == 0) {
      expect(held, lessThan(HeldOpenPolicy.timeout));
      await tester.pump(frame);
      held += frame;
    }

    // The first frame the chat is on screen already shows its messages.
    expect(find.byType(DemoMessageBubble), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await settle(tester);
    expect(find.byType(ChatScrollView), findsOneWidget);
  });

  testWidgets('a chat slow past the hold slides in anyway, its wallpaper '
      'alone until its rows land', (tester) async {
    final read = Completer<ChatDataSource>();
    await pumpList(tester, () => read.future);

    await tester.tap(find.byKey(ChatListScreen.tileKey(0)));
    await tester.pump();
    await tester.pump(HeldOpenPolicy.timeout - const Duration(milliseconds: 5));
    expect(openProgress(tester), 0);

    await tester.pump(const Duration(milliseconds: 5));
    await tester.pump(const Duration(milliseconds: 16));
    expect(openProgress(tester), greaterThan(0));
    expect(find.byType(DemoMessageBubble), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    read.complete(GeneratedChatDataSource(messageCount: 200));
    await settle(tester);
    expect(find.byType(DemoMessageBubble), findsWidgets);
  });

  testWidgets('a burst of taps on a row opens the chat once', (tester) async {
    final read = Completer<ChatDataSource>();
    await pumpList(tester, () => read.future);
    final row = find.byKey(ChatListScreen.tileKey(0));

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
    expect(find.byKey(ChatListScreen.tileKey(0)), findsOneWidget);
  });

  testWidgets('a tap on another chat while one opens is ignored', (
    tester,
  ) async {
    final read = Completer<ChatDataSource>();
    await pumpList(tester, () => read.future);

    await tester.tap(find.byKey(ChatListScreen.tileKey(0)));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(
      find.byKey(ChatListScreen.tileKey(1), skipOffstage: false),
      warnIfMissed: false,
    );
    await tester.pump(HeldOpenPolicy.timeout);
    await tester.tap(
      find.byKey(ChatListScreen.tileKey(1), skipOffstage: false),
      warnIfMissed: false,
    );

    read.complete(GeneratedChatDataSource(messageCount: 200));
    await settle(tester);
    expect(chat, findsOneWidget);
    expect(
      tester.widget<WidgetChatScreen>(chat).chatId,
      BundledAccount.chats.first.id,
    );
  });
}
