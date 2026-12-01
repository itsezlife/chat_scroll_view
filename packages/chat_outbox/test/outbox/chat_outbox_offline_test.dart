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

/// Sending while the network is out, over the real transfer engine: a send
/// the server cannot hear keeps sending (the clock), survives a restart,
/// and reaches the server once, in the order the user sent, when the
/// network is back. Only the server's refusal fails it.
///
/// | Sender's answer | Offline | Online |
/// | --- | --- | --- |
/// | `unreachable` | `publishing` (clock), sent again once online | `publishing` (clock), sent again after the backoff |
/// | a throw | `publishing` (clock), as unreachable | `failed(unknown)` |
/// | `rejected` | `failed(rejected)` | the same |
void main() {
  const chat = ChatId('c1');

  late UploadsHarness harness;
  late _Server server;
  final statuses = <ClientMessageId, List<OutgoingStatus>>{};

  ChatOutbox<Note> outboxOver(Transfers transfers) {
    final outbox = ChatOutbox<Note>(
      transfers: OutboxTransfers.of(transfers),
      codec: const NotePayloadCodec(),
      itemOf: sendItemOf,
      idStrategyOf: fakeIdStrategyOf,
      onSent: (_) {},
      rowOf: fakeRowOf,
      clientMessageIds: clientMessageIdsFrom(),
      onStatusChanged: (message) =>
          (statuses[message.clientMessageId] ??= []).add(message.status),
    )..registerSender(server);
    addTearDown(outbox.dispose);
    return outbox;
  }

  Future<void> open({
    required bool online,
    TransientBackoff backoff = TransientBackoff.standard,
  }) async {
    statuses.clear();
    server = _Server();
    harness = await UploadsHarness.open(
      lifecycle: ManualPlaybackLifecycleSource(
        initial: AppLifecycleState.resumed,
      ),
      transports: [FakeUploadTransport()],
      online: online,
      backoff: backoff,
    );
    addTearDown(() => harness.transfers.dispose());
  }

  OutgoingMessage sendText(ChatOutbox<Note> outbox, String text) =>
      outbox.sendText(chat, RichText.plain(text), payload: Note(text: text))!;

  OutgoingStatus statusOf(ChatOutbox<Note> outbox, ClientMessageId id) =>
      outbox.byClientMessageId(chat, id)!.status;

  final table =
      <
        ({
          String answer,
          bool online,
          void Function(_Server server) script,
          OutgoingStatus status,
        })
      >[
        for (final online in [false, true]) ...[
          (
            answer: 'unreachable',
            online: online,
            script: (s) => s.reachable = false,
            status: const OutgoingStatus.publishing(),
          ),
          (
            answer: 'rejected',
            online: online,
            script: (s) => s.rejectNext = true,
            status: const OutgoingStatus.failed(
              OutgoingFailure.rejected('spam'),
            ),
          ),
        ],
        (
          answer: 'a throw',
          online: false,
          script: (s) => s.throwNext = true,
          status: const OutgoingStatus.publishing(),
        ),
        (
          answer: 'a throw',
          online: true,
          script: (s) => s.throwNext = true,
          status: const OutgoingStatus.failed(OutgoingFailure.unknown()),
        ),
      ];

  for (final row in table) {
    test('${row.answer} while ${row.online ? 'online' : 'offline'} reads '
        '${row.status}', () async {
      await open(online: row.online);
      final outbox = outboxOver(harness.transfers);
      row.script(server);

      final message = sendText(outbox, 'hi');
      await pumpEventQueue();

      expect(statusOf(outbox, message.clientMessageId), row.status);
      expect(
        DeliveryMark.of(
          statusOf(outbox, message.clientMessageId),
          chat: DeliveryChat.peer,
          isRead: false,
        ),
        row.status is OutgoingStatus$Failed
            ? DeliveryMark.failed
            : DeliveryMark.clock,
      );
    });
  }

  test('three texts sent offline keep the clock, never fail, and reach the '
      'server 1, 2, 3, once each, when the network is back', () async {
    await open(online: false);
    final outbox = outboxOver(harness.transfers);
    server.reachable = false;

    final sent = [
      for (final text in ['one', 'two', 'three']) sendText(outbox, text),
    ];
    await pumpEventQueue();
    for (final message in sent) {
      expect(
        statusOf(outbox, message.clientMessageId),
        isNot(isA<OutgoingStatus$Failed>()),
      );
      expect(
        DeliveryMark.of(
          statusOf(outbox, message.clientMessageId),
          chat: DeliveryChat.peer,
          isRead: false,
        ),
        DeliveryMark.clock,
      );
    }
    expect(server.stored, isEmpty);

    server.reachable = true;
    harness.transfers.connectivityChanged(online: true);
    await pumpEventQueue();

    expect(server.stored, ['one', 'two', 'three']);
    for (final message in sent) {
      expect(
        statusOf(outbox, message.clientMessageId),
        const OutgoingStatus.sent(),
      );
      expect(
        statuses[message.clientMessageId],
        isNot(contains(isA<OutgoingStatus$Failed>())),
      );
    }
    expect(
      {for (final request in server.requests) request.clientMessageId},
      {for (final message in sent) message.clientMessageId},
      reason: 'every attempt carries its message id, the idempotency key',
    );
  });

  test('online, a later text waits for an earlier one the server could not '
      'hear: it never overtakes it while that one backs off', () async {
    await open(
      online: true,
      backoff: const TransientBackoff(
        initialDelay: Duration(milliseconds: 20),
        maxDelay: Duration(milliseconds: 20),
      ),
    );
    final outbox = outboxOver(harness.transfers);
    server.unreachableFor = {'one'};

    final one = sendText(outbox, 'one');
    final two = sendText(outbox, 'two');
    for (var i = 0; i < 100; i++) {
      if (statusOf(outbox, two.clientMessageId) ==
          const OutgoingStatus.sent()) {
        break;
      }
      if (i == 3) server.unreachableFor = {};
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    expect(server.stored, ['one', 'two']);
    expect(statusOf(outbox, one.clientMessageId), const OutgoingStatus.sent());
    final texts = [for (final request in server.requests) request.payload.text];
    expect(
      texts.indexOf('two'),
      greaterThan(texts.lastIndexOf('one')),
      reason: 'two goes out only once one was sent, never in between',
    );
    expect(texts.where((text) => text == 'one').length, greaterThan(1));
  });

  test('a send held offline keeps sending across a restart, and is sent '
      'once with the same id when the network is back', () async {
    await open(online: false);
    final outbox = outboxOver(harness.transfers);
    server.reachable = false;
    final message = sendText(outbox, 'hello');
    await pumpEventQueue();
    await outbox.dispose();

    final restarted = await harness.restart(online: false);
    final again = outboxOver(restarted);
    final pending = await again.pendingFor(chat);
    await pumpEventQueue();

    expect(
      [for (final message in pending) message.clientMessageId],
      [message.clientMessageId],
    );
    expect(
      statusOf(again, message.clientMessageId),
      const OutgoingStatus.publishing(),
    );

    server.reachable = true;
    restarted.connectivityChanged(online: true);
    await pumpEventQueue();

    expect(server.stored, ['hello']);
    expect(
      statusOf(again, message.clientMessageId),
      const OutgoingStatus.sent(),
    );
    expect(
      {for (final request in server.requests) request.clientMessageId},
      {message.clientMessageId},
    );
  });

  test('an unreachable answer is reported, with no user content', () async {
    final recorder = RecordingDiagnostics.install();
    await open(online: false);
    final outbox = outboxOver(harness.transfers);
    server.reachable = false;
    sendText(outbox, 'secret');
    await pumpEventQueue();

    final events = recorder.whereOp(OutboxOp.unreachable);
    expect(events, isNotEmpty);
    for (final event in events) {
      expect('${event.fields}', isNot(contains('secret')));
    }
  });
}

/// A server that stores each message once per client message id and is
/// out of reach while [reachable] is false.
final class _Server implements OutgoingMessageSender<Note> {
  bool reachable = true;
  Set<String> unreachableFor = {};
  bool rejectNext = false;
  bool throwNext = false;

  final List<OutgoingSendRequest<Note>> requests = [];
  final List<String> stored = [];
  final Set<ClientMessageId> _seen = {};

  @override
  Future<OutgoingSendAnswer<Note>> send(
    OutgoingSendRequest<Note> request,
  ) async {
    requests.add(request);
    if (throwNext) {
      throwNext = false;
      throw StateError('socket closed');
    }
    if (rejectNext) {
      rejectNext = false;
      return const OutgoingSendAnswer.rejected('spam');
    }
    if (!reachable || unreachableFor.contains(request.payload.text)) {
      return const OutgoingSendAnswer.unreachable();
    }
    if (_seen.add(request.clientMessageId)) stored.add(request.payload.text);
    return OutgoingSendAnswer.sent(serverMessageId: request.proposedId);
  }
}
