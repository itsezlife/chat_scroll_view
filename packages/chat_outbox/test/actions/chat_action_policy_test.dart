import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_outbox/chat_outbox.dart';
import 'package:content_model/content_model.dart'
    show ChatDeletion, ChatFolder, ChatMute;
import 'package:flutter_test/flutter_test.dart';

/// The action log's one policy, as a table: each kind's rule, and what a
/// new action does beside the newest pending one of its kind and target
/// (`ChatActionPolicy`; ADR 048 amendment "the action log").
void main() {
  const policy = ChatActionPolicy();
  const message = ActionTarget.message(EditTarget.sent(7));
  const chat = ActionTarget.chat();

  ChatAction state(PendingActionKind kind, ActionTarget target, int value) =>
      ChatAction.state(kind, target, Uint8List.fromList([value]));

  group('rules', () {
    // Kind: target, coalescing, delay, waits for its message's send, on a
    // refusal.
    final rules = <PendingActionKind, ChatActionRule>{
      PendingActionKind.edit: const ChatActionRule(
        target: ActionTargetForm.message,
        coalescing: ActionCoalescing.latestWins,
        waitsForSend: true,
        onRejected: ActionRejection.revert,
      ),
      PendingActionKind.delete: const ChatActionRule(
        target: ActionTargetForm.message,
        coalescing: ActionCoalescing.latestWins,
        waitsForSend: true,
        onRejected: ActionRejection.drop,
      ),
      PendingActionKind.reaction: const ChatActionRule(
        target: ActionTargetForm.message,
        coalescing: ActionCoalescing.latestWins,
        waitsForSend: true,
        onRejected: ActionRejection.revert,
      ),
      PendingActionKind.readMark: const ChatActionRule(
        target: ActionTargetForm.chat,
        coalescing: ActionCoalescing.highest,
        delay: Duration(seconds: 3),
        onRejected: ActionRejection.drop,
      ),
      PendingActionKind.clearHistory: const ChatActionRule(
        target: ActionTargetForm.chat,
        coalescing: ActionCoalescing.latestWins,
        onRejected: ActionRejection.drop,
      ),
      PendingActionKind.mute: const ChatActionRule(
        target: ActionTargetForm.chat,
        coalescing: ActionCoalescing.latestWins,
        onRejected: ActionRejection.drop,
      ),
      PendingActionKind.archive: const ChatActionRule(
        target: ActionTargetForm.chat,
        coalescing: ActionCoalescing.latestWins,
        onRejected: ActionRejection.drop,
      ),
      PendingActionKind.pinChat: const ChatActionRule(
        target: ActionTargetForm.chat,
        coalescing: ActionCoalescing.latestWins,
        onRejected: ActionRejection.drop,
      ),
      PendingActionKind.draft: const ChatActionRule(
        target: ActionTargetForm.chat,
        coalescing: ActionCoalescing.latestWins,
        delay: Duration(seconds: 1),
        onRejected: ActionRejection.drop,
      ),
      PendingActionKind.markUnread: const ChatActionRule(
        target: ActionTargetForm.chat,
        coalescing: ActionCoalescing.latestWins,
        onRejected: ActionRejection.drop,
      ),
      PendingActionKind.deleteChat: const ChatActionRule(
        target: ActionTargetForm.chat,
        coalescing: ActionCoalescing.latestWins,
        onRejected: ActionRejection.drop,
      ),
      PendingActionKind.pinnedOrder: const ChatActionRule(
        target: ActionTargetForm.chat,
        coalescing: ActionCoalescing.latestWins,
        onRejected: ActionRejection.drop,
      ),
    };

    test('every kind has its row', () {
      expect(rules.keys, unorderedEquals(PendingActionKind.values));
    });

    for (final MapEntry(key: kind, value: rule) in rules.entries) {
      test('${kind.name}: $rule', () => expect(policy.ruleOf(kind), rule));
    }

    test('the delays are the host\'s to set', () {
      const quick = ChatActionPolicy(
        readMarkDelay: Duration.zero,
        draftDelay: Duration(milliseconds: 5),
      );
      expect(quick.ruleOf(PendingActionKind.readMark).delay, Duration.zero);
      expect(
        quick.ruleOf(PendingActionKind.draft).delay,
        const Duration(milliseconds: 5),
      );
    });
  });

  group('a new action beside the newest pending one', () {
    // Next, newest pending of its kind and target (null: none), whether
    // the newest's server call is out, the effect.
    final rows = <(String, ChatAction, ChatAction?, bool, ActionPut)>[
      (
        'nothing pending',
        const ChatAction.delete(EditTarget.sent(7), forEveryone: true),
        null,
        false,
        ActionPut.queued,
      ),
      (
        'a delete queued: latest wins',
        const ChatAction.delete(EditTarget.sent(7), forEveryone: true),
        const ChatAction.delete(EditTarget.sent(7), forEveryone: false),
        false,
        ActionPut.replaced,
      ),
      (
        'a delete in its call: behind it',
        const ChatAction.delete(EditTarget.sent(7), forEveryone: true),
        const ChatAction.delete(EditTarget.sent(7), forEveryone: false),
        true,
        ActionPut.behind,
      ),
      (
        'a higher read mark over a queued one: replaces it',
        const ChatAction.readMark(9),
        const ChatAction.readMark(5),
        false,
        ActionPut.replaced,
      ),
      (
        'a higher read mark over one in its call: behind it',
        const ChatAction.readMark(9),
        const ChatAction.readMark(5),
        true,
        ActionPut.behind,
      ),
      (
        'a read mark not above the pending one: ignored',
        const ChatAction.readMark(5),
        const ChatAction.readMark(5),
        false,
        ActionPut.ignored,
      ),
      (
        'a lower read mark than one in its call: ignored',
        const ChatAction.readMark(3),
        const ChatAction.readMark(5),
        true,
        ActionPut.ignored,
      ),
      (
        'reactions over queued ones: the whole set, latest wins',
        state(PendingActionKind.reaction, message, 2),
        state(PendingActionKind.reaction, message, 1),
        false,
        ActionPut.replaced,
      ),
      (
        'a mute over one in its call: behind it',
        const ChatAction.mute(ChatMute.off()),
        ChatAction.mute(ChatMute.forever),
        true,
        ActionPut.behind,
      ),
      (
        'a mark unread over a queued one: latest wins',
        const ChatAction.markUnread(unread: false),
        const ChatAction.markUnread(unread: true),
        false,
        ActionPut.replaced,
      ),
      (
        'a draft over a queued one: latest wins',
        state(PendingActionKind.draft, chat, 0),
        state(PendingActionKind.draft, chat, 1),
        false,
        ActionPut.replaced,
      ),
    ];
    for (final (name, next, newest, inCall, effect) in rows) {
      test(name, () {
        expect(policy.put(next, newest: newest, newestInCall: inCall), effect);
      });
    }
  });

  group('actions', () {
    test('a state action names its kind and target', () {
      final action = state(PendingActionKind.clearHistory, chat, 1);
      expect(action.kind, PendingActionKind.clearHistory);
      expect(action.target, chat);
    });

    test('a state action of a kind with a form of its own is refused', () {
      for (final kind in [
        PendingActionKind.edit,
        PendingActionKind.delete,
        PendingActionKind.readMark,
        PendingActionKind.markUnread,
        PendingActionKind.mute,
        PendingActionKind.pinChat,
        PendingActionKind.archive,
        PendingActionKind.deleteChat,
        PendingActionKind.pinnedOrder,
      ]) {
        expect(
          () => state(kind, chat, 1),
          throwsArgumentError,
          reason: kind.name,
        );
      }
    });

    test('a state action on the wrong target form is refused', () {
      expect(
        () => state(PendingActionKind.reaction, chat, 1),
        throwsArgumentError,
      );
      expect(
        () => state(PendingActionKind.draft, message, 1),
        throwsArgumentError,
      );
    });

    test('targets: a message by its edit target key, the chat as "chat"', () {
      for (final target in [
        message,
        const ActionTarget.message(EditTarget.outgoing(ClientMessageId('a'))),
        chat,
      ]) {
        expect(ActionTarget.parse(target.key), target);
      }
      expect(chat.key, 'chat');
      expect(message.key, 's:7');
      expect(() => ActionTarget.parse('x'), throwsFormatException);
    });

    test('the chat list\'s commands: chat target, payload read back', () {
      final at = DateTime.utc(2027, 1, 2, 3, 4, 5);
      final actions = <ChatAction>[
        const ChatAction.markUnread(unread: true),
        const ChatAction.markUnread(unread: false),
        const ChatAction.mute(ChatMute.off()),
        ChatAction.mute(ChatMute.until(at)),
        ChatAction.mute(ChatMute.forever),
        const ChatAction.pinChat(pinned: true),
        const ChatAction.pinChat(pinned: false),
        const ChatAction.archive(archived: true),
        const ChatAction.archive(archived: false),
        for (final how in ChatDeletion.values) ChatAction.deleteChat(how),
        ChatAction.pinnedOrder(ChatFolder.main, const ['3', '1', '2']),
        ChatAction.pinnedOrder(ChatFolder.archive, const []),
      ];
      for (final action in actions) {
        expect(action.target, chat, reason: '$action');
        expect(
          ChatAction.decode(action.kind, action.target.key, action.payload),
          action,
          reason: '$action',
        );
      }
      expect(
        const ChatAction.pinChat(pinned: true),
        isNot(const ChatAction.archive(archived: true)),
      );
    });

    test('a command payload of the wrong shape does not decode', () {
      for (final (kind, bytes) in [
        (PendingActionKind.markUnread, [2]),
        (PendingActionKind.pinChat, <int>[]),
        (PendingActionKind.archive, [0, 1]),
        (PendingActionKind.mute, [0]),
        (PendingActionKind.deleteChat, [9]),
        (PendingActionKind.pinnedOrder, [0]),
        (PendingActionKind.pinnedOrder, utf8.encode('{"folder": 0}')),
        (
          PendingActionKind.pinnedOrder,
          utf8.encode('{"folder":0,"chats":[1]}'),
        ),
      ]) {
        expect(
          () => ChatAction.decode(kind, 'chat', Uint8List.fromList(bytes)),
          throwsFormatException,
          reason: kind.name,
        );
      }
    });

    test('an action never prints a state\'s bytes', () {
      final action = ChatAction.state(
        PendingActionKind.draft,
        chat,
        Uint8List.fromList([104, 105]),
      );
      expect('$action', isNot(contains('104')));
    });
  });
}
