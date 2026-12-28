import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show AppLifecycleState;

import 'package:chat_outbox/chat_outbox.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/testing.dart' show ManualPlaybackLifecycleSource;
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:mpx_transfer/testing.dart';

import '../support/note_payload_codec.dart';
import '../support/outgoing_messages.dart';
import '../support/sends.dart';

/// The action log over the real transfer engine, one test per row of the
/// state × trigger table (`ChatActions`' class docs, ADR 048 amendment
/// "the action log"):
///
/// | Kind | Trigger | Effect |
/// | --- | --- | --- |
/// | delete | put online | pending until the server applies it: `applied` |
/// | delete | put offline | pending across the outage, sent once online with one key |
/// | delete | refused | `rejected`, no revert: dropped silently |
/// | reaction | refused | `rejected` with revert, back to the base |
/// | reaction | put over a queued one | latest wins, the base kept, only the latest sent |
/// | delete | put while an edit of its message is in its call | waits behind the edit |
/// | reaction | put while one is in its call | behind it; applied, the later one's base becomes it |
/// | read mark | a burst | held for the delay, one call with the highest |
/// | read mark | not above the pending one | ignored |
/// | read mark | flush | journaled and sent at once |
/// | delete | restart | read back, sent once online with the same key |
/// | read mark | held at dispose | journaled, sent after the restart |
/// | delete of the user's message on its way | its send lands | sent after it |
/// | delete of the user's message on its way | its send cancelled | `dropped`, no call |
/// | reaction queued | a delete of its message | the reaction `dropped` |
/// | reaction on the user's message on its way | its send lands | sent after it |
/// | reactions read, queued | more read | one call with every message |
/// | reactions read, in their call | more read | a second call with the rest |
/// | reactions read, queued | every reaction read | those `dropped`, one call for all |
/// | every reaction read, queued | more read | both go, in that order |
/// | delete | the sender throws online | `rejected` |
void main() {
  const chat = ChatId('c1');
  const sent = EditTarget.sent(42);
  const onSent = ActionTarget.message(sent);

  late UploadsHarness harness;
  late _Server server;
  late _Edits editServer;
  late List<ActionSettlement> settled;

  Future<void> open({required bool online}) async {
    server = _Server();
    editServer = _Edits();
    settled = [];
    harness = await UploadsHarness.open(
      lifecycle: ManualPlaybackLifecycleSource(
        initial: AppLifecycleState.resumed,
      ),
      transports: [FakeUploadTransport()],
      online: online,
    );
    addTearDown(() => harness.transfers.dispose());
  }

  ({ChatOutbox<Note> outbox, ChatActions actions, ChatEdits<Note> edits}) over(
    Transfers transfers, {
    _Sends? sends,
    ChatActionPolicy policy = const ChatActionPolicy(
      readMarkDelay: Duration(milliseconds: 30),
    ),
  }) {
    final outbox = ChatOutbox<Note>(
      transfers: OutboxTransfers.of(transfers),
      codec: const NotePayloadCodec(),
      itemOf: sendItemOf,
      idStrategyOf: fakeIdStrategyOf,
      onSent: (_) {},
      rowOf: fakeRowOf,
      clientMessageIds: clientMessageIdsFrom(),
    )..registerSender(sends ?? _Sends());
    final actions = outbox.actions(onSettled: settled.add, policy: policy)
      ..registerSender(server);
    final edits = outbox.edits<Note>(
      codec: const NotePayloadCodec(),
      fold: (payload, edit) => edit,
      onSettled: (_) {},
    )..registerSender(editServer);
    addTearDown(edits.dispose);
    addTearDown(actions.dispose);
    addTearDown(outbox.dispose);
    return (outbox: outbox, actions: actions, edits: edits);
  }

  const delete = ChatAction.delete(sent, forEveryone: true);
  // The user's set of one of three reactions.
  ChatAction reaction(int which) => ChatAction.reactions(sent, [
    Reaction.emoji(const {1: '👍', 2: '❤', 3: '🔥'}[which]!),
  ]);

  test('delete online: pending until the server applies it', () async {
    await open(online: true);
    server.hold = true;
    final (:actions, outbox: _, edits: _) = over(harness.transfers);

    expect(actions.put(chat, delete), ActionPut.queued);
    expect(actions.isPending(chat, PendingActionKind.delete, onSent), isTrue);
    await pumpEventQueue();
    expect(settled, isEmpty);

    server.answer(const ChatActionAnswer.applied());
    await pumpEventQueue();
    expect(actions.isPending(chat, PendingActionKind.delete, onSent), isFalse);
    expect(server.applied, [delete]);
    expect(settled.single, isA<ActionSettlement$Applied>());
  });

  test('delete offline: pending across the outage, sent once online with '
      'one key', () async {
    await open(online: false);
    server.reachable = false;
    final (:actions, outbox: _, edits: _) = over(harness.transfers);
    actions.put(chat, delete);
    await pumpEventQueue();
    expect(actions.pendingIn(chat).single.action, delete);
    expect(settled, isEmpty);

    server.reachable = true;
    harness.transfers.connectivityChanged(online: true);
    await pumpEventQueue();
    expect(server.applied, [delete]);
    expect({for (final request in server.requests) request.id}, hasLength(1));
    expect(settled.single, isA<ActionSettlement$Applied>());
  });

  test('delete refused: dropped silently, no revert', () async {
    await open(online: true);
    server.rejectNext = true;
    final (:actions, outbox: _, edits: _) = over(harness.transfers);
    actions.put(chat, delete);
    await pumpEventQueue();
    final settlement = settled.single as ActionSettlement$Rejected;
    expect(settlement.revert, isFalse);
    expect(settlement.code, 'no');
    expect(actions.pendingIn(chat), isEmpty);
  });

  test('reaction refused: reverts to its base', () async {
    await open(online: true);
    server.rejectNext = true;
    final (:actions, outbox: _, edits: _) = over(harness.transfers);
    actions.put(chat, reaction(2), base: reaction(1));
    await pumpEventQueue();
    final settlement = settled.single as ActionSettlement$Rejected;
    expect(settlement.revert, isTrue);
    expect(settlement.pending.base, reaction(1));
  });

  test('reactions put over a queued one: latest wins, the base kept, only '
      'the latest sent', () async {
    await open(online: false);
    server.reachable = false;
    final (:actions, outbox: _, edits: _) = over(harness.transfers);
    actions.put(chat, reaction(2), base: reaction(1));
    await pumpEventQueue();
    expect(
      actions.put(chat, reaction(3), base: reaction(2)),
      ActionPut.replaced,
    );
    expect(
      actions.pendingOf(chat, PendingActionKind.reaction, onSent)!.base,
      reaction(1),
    );

    server.reachable = true;
    harness.transfers.connectivityChanged(online: true);
    await pumpEventQueue();
    expect(server.applied, [reaction(3)]);
    expect(settled.single, isA<ActionSettlement$Applied>());
  });

  test('a reaction in its call, another put: behind it; once the first is '
      'applied it is the second\'s base', () async {
    await open(online: true);
    server.hold = true;
    final (:actions, outbox: _, edits: _) = over(harness.transfers);
    actions.put(chat, reaction(2), base: reaction(1));
    await pumpEventQueue();
    expect(server.waiting, hasLength(1));
    expect(actions.put(chat, reaction(3), base: reaction(2)), ActionPut.behind);
    await pumpEventQueue();
    expect(server.waiting, hasLength(1), reason: 'the second waits its turn');

    server.answer(const ChatActionAnswer.applied());
    await pumpEventQueue();
    expect(settled, isEmpty);
    expect(
      actions.pendingOf(chat, PendingActionKind.reaction, onSent)!.base,
      reaction(2),
    );
    server.answer(const ChatActionAnswer.rejected('no'));
    await pumpEventQueue();
    expect(settled.single.pending.base, reaction(2));
  });

  test('a delete put while an edit of its message is in its call waits '
      'behind the edit', () async {
    await open(online: true);
    editServer.hold = true;
    final (:actions, :edits, outbox: _) = over(harness.transfers);
    edits.edit(
      chat,
      sent,
      edit: const Note(text: 'b'),
      base: const Note(text: 'a'),
    );
    await pumpEventQueue();
    actions.put(chat, delete);
    await pumpEventQueue();
    expect(server.requests, isEmpty, reason: 'behind the edit');

    editServer.release();
    await pumpEventQueue();
    expect(server.applied, [delete]);
  });

  test('read marks: a burst is held, then one call with the highest; a '
      'lower one is ignored', () async {
    await open(online: true);
    final (:actions, outbox: _, edits: _) = over(harness.transfers);
    expect(actions.put(chat, const ChatAction.readMark(5)), ActionPut.queued);
    expect(actions.put(chat, const ChatAction.readMark(9)), ActionPut.replaced);
    expect(actions.put(chat, const ChatAction.readMark(7)), ActionPut.ignored);
    await pumpEventQueue();
    expect(server.requests, isEmpty, reason: 'held for the delay');
    expect(actions.readMarkOf(chat), 9);

    await Future<void>.delayed(const Duration(milliseconds: 60));
    await pumpEventQueue();
    expect(server.applied, [const ChatAction.readMark(9)]);
    expect(actions.readMarkOf(chat), isNull);
  });

  test('a read mark flushed goes at once', () async {
    await open(online: true);
    final (:actions, outbox: _, edits: _) = over(
      harness.transfers,
      policy: const ChatActionPolicy(readMarkDelay: Duration(hours: 1)),
    );
    actions
      ..put(chat, const ChatAction.readMark(5))
      ..flush(chat);
    await pumpEventQueue();
    expect(server.applied, [const ChatAction.readMark(5)]);
  });

  test('delete pending at a restart: read back, sent once online with the '
      'same key', () async {
    await open(online: false);
    server.reachable = false;
    final first = over(harness.transfers);
    first.actions.put(chat, delete);
    await pumpEventQueue();
    final key = first.actions.pendingIn(chat).single.id;
    await first.actions.dispose();
    await first.edits.dispose();
    await first.outbox.dispose();

    final restarted = await harness.restart(online: false);
    final again = over(restarted);
    final pending = await again.actions.pendingFor(chat);
    expect(pending.single.action, delete);
    expect(pending.single.id, key);

    server.reachable = true;
    restarted.connectivityChanged(online: true);
    await pumpEventQueue();
    expect(server.applied, [delete]);
    expect(server.requests.last.id, key);
  });

  test('a read mark held at dispose is journaled and sent after the '
      'restart', () async {
    await open(online: false);
    server.reachable = false;
    final first = over(
      harness.transfers,
      policy: const ChatActionPolicy(readMarkDelay: Duration(hours: 1)),
    );
    first.actions.put(chat, const ChatAction.readMark(5));
    await first.actions.dispose();
    await first.edits.dispose();
    await first.outbox.dispose();

    final restarted = await harness.restart(online: true);
    final again = over(restarted);
    final pending = await again.actions.pendingFor(chat);
    expect(pending.single.action, const ChatAction.readMark(5));
    server.reachable = true;
    restarted.connectivityChanged(online: true);
    await pumpEventQueue();
    expect(server.applied, [const ChatAction.readMark(5)]);
  });

  test(
    'delete of the user\'s message on its way: sent after its send',
    () async {
      await open(online: false);
      final sends = _Sends()..reachable = false;
      final (:outbox, :actions, edits: _) = over(
        harness.transfers,
        sends: sends,
      );
      await outbox.pendingFor(chat);
      final message = outbox.sendText(
        chat,
        const RichText.plain('hi'),
        payload: const Note(text: 'hi'),
      )!;
      await pumpEventQueue();
      final own = ChatAction.delete(
        EditTarget.outgoing(message.clientMessageId),
        forEveryone: true,
      );
      actions.put(chat, own);
      await pumpEventQueue();
      expect(server.requests, isEmpty, reason: 'it waits for the send');

      sends.reachable = true;
      harness.transfers.connectivityChanged(online: true);
      await pumpEventQueue();
      expect(sends.stored, ['hi']);
      expect(server.applied, [own]);
    },
  );

  test('delete of the user\'s message on its way, its send cancelled: '
      'dropped, no call', () async {
    await open(online: false);
    final sends = _Sends()..reachable = false;
    final (:outbox, :actions, edits: _) = over(harness.transfers, sends: sends);
    await outbox.pendingFor(chat);
    final message = outbox.sendText(
      chat,
      const RichText.plain('hi'),
      payload: const Note(text: 'hi'),
    )!;
    await pumpEventQueue();
    actions.put(
      chat,
      ChatAction.delete(
        EditTarget.outgoing(message.clientMessageId),
        forEveryone: true,
      ),
    );
    await pumpEventQueue();

    outbox.delete(chat, message.clientMessageId);
    await pumpEventQueue();
    expect(settled.single, isA<ActionSettlement$Dropped>());
    expect(server.requests, isEmpty);
    expect(actions.pendingIn(chat), isEmpty);
  });

  test('a reaction queued, then a delete of its message: the reaction is '
      'dropped', () async {
    await open(online: false);
    server.reachable = false;
    final (:actions, outbox: _, edits: _) = over(harness.transfers);
    actions.put(chat, reaction(2), base: reaction(1));
    await pumpEventQueue();
    actions.put(chat, delete);
    expect(settled.single, isA<ActionSettlement$Dropped>());
    expect(settled.single.pending.action, reaction(2));

    server.reachable = true;
    harness.transfers.connectivityChanged(online: true);
    await pumpEventQueue();
    expect(server.applied, [delete]);
  });

  test('a reaction on a message on its way: sent after its send', () async {
    await open(online: false);
    final sends = _Sends()..reachable = false;
    final (:outbox, :actions, edits: _) = over(harness.transfers, sends: sends);
    await outbox.pendingFor(chat);
    final message = outbox.sendText(
      chat,
      const RichText.plain('hi'),
      payload: const Note(text: 'hi'),
    )!;
    await pumpEventQueue();
    final action = ChatAction.reactions(
      EditTarget.outgoing(message.clientMessageId),
      const [Reaction.emoji('👍')],
    );
    actions.put(chat, action);
    await pumpEventQueue();
    expect(server.requests, isEmpty);

    sends.reachable = true;
    harness.transfers.connectivityChanged(online: true);
    await pumpEventQueue();
    expect(server.applied, [action]);
  });

  test('reactions read in a burst: one call with every message', () async {
    await open(online: false);
    server.reachable = false;
    final (:actions, outbox: _, edits: _) = over(harness.transfers);
    actions.put(chat, ChatAction.readReactions(const {5}));
    await pumpEventQueue();
    expect(
      actions.put(chat, ChatAction.readReactions(const {3, 9})),
      ActionPut.replaced,
    );
    expect(
      actions.put(chat, ChatAction.readReactions(const {5, 9})),
      ActionPut.ignored,
    );
    expect(
      actions.pendingIn(chat).single.action,
      ChatAction.readReactions(const {3, 5, 9}),
    );

    server.reachable = true;
    harness.transfers.connectivityChanged(online: true);
    await pumpEventQueue();
    expect(server.applied, [
      ChatAction.readReactions(const {3, 5, 9}),
    ]);
  });

  test('reactions read while a call is out: a second call with the '
      'rest', () async {
    await open(online: true);
    server.hold = true;
    final (:actions, outbox: _, edits: _) = over(harness.transfers);
    actions.put(chat, ChatAction.readReactions(const {5}));
    await pumpEventQueue();
    expect(
      actions.put(chat, ChatAction.readReactions(const {6})),
      ActionPut.behind,
    );
    actions.put(chat, ChatAction.readReactions(const {7}));

    server.answer(const ChatActionAnswer.applied());
    await pumpEventQueue();
    server.answer(const ChatActionAnswer.applied());
    await pumpEventQueue();
    expect(server.applied, [
      ChatAction.readReactions(const {5}),
      ChatAction.readReactions(const {6, 7}),
    ]);
    expect(actions.pendingIn(chat), isEmpty);
  });

  test('a message read again while its read is out: a new reaction may have '
      'come after it, so it goes again', () async {
    await open(online: true);
    server.hold = true;
    final (:actions, outbox: _, edits: _) = over(harness.transfers);
    final read = ChatAction.readReactions(const {5});
    actions.put(chat, read);
    await pumpEventQueue();
    expect(actions.put(chat, read), ActionPut.behind);
    expect(actions.put(chat, read), ActionPut.ignored);

    server.answer(const ChatActionAnswer.applied());
    await pumpEventQueue();
    server.answer(const ChatActionAnswer.applied());
    await pumpEventQueue();
    expect(server.applied, [read, read]);
  });

  test('the reactions read on the way: every message, of the call that is '
      'out too', () async {
    await open(online: true);
    server.hold = true;
    final (:actions, outbox: _, edits: _) = over(harness.transfers);
    expect(actions.reactionReadsOf(chat), PendingReactionReads.none);
    actions.put(chat, ChatAction.readReactions(const {5}));
    await pumpEventQueue();
    actions
      ..put(chat, ChatAction.readReactions(const {6}))
      ..put(const ChatId('c2'), ChatAction.readReactions(const {9}));
    expect(
      actions.reactionReadsOf(chat),
      const PendingReactionReads(messages: {5, 6}),
    );

    server.answer(const ChatActionAnswer.applied());
    await pumpEventQueue();
    expect(
      actions.reactionReadsOf(chat),
      const PendingReactionReads(messages: {6}),
    );
    actions.put(chat, const ChatAction.readAllReactions());
    expect(actions.reactionReadsOf(chat).all, isTrue);
  });

  test('every reaction read: the queued ones of its chat are dropped, what '
      'is read later still goes', () async {
    await open(online: false);
    server.reachable = false;
    const other = ChatId('c2');
    const all = ChatAction.readAllReactions();
    final read = ChatAction.readReactions(const {5});
    final later = ChatAction.readReactions(const {8});
    final (:actions, outbox: _, edits: _) = over(harness.transfers);
    actions
      ..put(chat, const ChatAction.markUnread(unread: true))
      ..put(other, read)
      ..put(chat, read);
    await pumpEventQueue();
    actions.put(chat, all);
    expect(settled.single, isA<ActionSettlement$Dropped>());
    expect(settled.single.pending.action, read);
    expect(settled.single.pending.chatId, chat);
    actions.put(chat, later);

    server.reachable = true;
    harness.transfers.connectivityChanged(online: true);
    await pumpEventQueue();
    expect(server.applied, hasLength(4));
    expect(server.applied.where((action) => action == all || action == later), [
      all,
      later,
    ]);
    expect(server.applied, contains(read));
  });

  test('reactions pending at a restart: read back typed', () async {
    await open(online: false);
    server.reachable = false;
    final actions = over(harness.transfers).actions;
    final read = ChatAction.readReactions(const {5});
    actions
      ..put(chat, reaction(2), base: reaction(1))
      ..put(chat, read);
    await pumpEventQueue();

    final restored = await over(harness.transfers).actions.pendingFor(chat);
    expect(
      {for (final pending in restored) pending.action},
      {reaction(2), read},
    );
    expect({for (final pending in restored) pending.base}, {reaction(1), null});
  });

  test('chat commands queued, then the chat deleted: the commands are '
      'dropped, the message actions stay, the delete goes', () async {
    await open(online: false);
    server.reachable = false;
    final (:actions, outbox: _, edits: _) = over(harness.transfers);
    actions
      ..put(chat, const ChatAction.pinChat(pinned: true))
      ..put(chat, const ChatAction.markUnread(unread: true))
      ..put(chat, delete);
    await pumpEventQueue();
    actions.put(chat, const ChatAction.deleteChat(ChatDeletion.forMe));
    expect(settled, hasLength(2));
    expect(settled, everyElement(isA<ActionSettlement$Dropped>()));
    expect(
      [for (final settlement in settled) settlement.pending.action],
      unorderedEquals([
        const ChatAction.pinChat(pinned: true),
        const ChatAction.markUnread(unread: true),
      ]),
    );

    server.reachable = true;
    harness.transfers.connectivityChanged(online: true);
    await pumpEventQueue();
    expect(
      server.applied,
      unorderedEquals([
        delete,
        const ChatAction.deleteChat(ChatDeletion.forMe),
      ]),
    );
  });

  test('a chat command pending at a restart: read back typed', () async {
    await open(online: false);
    server.reachable = false;
    final first = over(harness.transfers);
    first.actions.put(chat, ChatAction.mute(ChatMute.forever));
    await pumpEventQueue();
    final restored = await over(harness.transfers).actions.pendingFor(chat);
    expect(
      [for (final pending in restored) pending.action],
      [ChatAction.mute(ChatMute.forever)],
    );
  });

  test('delete, the sender throws while online: refused', () async {
    await open(online: true);
    server.throwNext = true;
    final (:actions, outbox: _, edits: _) = over(harness.transfers);
    actions.put(chat, delete);
    await pumpEventQueue();
    expect(settled.single, isA<ActionSettlement$Rejected>());
    expect(actions.pendingIn(chat), isEmpty);
  });

  test('no event carries a state\'s bytes', () async {
    await open(online: true);
    final recorder = RecordingDiagnostics.install();
    final (:actions, outbox: _, edits: _) = over(harness.transfers);
    actions.put(
      chat,
      ChatAction.state(
        PendingActionKind.draft,
        const ActionTarget.chat(),
        Uint8List.fromList([0x5a, 0x5a, 0x5a]),
      ),
    );
    actions.flush();
    await pumpEventQueue();
    expect(recorder.whereOp(OutboxOp.actionQueued), hasLength(1));
    expect(recorder.whereOp(OutboxOp.actionApplied), hasLength(1));
    for (final event in recorder.events) {
      expect('${event.fields}', isNot(contains('90, 90')));
    }
  });
}

/// The server's side of the actions: applies each key once.
final class _Server implements ChatActionSender {
  bool reachable = true;
  bool rejectNext = false;
  bool throwNext = false;
  bool hold = false;

  final List<ChatActionRequest> requests = [];
  final List<ChatAction> applied = [];
  final Set<ActionId> _seen = {};
  final List<(ChatActionRequest, Completer<ChatActionAnswer>)> waiting = [];

  void answer(ChatActionAnswer answer) {
    final (request, completer) = waiting.removeAt(0);
    if (answer case ChatActionAnswer$Applied()) _apply(request);
    completer.complete(answer);
  }

  void _apply(ChatActionRequest request) {
    if (_seen.add(request.id)) applied.add(request.action);
  }

  @override
  Future<ChatActionAnswer> send(ChatActionRequest request) async {
    requests.add(request);
    if (throwNext) {
      throwNext = false;
      throw StateError('socket closed');
    }
    if (hold) {
      final completer = Completer<ChatActionAnswer>();
      waiting.add((request, completer));
      return completer.future;
    }
    if (rejectNext) {
      rejectNext = false;
      return const ChatActionAnswer.rejected('no');
    }
    if (!reachable) return const ChatActionAnswer.unreachable();
    _apply(request);
    return const ChatActionAnswer.applied();
  }
}

/// An edit server that holds every call until [release].
final class _Edits implements OutgoingEditSender<Note> {
  bool hold = false;
  final List<Completer<OutgoingEditAnswer>> _waiting = [];

  void release() {
    for (final completer in _waiting) {
      completer.complete(const OutgoingEditAnswer.applied());
    }
    _waiting.clear();
  }

  @override
  Future<OutgoingEditAnswer> send(OutgoingEditRequest<Note> request) {
    if (!hold) return Future.value(const OutgoingEditAnswer.applied());
    final completer = Completer<OutgoingEditAnswer>();
    _waiting.add(completer);
    return completer.future;
  }
}

/// The chat's sends: each stored once, or unreachable.
final class _Sends implements OutgoingMessageSender<Note> {
  bool reachable = true;
  final List<String> stored = [];
  final Set<ClientMessageId> _seen = {};

  @override
  Future<OutgoingSendAnswer<Note>> send(
    OutgoingSendRequest<Note> request,
  ) async {
    if (!reachable) return const OutgoingSendAnswer.unreachable();
    if (_seen.add(request.clientMessageId)) stored.add(request.payload.text);
    return OutgoingSendAnswer.sent(serverMessageId: request.proposedId);
  }
}
