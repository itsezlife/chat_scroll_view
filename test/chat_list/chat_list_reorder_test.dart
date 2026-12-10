import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

/// Pinned chats moved by hand (the controller's lift, the commands' order,
/// the local changes' order), the list's back, and a message on its way
/// shown as a chat's top message.
void main() {
  final pinned = [chatId(1), chatId(2), chatId(3)];

  ChatListController selecting() => ChatListController()..hold(chat(1));

  group('lift', () {
    // The controller's table: trigger x state -> lifted, selection.
    test('a pinned chat lifts while selecting', () {
      final controller = selecting();
      final heard = <ChatListReorder?>[];
      controller.addReorderListener(heard.add);
      expect(controller.lift(chatId(2), pinned), isTrue);
      expect(controller.reorder?.chat, chatId(2));
      expect(controller.reorder?.order, pinned);
      expect(heard, hasLength(1));
      expect(controller.selecting, isTrue);
    });

    test('refused: nothing selected, a chat not pinned, one lifted', () {
      final controller = ChatListController();
      expect(controller.lift(chatId(2), pinned), isFalse, reason: 'idle');
      controller.hold(chat(1));
      expect(controller.lift(chatId(9), pinned), isFalse, reason: 'unpinned');
      expect(controller.lift(chatId(2), pinned), isTrue);
      expect(controller.lift(chatId(3), pinned), isFalse, reason: 'burst');
      expect(controller.reorder?.chat, chatId(2));
    });

    test('moves within the pinned chats, clamped; same place is silent', () {
      final controller = selecting()..lift(chatId(1), pinned);
      final heard = <ChatListReorder?>[];
      controller
        ..addReorderListener(heard.add)
        ..moveLifted(2);
      expect(controller.reorder?.order, [chatId(2), chatId(3), chatId(1)]);
      controller.moveLifted(9);
      expect(heard, hasLength(1), reason: 'clamped to where it is');
      controller.moveLifted(-4);
      expect(controller.reorder?.order, pinned);
    });

    test('drop hands a changed order to the host, once', () {
      final orders = <List<CachedChatId>>[];
      final controller = ChatListController(onReorderPinned: orders.add)
        ..hold(chat(1))
        ..lift(chatId(3), pinned)
        ..moveLifted(0);
      expect(controller.drop(), [chatId(3), chatId(1), chatId(2)]);
      expect(orders, [
        [chatId(3), chatId(1), chatId(2)],
      ]);
      expect(controller.reorder, isNull);
      expect(controller.drop(), isNull, reason: 'nothing lifted');
      expect(orders, hasLength(1));
    });

    test('drop without a move tells the host nothing', () {
      final orders = <List<CachedChatId>>[];
      final controller = ChatListController(onReorderPinned: orders.add)
        ..hold(chat(1))
        ..lift(chatId(3), pinned);
      expect(controller.drop(), isNull);
      expect(orders, isEmpty);
    });

    test('the host hears the order before the lift ends', () {
      final events = <String>[];
      late final ChatListController controller;
      controller =
          ChatListController(
              onReorderPinned: (_) => events.add(
                'order, lifted: '
                '${controller.reorder != null}',
              ),
            )
            ..hold(chat(1))
            ..lift(chatId(3), pinned)
            ..moveLifted(0)
            ..addReorderListener((reorder) => events.add('lift $reorder'));
      controller.drop();
      expect(events, ['order, lifted: true', 'lift null']);
    });

    test('cancel puts it back; the host hears nothing', () {
      final orders = <List<CachedChatId>>[];
      final controller = ChatListController(onReorderPinned: orders.add)
        ..hold(chat(1))
        ..lift(chatId(3), pinned)
        ..moveLifted(0)
        ..cancelLift();
      expect(controller.reorder, isNull);
      expect(orders, isEmpty);
    });

    test('ending the selection drops the lifted chat where it is', () {
      final orders = <List<CachedChatId>>[];
      final controller = ChatListController(onReorderPinned: orders.add)
        ..hold(chat(1))
        ..lift(chatId(3), pinned)
        ..moveLifted(1)
        ..clearSelection();
      expect(orders, [
        [chatId(1), chatId(3), chatId(2)],
      ]);
      expect(controller.selecting, isFalse);
    });

    test('silent after dispose', () {
      final controller = selecting()..dispose();
      expect(controller.lift(chatId(1), pinned), isFalse);
    });
  });

  group('back', () {
    // The back policy's table: state -> step.
    final rows = <(String, ChatListController Function(), ChatListBackStep)>[
      ('nothing selected', ChatListController.new, ChatListBackStep.leave),
      ('chats selected', selecting, ChatListBackStep.endSelection),
      (
        'a pinned chat lifted',
        () => selecting()..lift(chatId(1), pinned),
        ChatListBackStep.endSelection,
      ),
    ];
    for (final (name, make, step) in rows) {
      test('$name: ${step.name}', () {
        final controller = make();
        expect(controller.backStep, step);
        expect(controller.back(), step != ChatListBackStep.leave);
        expect(controller.selecting, isFalse);
        expect(controller.reorder, isNull);
      });
    }
  });

  group('reorderPinned (commands)', () {
    List<ChatSummary> chats() => [
      chat(1, pinned: 0),
      chat(2, pinned: 1),
      chat(3, pinned: 3),
      chat(4, pinned: 2, folder: ChatFolder.archive),
      chat(5),
    ];

    List<CachedChatId> pinnedOf(ChatListDataSource data, ChatFolder folder) => [
      for (final summary in data.chatsIn(folder))
        if (summary.pinnedRank != null) summary.chat,
    ];

    test('shown at once, written once; the other folder keeps its rank', () {
      final fake = FakeChatListCommands(chats());
      addTearDown(fake.data.dispose);
      final order = [chatId(3), chatId(1), chatId(2)];
      expect(fake.reorderPinned(order), const ChatListCommandResult.done());
      expect(pinnedOf(fake.data, ChatFolder.main), order);
      expect(fake.data.chatOf(chatId(4))?.pinnedRank, 2);
      expect(fake.orders, hasLength(1));
      expect(fake.orders.single.$1, ChatFolder.main);
      expect(fake.orders.single.$2, order);
    });

    test('the order shown already, or a chat not pinned: nothing', () {
      final fake = FakeChatListCommands(chats());
      addTearDown(fake.data.dispose);
      fake
        ..reorderPinned([chatId(1), chatId(2), chatId(3)])
        ..reorderPinned([chatId(5), chatId(1)]);
      expect(fake.orders, isEmpty);
    });

    test('applied: kept until the server agrees', () {
      final fake = FakeChatListCommands(chats());
      addTearDown(fake.data.dispose);
      final order = [chatId(2), chatId(1), chatId(3)];
      fake
        ..reorderPinned(order)
        ..settleOrder(ChatFolder.main);
      expect(fake.local.pinnedOrderOf(ChatFolder.main), order);
      expect(pinnedOf(fake.data, ChatFolder.main), order);
      fake.serverChats = [
        chat(1, pinned: 1),
        chat(2, pinned: 0),
        chat(3, pinned: 3),
        chat(4, pinned: 2, folder: ChatFolder.archive),
        chat(5),
      ];
      expect(fake.local.pinnedOrderOf(ChatFolder.main), isNull);
      expect(pinnedOf(fake.data, ChatFolder.main), order);
    });

    test('refused: the server order shows again at once', () {
      final fake = FakeChatListCommands(chats());
      addTearDown(fake.data.dispose);
      fake
        ..reorderPinned([chatId(2), chatId(1), chatId(3)])
        ..settleOrder(ChatFolder.main, applied: false);
      expect(pinnedOf(fake.data, ChatFolder.main), [
        chatId(1),
        chatId(2),
        chatId(3),
      ]);
    });

    test('a chat pinned since the order goes above it', () {
      final local = ChatListLocalChanges()
        ..putPinnedOrder(ChatFolder.main, [chatId(2), chatId(1)]);
      final shown = local.apply([
        chat(1, pinned: 1),
        chat(2, pinned: 2),
        chat(3, pinned: 0),
      ])..sort(ChatSummary.compare);
      expect(
        [for (final c in shown) c.chat],
        [chatId(3), chatId(2), chatId(1)],
      );
    });
  });

  group('a message on its way', () {
    ChatTopMessage top(int ago, {bool outgoing = true, int id = 900}) =>
        ChatTopMessage(
          id: id,
          sender: 'Me',
          date: minutesAgo(ago),
          preview: MessagePreview.text('on its way'),
          outgoing: outgoing,
        );

    ChatSummary server({required ChatTopMessage top}) =>
        ChatSummary(chat: chatId(1), title: 'Chat 1', topMessage: top);

    test('shows as the top message, dating the chat', () {
      final local = ChatListLocalChanges()..putOutgoing(chatId(1), top(1));
      final shown = local.apply([server(top: top(30, outgoing: false, id: 5))]);
      expect(shown.single.topMessage, top(1));
      expect(shown.single.order.date, minutesAgo(1));
    });

    test('a message that came after it wins', () {
      final local = ChatListLocalChanges()..putOutgoing(chatId(1), top(5));
      final newer = top(1, outgoing: false, id: 7);
      expect(local.apply([server(top: newer)]).single.topMessage, newer);
    });

    test('sent: kept until the server shows it, then the server copy', () {
      final local = ChatListLocalChanges()..putOutgoing(chatId(1), top(2));
      final old = server(top: top(30, outgoing: false, id: 5));
      local
        ..apply([old])
        ..settleOutgoing(chatId(1));
      // The echo is not in yet: no flicker back to the older message.
      expect(local.apply([old]).single.topMessage, top(2));
      final echo = top(2, id: 6);
      expect(local.apply([server(top: echo)]).single.topMessage, echo);
      expect(local.outgoingOf(chatId(1)), isNull);
    });

    test('sent with the echo in already: gone at once', () {
      final local = ChatListLocalChanges()..putOutgoing(chatId(1), top(2));
      final echo = server(top: top(2, id: 6));
      local
        ..apply([echo])
        ..settleOutgoing(chatId(1));
      expect(local.outgoingOf(chatId(1)), isNull);
    });

    test('cancelled: the server top shows again at once', () {
      final local = ChatListLocalChanges()..putOutgoing(chatId(1), top(2));
      var heard = 0;
      local
        ..addListener(() => heard++)
        ..withdrawOutgoing(chatId(1));
      final old = top(30, outgoing: false, id: 5);
      expect(local.apply([server(top: old)]).single.topMessage, old);
      expect(heard, 1);
    });

    test('the same message again notifies no one', () {
      final local = ChatListLocalChanges()..putOutgoing(chatId(1), top(2));
      var heard = 0;
      local
        ..addListener(() => heard++)
        ..putOutgoing(chatId(1), top(2));
      expect(heard, 0);
    });
  });
}
