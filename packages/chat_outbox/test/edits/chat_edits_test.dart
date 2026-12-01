import 'dart:async';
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

/// Pending edits over the real transfer engine, one test per row of the
/// state × trigger table (`ChatEdits`' class docs, ADR 048 amendment
/// "pending edits"):
///
/// | The message | Trigger | Effect |
/// | --- | --- | --- |
/// | sent | edit | pending (the clock); the server applies it: `applied` |
/// | sent | edit offline | pending across the outage, sent once online with one key |
/// | sent | edit refused | `rejected`, back to the base |
/// | an edit queued | edit | latest wins (`replaced`), the base kept, only the latest reaches the server |
/// | an edit's call out | edit | queued behind; applied, the later edit's base becomes it |
/// | an edit queued | cancel | `cancelled` at once, back to the base; nothing reaches the server |
/// | an edit's call out | cancel | `pending`; applied → `applied` (too late); refused → `cancelled` |
/// | an edit pending | restart | read back with its base, sent once online |
/// | on its way, no call made | edit | `folded`: the send carries it |
/// | on its way after a call | edit | pending; sent after the send, in order |
/// | on its way | cancelled | `dropped` |
/// | sent | the sender throws online | `rejected` |
void main() {
  const chat = ChatId('c1');
  const sent = EditTarget.sent(42);

  late UploadsHarness harness;
  late _Sends sends;
  late _Edits server;
  late List<EditSettlement<Note>> settled;

  Future<void> open({required bool online}) async {
    sends = _Sends();
    server = _Edits();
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

  ({ChatOutbox<Note> outbox, ChatEdits<Note> edits}) over(
    Transfers transfers, {
    bool registerSend = true,
  }) {
    final outbox = ChatOutbox<Note>(
      transfers: OutboxTransfers.of(transfers),
      codec: const NotePayloadCodec(),
      itemOf: sendItemOf,
      idStrategyOf: fakeIdStrategyOf,
      onSent: (_) {},
      rowOf: fakeRowOf,
      clientMessageIds: clientMessageIdsFrom(),
    );
    if (registerSend) outbox.registerSender(sends);
    final edits = outbox.edits<Note>(
      codec: const NotePayloadCodec(),
      fold: (payload, edit) => edit,
      onSettled: settled.add,
    )..registerSender(server);
    addTearDown(edits.dispose);
    addTearDown(outbox.dispose);
    return (outbox: outbox, edits: edits);
  }

  const before = Note(text: 'before');

  test('sent: an edit is pending until the server applies it', () async {
    await open(online: true);
    server.hold = true;
    final (:outbox, :edits) = over(harness.transfers);

    expect(
      edits.edit(
        chat,
        sent,
        edit: const Note(text: 'after'),
        base: before,
      ),
      PendingEditOutcome.queued,
    );
    expect(edits.isPending(chat, sent), isTrue);
    await pumpEventQueue();
    expect(settled, isEmpty);

    server.answer(const OutgoingEditAnswer.applied());
    await pumpEventQueue();
    expect(edits.isPending(chat, sent), isFalse);
    expect(server.applied, {'s:42': 'after'});
    expect(settled.single, isA<EditSettlement$Applied<Note>>());
    expect(settled.single.pending.edit, const Note(text: 'after'));
    expect(outbox, isNotNull);
  });

  test('sent, offline: the edit stays pending and is sent once online, '
      'with one key', () async {
    await open(online: false);
    server.reachable = false;
    final (outbox: _, :edits) = over(harness.transfers);
    edits.edit(
      chat,
      sent,
      edit: const Note(text: 'after'),
      base: before,
    );
    await pumpEventQueue();
    expect(edits.isPending(chat, sent), isTrue);
    expect(settled, isEmpty);

    server.reachable = true;
    harness.transfers.connectivityChanged(online: true);
    await pumpEventQueue();
    expect(server.applied, {'s:42': 'after'});
    expect({for (final request in server.requests) request.id}, hasLength(1));
    expect(server.requests.length, greaterThan(1));
    expect(settled.single, isA<EditSettlement$Applied<Note>>());
  });

  test('sent, refused: back to the base', () async {
    await open(online: true);
    server.rejectNext = true;
    final (outbox: _, :edits) = over(harness.transfers);
    edits.edit(
      chat,
      sent,
      edit: const Note(text: 'after'),
      base: before,
    );
    await pumpEventQueue();

    expect(edits.isPending(chat, sent), isFalse);
    final settlement = settled.single as EditSettlement$Rejected<Note>;
    expect(settlement.code, 'too_old');
    expect(settlement.pending.base, before);
    expect(harness.transfers.debugSnapshot().publish, isNotNull);
  });

  test('an edit queued, edited again: latest wins, the base kept, only the '
      'latest reaches the server', () async {
    await open(online: false);
    server.reachable = false;
    final (outbox: _, :edits) = over(harness.transfers);
    edits.edit(
      chat,
      sent,
      edit: const Note(text: 'one'),
      base: before,
    );
    await pumpEventQueue();
    expect(
      edits.edit(
        chat,
        sent,
        edit: const Note(text: 'two'),
        base: const Note(text: 'one'),
      ),
      PendingEditOutcome.replaced,
    );
    expect(edits.pendingOf(chat, sent)!.base, before);

    server.reachable = true;
    harness.transfers.connectivityChanged(online: true);
    await pumpEventQueue();
    expect(server.applied, {'s:42': 'two'});
    expect(server.appliedTexts, ['two']);
    expect(settled.single.pending.edit, const Note(text: 'two'));
  });

  test('an edit in its call, edited again: queued behind it, and its base '
      'becomes the first once applied', () async {
    await open(online: true);
    server.hold = true;
    final (outbox: _, :edits) = over(harness.transfers);
    edits.edit(
      chat,
      sent,
      edit: const Note(text: 'one'),
      base: before,
    );
    await pumpEventQueue();
    expect(server.waiting, hasLength(1));
    expect(
      edits.edit(
        chat,
        sent,
        edit: const Note(text: 'two'),
        base: const Note(text: 'one'),
      ),
      PendingEditOutcome.queued,
    );
    await pumpEventQueue();
    expect(server.waiting, hasLength(1), reason: 'the second waits its turn');

    server.answer(const OutgoingEditAnswer.applied());
    await pumpEventQueue();
    expect(settled, isEmpty, reason: 'the second is still pending');
    expect(edits.pendingOf(chat, sent)!.base, const Note(text: 'one'));

    server.answer(const OutgoingEditAnswer.rejected('no'));
    await pumpEventQueue();
    final settlement = settled.single as EditSettlement$Rejected<Note>;
    expect(settlement.pending.base, const Note(text: 'one'));
    expect(server.appliedTexts, ['one']);
  });

  test('an edit queued, cancelled: back to the base at once, and nothing '
      'reaches the server; a repeat finds nothing', () async {
    await open(online: false);
    server.reachable = false;
    final (outbox: _, :edits) = over(harness.transfers);
    edits.edit(
      chat,
      sent,
      edit: const Note(text: 'after'),
      base: before,
    );
    await pumpEventQueue();

    expect(edits.cancel(chat, sent), PendingEditCancelOutcome.cancelled);
    expect(edits.cancel(chat, sent), PendingEditCancelOutcome.none);
    expect(settled.single, isA<EditSettlement$Cancelled<Note>>());
    expect(settled.single.pending.base, before);
    expect(edits.isPending(chat, sent), isFalse);

    server.reachable = true;
    harness.transfers.connectivityChanged(online: true);
    await pumpEventQueue();
    expect(server.applied, isEmpty);
    expect(settled, hasLength(1));
  });

  for (final (answer, name, settlement) in [
    (const OutgoingEditAnswer.applied(), 'an apply', 'applied'),
    (const OutgoingEditAnswer.rejected('no'), 'a refusal', 'cancelled'),
  ]) {
    test('an edit in its call, cancelled: the cancel waits, and '
        '$name settles it $settlement', () async {
      await open(online: true);
      server.hold = true;
      final (outbox: _, :edits) = over(harness.transfers);
      edits.edit(
        chat,
        sent,
        edit: const Note(text: 'after'),
        base: before,
      );
      await pumpEventQueue();

      expect(edits.cancel(chat, sent), PendingEditCancelOutcome.pending);
      expect(edits.isPending(chat, sent), isTrue);
      server.answer(answer);
      await pumpEventQueue();
      expect(edits.isPending(chat, sent), isFalse);
      expect(
        settled.single,
        settlement == 'applied'
            ? isA<EditSettlement$Applied<Note>>()
            : isA<EditSettlement$Cancelled<Note>>(),
      );
      expect(settled.single.pending.base, before);
    });
  }

  test('an edit pending at a restart is read back with its base and sent '
      'once online', () async {
    await open(online: false);
    server.reachable = false;
    final first = over(harness.transfers);
    first.edits.edit(
      chat,
      sent,
      edit: const Note(text: 'after'),
      base: before,
    );
    await pumpEventQueue();
    await first.edits.dispose();
    await first.outbox.dispose();

    final restarted = await harness.restart(online: false);
    final again = over(restarted);
    final pending = await again.edits.pendingFor(chat);
    expect(pending.single.edit, const Note(text: 'after'));
    expect(pending.single.base, before);
    expect(pending.single.target, sent);
    expect(again.edits.isPending(chat, sent), isTrue);

    server.reachable = true;
    restarted.connectivityChanged(online: true);
    await pumpEventQueue();
    expect(server.applied, {'s:42': 'after'});
    expect(settled.single, isA<EditSettlement$Applied<Note>>());
  });

  test('on its way with no call made: the send carries the edit', () async {
    await open(online: true);
    final (:outbox, :edits) = over(harness.transfers, registerSend: false);
    await outbox.pendingFor(chat);
    final message = outbox.sendText(
      chat,
      const RichText.plain('before'),
      payload: before,
    )!;
    await pumpEventQueue();
    final target = EditTarget.outgoing(message.clientMessageId);

    expect(
      edits.edit(
        chat,
        target,
        edit: const Note(text: 'after'),
        base: before,
      ),
      PendingEditOutcome.folded,
    );
    expect(edits.isPending(chat, target), isFalse);
    expect(
      const NotePayloadCodec().decode(
        outbox.byClientMessageId(chat, message.clientMessageId)!.payload,
      ),
      const Note(text: 'after'),
    );

    outbox.registerSender(sends);
    await pumpEventQueue();
    expect(sends.stored, ['after']);
    expect(server.requests, isEmpty);
  });

  test('on its way after a call: the edit is pending and goes after the '
      'send, in order', () async {
    await open(online: false);
    sends.reachable = false;
    final (:outbox, :edits) = over(harness.transfers);
    await outbox.pendingFor(chat);
    final message = outbox.sendText(
      chat,
      const RichText.plain('before'),
      payload: before,
    )!;
    await pumpEventQueue();
    final target = EditTarget.outgoing(message.clientMessageId);

    expect(
      edits.edit(
        chat,
        target,
        edit: const Note(text: 'after'),
        base: before,
      ),
      PendingEditOutcome.queued,
    );
    await pumpEventQueue();
    expect(server.requests, isEmpty, reason: 'it waits for the send');

    sends.reachable = true;
    harness.transfers.connectivityChanged(online: true);
    await pumpEventQueue();
    expect(sends.stored, ['before']);
    expect(server.applied, {'c:${message.clientMessageId}': 'after'});
    expect(settled.single, isA<EditSettlement$Applied<Note>>());
  });

  test('on its way, then cancelled: the edit is dropped', () async {
    await open(online: false);
    sends.reachable = false;
    final (:outbox, :edits) = over(harness.transfers);
    await outbox.pendingFor(chat);
    final message = outbox.sendText(
      chat,
      const RichText.plain('before'),
      payload: before,
    )!;
    await pumpEventQueue();
    final target = EditTarget.outgoing(message.clientMessageId);
    edits.edit(
      chat,
      target,
      edit: const Note(text: 'after'),
      base: before,
    );
    await pumpEventQueue();

    outbox.delete(chat, message.clientMessageId);
    await pumpEventQueue();
    expect(settled.single, isA<EditSettlement$Dropped<Note>>());
    expect(edits.isPending(chat, target), isFalse);
    expect(server.requests, isEmpty);
  });

  test('sent, the sender throws while online: refused', () async {
    await open(online: true);
    server.throwNext = true;
    final (outbox: _, :edits) = over(harness.transfers);
    edits.edit(
      chat,
      sent,
      edit: const Note(text: 'after'),
      base: before,
    );
    await pumpEventQueue();
    expect(settled.single, isA<EditSettlement$Rejected<Note>>());
    expect(edits.isPending(chat, sent), isFalse);
  });

  test('no event carries the edit or its base', () async {
    final recorder = RecordingDiagnostics.install();
    await open(online: false);
    server.reachable = false;
    final (outbox: _, :edits) = over(harness.transfers);
    edits.edit(
      chat,
      sent,
      edit: const Note(text: 'secret-edit'),
      base: const Note(text: 'secret-base'),
    );
    await pumpEventQueue();
    edits.cancel(chat, sent);
    expect(recorder.whereOp(OutboxOp.editQueued), hasLength(1));
    expect(recorder.whereOp(OutboxOp.editUnreachable), isNotEmpty);
    expect(recorder.whereOp(OutboxOp.editCancelled), hasLength(1));
    for (final event in recorder.events) {
      expect('${event.fields}', isNot(contains('secret')));
    }
  });
}

/// A send server that stores each message once per client message id.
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

/// An edit server: applies each edit once per edit id; [hold] keeps each
/// call waiting until [answer].
final class _Edits implements OutgoingEditSender<Note> {
  bool reachable = true;
  bool rejectNext = false;
  bool throwNext = false;
  bool hold = false;

  final List<OutgoingEditRequest<Note>> requests = [];
  final Map<String, String> applied = {};
  final List<String> appliedTexts = [];
  final Set<EditId> _seen = {};
  final List<(OutgoingEditRequest<Note>, Completer<OutgoingEditAnswer>)>
  waiting = [];

  void answer(OutgoingEditAnswer answer) {
    final (request, completer) = waiting.removeAt(0);
    if (answer case OutgoingEditAnswer$Applied()) _apply(request);
    completer.complete(answer);
  }

  void _apply(OutgoingEditRequest<Note> request) {
    if (!_seen.add(request.id)) return;
    applied[request.target.key] = request.edit.text;
    appliedTexts.add(request.edit.text);
  }

  @override
  Future<OutgoingEditAnswer> send(OutgoingEditRequest<Note> request) async {
    requests.add(request);
    if (throwNext) {
      throwNext = false;
      throw StateError('socket closed');
    }
    if (hold) {
      final completer = Completer<OutgoingEditAnswer>();
      waiting.add((request, completer));
      return completer.future;
    }
    if (rejectNext) {
      rejectNext = false;
      return const OutgoingEditAnswer.rejected('too_old');
    }
    if (!reachable) return const OutgoingEditAnswer.unreachable();
    _apply(request);
    return const OutgoingEditAnswer.applied();
  }
}
