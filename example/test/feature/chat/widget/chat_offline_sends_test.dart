/// Messages sent with no network, seen from outside the chat: the chat list
/// shows the last of them as the chat's preview, the chat opens again where
/// it was left, below all of them, and the next run knows them and sends
/// them with no chat opened.
///
/// **Seam:** the whole app ([App]) with account sync over a device whose
/// network is off, a fake transfer engine as the journal both runs share.
library;

import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatDeliveryMark, ChatListRow;
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_ui/chat_ui.dart' show ChatListRowCell;
import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart' show NetworkClass;
import 'package:mpx/testing.dart' show FakeDeviceSignals;
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/synced_chat_list.dart';
import '../../../support/test_dependencies.dart';

void main() {
  const ada = CachedChatId('ada');

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<Dependencies> pumpApp(
    WidgetTester tester, {
    required FakeOutboxTransfers transfers,
    required FakeDeviceSignals signals,
  }) async {
    rootBundle.clear();
    tester.view
      ..physicalSize = const Size(400, 860)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(
        accountSync: true,
        outboxTransfers: transfers,
        deviceSignals: signals,
      ),
    ))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        App(
          key: UniqueKey(),
          start: StartDestination.chatList,
          softKeyboard: keyboard,
        ),
      ),
    );
    await SyncedChatList.load(tester);
    return dependencies;
  }

  ChatListRow rowOf(WidgetTester tester) => tester
      .widget<ChatListRowCell>(
        find.descendant(
          of: SyncedChatList.row(ada),
          matching: find.byType(ChatListRowCell, skipOffstage: false),
          matchRoot: true,
          skipOffstage: false,
        ),
      )
      .row;

  Finder bubbleOf(String text) => find.byWidgetPredicate(
    (widget) => switch (widget) {
      MessageBubble(message: ChatMessage$User(:final content)) =>
        content == text,
      _ => false,
    },
  );

  Future<void> openAda(WidgetTester tester) async {
    await tester.tap(SyncedChatList.row(ada));
    await SyncedChatList.until(
      tester,
      'the messages of the chat',
      () => tester.any(find.byType(MessageBubble)),
    );
    await settle(tester);
  }

  Future<void> send(WidgetTester tester, String text) async {
    await tester.tap(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'ComposerField',
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    tester.testTextInput.enterText(text);
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey<String>(ChatComposerActions.primary)),
    );
    await settle(tester);
  }

  // The one message's job, among those of other actions.
  PublishJobSnapshot jobIn(FakeOutboxTransfers transfers) => transfers.jobs
      .singleWhere((job) => job.tag?.startsWith('chat:ada:') ?? false);

  Future<void> leave(WidgetTester tester) async {
    for (var i = 0; i < 4 && tester.any(find.byType(ChatScreen)); i++) {
      await tester.binding.handlePopRoute();
      await settle(tester);
    }
    expect(find.byType(ChatScreen), findsNothing);
  }

  testWidgets('sent offline: the list previews the last one with the clock, '
      'the chat opens again below them all, and a cancel of them brings the '
      "server's message back", (tester) async {
    final transfers = FakeOutboxTransfers();
    final signals = FakeDeviceSignals();
    final dependencies = await pumpApp(
      tester,
      transfers: transfers,
      signals: signals,
    );
    final before = rowOf(tester).preview;
    await openAda(tester);
    signals.network.value = NetworkClass.none;
    await tester.pump();
    for (var i = 1; i <= 20; i++) {
      await send(tester, 'offline $i');
    }
    expect(bubbleOf('offline 20'), findsOneWidget);
    await leave(tester);

    expect(rowOf(tester).preview.text.plain, 'offline 20');
    expect(rowOf(tester).delivery, ChatDeliveryMark.sending);

    await openAda(tester);
    expect(bubbleOf('offline 20').hitTestable(), findsOneWidget);
    await leave(tester);

    final outbox = dependencies.account.outbox;
    for (final message in await outbox.outbox.pendingFor(
      outbox.unsent.sendingChats.single,
    )) {
      outbox.outbox.cancel(message.chatId, message.clientMessageId);
    }
    await settle(tester);
    expect(rowOf(tester).preview, before);
    expect(rowOf(tester).delivery, isNot(ChatDeliveryMark.sending));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the next run previews what the last one left unsent, and sends '
      'it with no chat opened', (tester) async {
    final transfers = FakeOutboxTransfers();
    final signals = FakeDeviceSignals();
    final first = await pumpApp(tester, transfers: transfers, signals: signals);
    await openAda(tester);
    signals.network.value = NetworkClass.none;
    await tester.pump();
    await send(tester, 'left behind');
    await tester.pumpWidget(const SizedBox());
    first.dispose();
    await tester.pump();
    expect(jobIn(transfers).state, isNot(isA<PublishJobState$Completed>()));

    // The engine takes its journaled jobs up again as it starts.
    transfers.setState(
      jobIn(transfers).id,
      const PublishJobState.awaitingPublisher(),
    );
    await pumpApp(tester, transfers: transfers, signals: FakeDeviceSignals());
    await SyncedChatList.until(
      tester,
      'the message, sent',
      () => jobIn(transfers).state is PublishJobState$Completed,
    );
    await settle(tester);
    expect(find.byType(ChatScreen), findsNothing);
    expect(rowOf(tester).preview.text.plain, 'left behind');
    await tester.pumpWidget(const SizedBox());
  });
}
