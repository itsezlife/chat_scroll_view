import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'package:chat_outbox/chat_outbox.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/testing.dart' show ManualPlaybackLifecycleSource;
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:mpx_transfer/testing.dart';

import '../support/note_payload_codec.dart';
import '../support/outgoing_messages.dart';
import '../support/sends.dart';

/// The user's pending work and the OS envelope that keeps the app running
/// in the background, over the real transfer engine; and the same work
/// after the process is killed.
///
/// | Pending | Platform start rule | Envelope |
/// | --- | --- | --- |
/// | a text sending (its call out, or held offline) | always (a background task) | held until the server answers |
/// | an edit pending | always | held until the server answers |
/// | a text sending | long uploads only (a foreground service) | none |
/// | nothing | any | none |
///
/// | Killed while | Next start |
/// | --- | --- |
/// | a text's call is out | sent again with the same client message id, stored once |
/// | an edit's call is out | sent again with the same edit id, applied once |
void main() {
  const chat = ChatId('c1');
  const sent = EditTarget.sent(42);
  const before = Note(text: 'before');

  late UploadsHarness harness;
  late FakeTransferEnvelope envelope;
  late _Sends sends;
  late _Edits edits;

  Future<void> open({
    TransferEnvelopeStartRule rule = TransferEnvelopeStartRule.always,
    bool online = true,
  }) async {
    sends = _Sends();
    edits = _Edits();
    envelope = FakeTransferEnvelope(startRule: rule);
    addTearDown(envelope.close);
    harness = await UploadsHarness.open(
      lifecycle: ManualPlaybackLifecycleSource(
        initial: AppLifecycleState.resumed,
      ),
      transports: [FakeUploadTransport()],
      envelope: envelope,
      envelopeConfig: FakeTransferEnvelope.config,
      online: online,
    );
    addTearDown(() => harness.transfers.dispose());
  }

  ({ChatOutbox<Note> outbox, ChatEdits<Note> edits}) over(Transfers transfers) {
    final outbox = ChatOutbox<Note>(
      transfers: OutboxTransfers.of(transfers),
      codec: const NotePayloadCodec(),
      itemOf: sendItemOf,
      idStrategyOf: fakeIdStrategyOf,
      onSent: (_) {},
      rowOf: fakeRowOf,
      clientMessageIds: clientMessageIdsFrom(),
    )..registerSender(sends);
    final pending = outbox.edits<Note>(
      codec: const NotePayloadCodec(),
      fold: (payload, edit) => edit,
      onSettled: (_) {},
    )..registerSender(edits);
    addTearDown(pending.dispose);
    addTearDown(outbox.dispose);
    return (outbox: outbox, edits: pending);
  }

  OutgoingMessage sendText(ChatOutbox<Note> outbox, String text) =>
      outbox.sendText(chat, RichText.plain(text), payload: Note(text: text))!;

  group('the envelope', () {
    test('a text whose call is out holds it until the answer', () async {
      await open();
      sends.hold = true;
      edits.hold = true;
      final (:outbox, edits: _) = over(harness.transfers);
      sendText(outbox, 'hello');
      await pumpEventQueue();
      expect(envelope.isStarted, isTrue);

      sends.answer();
      await pumpEventQueue();
      expect(sends.stored, ['hello']);
      expect(envelope.isStarted, isFalse);
    });

    test('a text held offline holds it', () async {
      await open(online: false);
      sends.reachable = false;
      final (:outbox, edits: _) = over(harness.transfers);
      sendText(outbox, 'hello');
      await pumpEventQueue();
      expect(envelope.isStarted, isTrue);

      sends.reachable = true;
      harness.transfers.connectivityChanged(online: true);
      await pumpEventQueue();
      expect(sends.stored, ['hello']);
      expect(envelope.isStarted, isFalse);
    });

    test('a pending edit holds it until the answer', () async {
      await open();
      sends.hold = true;
      edits.hold = true;
      final (outbox: _, edits: pending) = over(harness.transfers);
      pending.edit(
        chat,
        sent,
        edit: const Note(text: 'after'),
        base: before,
      );
      await pumpEventQueue();
      expect(envelope.isStarted, isTrue);

      edits.answer();
      await pumpEventQueue();
      expect(edits.applied, {'s:42': 'after'});
      expect(envelope.isStarted, isFalse);
    });

    test('where it starts for long uploads only, a text starts none', () async {
      await open(rule: TransferEnvelopeStartRule.long);
      sends.hold = true;
      edits.hold = true;
      final (:outbox, edits: pending) = over(harness.transfers);
      sendText(outbox, 'hello');
      pending.edit(
        chat,
        sent,
        edit: const Note(text: 'after'),
        base: before,
      );
      await pumpEventQueue();
      expect(envelope.starts, isEmpty);
    });
  });

  group('a kill', () {
    test('while a text\'s call is out: sent again at the next start under '
        'the same client message id, stored once', () async {
      await open();
      sends.hold = true;
      edits.hold = true;
      final (:outbox, edits: _) = over(harness.transfers);
      final message = sendText(outbox, 'hello');
      await pumpEventQueue();
      expect(sends.requests, hasLength(1));
      // The server stores it, but the answer never reaches the app.
      sends.storeUnanswered();
      await harness.settle();

      final restarted = await harness.kill();
      sends.hold = false;
      edits.hold = false;
      final again = over(restarted).outbox;
      await again.pendingFor(chat);
      await pumpEventQueue();

      expect(
        {for (final request in sends.requests) request.clientMessageId},
        {message.clientMessageId},
      );
      expect(sends.requests, hasLength(2));
      expect(sends.stored, ['hello']);
      expect(
        again.byClientMessageId(chat, message.clientMessageId)?.status,
        const OutgoingStatus.sent(),
      );
    });

    test('while an edit\'s call is out: sent again at the next start under '
        'the same edit id, applied once', () async {
      await open();
      sends.hold = true;
      edits.hold = true;
      final (outbox: _, edits: pending) = over(harness.transfers);
      pending.edit(
        chat,
        sent,
        edit: const Note(text: 'after'),
        base: before,
      );
      await pumpEventQueue();
      expect(edits.requests, hasLength(1));
      await harness.settle();

      final restarted = await harness.kill();
      sends.hold = false;
      edits.hold = false;
      final again = over(restarted).edits;
      await again.pendingFor(chat);
      await pumpEventQueue();

      expect(edits.requests, hasLength(2));
      expect({for (final request in edits.requests) request.id}, hasLength(1));
      expect(edits.applied, {'s:42': 'after'});
      expect(again.isPending(chat, sent), isFalse);
    });
  });
}

/// A server's sends: each stored once per client message id; [hold]
/// keeps each call waiting for the test.
final class _Sends implements OutgoingMessageSender<Note> {
  bool reachable = true;
  bool hold = false;

  final List<OutgoingSendRequest<Note>> requests = [];
  final List<String> stored = [];
  final Set<ClientMessageId> _stored = {};
  final List<(OutgoingSendRequest<Note>, Completer<OutgoingSendAnswer<Note>>)>
  _held = [];

  /// Stores the oldest held send and answers it.
  void answer() {
    final (request, completer) = _held.removeAt(0);
    completer.complete(_store(request));
  }

  /// Stores the oldest held send; its answer never comes.
  void storeUnanswered() => _store(_held.removeAt(0).$1);

  OutgoingSendAnswer<Note> _store(OutgoingSendRequest<Note> request) {
    if (_stored.add(request.clientMessageId)) stored.add(request.payload.text);
    return OutgoingSendAnswer.sent(serverMessageId: request.proposedId);
  }

  @override
  Future<OutgoingSendAnswer<Note>> send(OutgoingSendRequest<Note> request) {
    requests.add(request);
    if (!reachable) {
      return Future.value(const OutgoingSendAnswer.unreachable());
    }
    if (hold) {
      final completer = Completer<OutgoingSendAnswer<Note>>();
      _held.add((request, completer));
      return completer.future;
    }
    return Future.value(_store(request));
  }
}

/// A server's edits: each applied once per edit id; [hold] keeps each
/// call waiting for the test.
final class _Edits implements OutgoingEditSender<Note> {
  bool hold = false;

  final List<OutgoingEditRequest<Note>> requests = [];
  final Map<String, String> applied = {};
  final Set<EditId> _applied = {};
  final List<(OutgoingEditRequest<Note>, Completer<OutgoingEditAnswer>)> _held =
      [];

  /// Applies the oldest held edit and answers it.
  void answer() {
    final (request, completer) = _held.removeAt(0);
    completer.complete(_apply(request));
  }

  OutgoingEditAnswer _apply(OutgoingEditRequest<Note> request) {
    if (_applied.add(request.id)) {
      applied[request.target.key] = request.edit.text;
    }
    return const OutgoingEditAnswer.applied();
  }

  @override
  Future<OutgoingEditAnswer> send(OutgoingEditRequest<Note> request) {
    requests.add(request);
    if (hold) {
      final completer = Completer<OutgoingEditAnswer>();
      _held.add((request, completer));
      return completer.future;
    }
    return Future.value(_apply(request));
  }
}
