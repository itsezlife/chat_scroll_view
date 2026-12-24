import 'dart:io';

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/common/models/chat_message.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_delivery.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_chat_state_writer.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_transport.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:mpx_transfer/testing.dart';

/// The backend chat sends through the outbox, over the real transfer
/// engine: each attempt carries the message's client message id, which the
/// backend stores once; a send it cannot hear keeps the clock and goes again
/// when the network is back, in the order the user sent; only its refusal
/// fails a message.
void main() {
  const chat = 'backend-1';
  const newest = 5;

  late Directory directory;
  late Transfers transfers;
  late DemoOutbox demo;
  late _Backend server;

  Future<void> open({required bool online}) async {
    transfers = await Transfers.open(
      cache: const TransferBytesCache(keyOf: MpxStack.cacheKeyOf),
      directory: '${directory.path}/transfers',
      lifecycle: ManualPlaybackLifecycleSource(
        initial: AppLifecycleState.resumed,
      ),
      transports: [FakeUploadTransport()],
      online: online,
    );
    demo = DemoOutbox(transfers: OutboxTransfers.of(transfers));
  }

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('backend_outbox_');
    server = _Backend(nextId: newest + 1);
  });

  tearDown(() async {
    await demo.dispose();
    await transfers.dispose();
    directory.deleteSync(recursive: true);
  });

  Future<DemoOutboxChat> bind({
    void Function(DenialReason reason)? onDenied,
  }) async {
    final source = BackendChatDataSource.forTest(
      invoke: server.invoke,
      transport: server,
    )..seedBoundaries(newestKnownId: newest, reachedNewest: true);
    final bound = demo.chat(chat);
    await bound.attach(source, onDenied: (_, reason) => onDenied?.call(reason));
    return bound;
  }

  OutgoingStatus statusOf(OutgoingMessage message) => demo.outbox
      .byClientMessageId(const ChatId(chat), message.clientMessageId)!
      .status;

  Future<void> until(bool Function() done, String what) async {
    for (var i = 0; i < 300; i++) {
      if (done()) return;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('$what did not happen');
  }

  test('three texts sent offline keep the clock and reach the backend 1, 2, '
      '3, once each, with their client message ids, when the network is '
      'back', () async {
    await open(online: false);
    final bound = await bind();
    server.reachable = false;

    final sent = [
      for (final text in ['one', 'two', 'three']) bound.sendText(text)!,
    ];
    await until(() => server.calls > 0, 'the first attempt');
    await pumpEventQueue();

    for (final message in sent) {
      expect(statusOf(message), isNot(isA<OutgoingStatus$Failed>()));
      expect(bound.deliveryOf(message.position), DemoDelivery.sending);
    }
    expect(server.stored, isEmpty);

    server.reachable = true;
    transfers.connectivityChanged(online: true);
    await until(
      () => sent.every((m) => statusOf(m) == const OutgoingStatus.sent()),
      'the sends',
    );

    expect(server.stored.values.toList(), ['one', 'two', 'three']);
    expect(server.stored.keys.toList(), [
      for (final message in sent) '${message.clientMessageId}',
    ]);
    for (final (index, text) in ['one', 'two', 'three'].indexed) {
      final row = bound.source!.getMessage(newest + 1 + index);
      expect(row, isA<UserChatMessage>());
      expect((row! as UserChatMessage).content, text);
      expect(bound.deliveryOf(row.id), isNot(DemoDelivery.sending));
    }
  });

  test('a send the backend answered but whose answer was lost is stored '
      'once: the resend gets the same message back', () async {
    await open(online: true);
    final bound = await bind();
    server.loseNextAnswer = true;

    final message = bound.sendText('hello')!;
    await until(
      () => statusOf(message) == const OutgoingStatus.sent(),
      'the send',
    );

    expect(server.calls, greaterThanOrEqualTo(2));
    expect(server.stored.values.toList(), ['hello']);
  });

  test('a refusal fails the message, with Retry', () async {
    await open(online: true);
    final bound = await bind();
    server.refuseNext = 'message_too_large';

    final message = bound.sendText('too long')!;
    await until(
      () => statusOf(message) is OutgoingStatus$Failed,
      'the failure',
    );

    expect(
      statusOf(message),
      const OutgoingStatus.failed(
        OutgoingFailure.rejected('message_too_large'),
      ),
    );
    expect(bound.isFailedAt(message.position), isTrue);
    expect(server.stored, isEmpty);
  });

  test('a delete and a read mark made offline go to the backend once the '
      'network is back: the delete by the message id, the read mark the '
      'highest of the burst', () async {
    await open(online: false);
    final bound = await bind();
    server.reachable = false;

    bound
      ..deleteMessages([3])
      ..markRead(2)
      ..markRead(4)
      ..flushActions();
    expect(bound.source!.getMessage(3), isNull, reason: 'gone at once');
    expect(bound.pendingReadMark, 4);
    await until(() => server.calls > 0, 'the first attempt');

    server.reachable = true;
    transfers.connectivityChanged(online: true);
    await until(
      () => server.deletes.isNotEmpty && server.readMarks.isNotEmpty,
      'the actions',
    );
    expect(server.deletes.single['message_id'], 3);
    expect(server.readMarks, [4]);
    await until(() => bound.pendingReadMark == null, 'the read mark settled');
  });

  group('reactions', () {
    const heart = Reaction.emoji('❤️');
    const thumb = Reaction.emoji('👍');

    test('a burst reaches the backend as the last set, under the message id, '
        'and stays on the message', () async {
      await open(online: false);
      demo.chatStateWriter = BackendChatStateWriter(server);
      final bound = await bind();
      bound.source!.upsertMessages([_row(3)]);
      server.reachable = false;

      bound.reactions
        ..react(3, heart, ReactionTrigger.pick)
        ..react(3, thumb, ReactionTrigger.pick);
      bound.flushActions();
      await until(() => server.calls > 0, 'the first attempt');
      expect(bound.reactions.effectiveAt(3).own, [thumb]);

      server.reachable = true;
      transfers.connectivityChanged(online: true);
      await until(() => server.reactionSets.isNotEmpty, 'the reactions');
      expect(server.reactionSets.single, {
        'p_chat_id': 1,
        'p_reactions': [thumb.key.encoded],
        'p_message_id': 3,
      });
      await until(
        () =>
            (bound.source!.getMessage(3)! as UserChatMessage).reactions != null,
        'the answer',
      );
      expect(bound.reactions.effectiveAt(3).own, [thumb]);
    });

    test("the backend's refusal takes the reaction off and says why", () async {
      await open(online: true);
      demo.chatStateWriter = BackendChatStateWriter(server);
      final denied = <DenialReason>[];
      final bound = await bind(onDenied: denied.add);
      bound.source!.upsertMessages([_row(3)]);
      server.refuseNext = 'reaction_not_in_list';

      bound.reactions.react(3, heart, ReactionTrigger.pick);
      expect(bound.reactions.effectiveAt(3).own, [heart]);
      bound.flushActions();
      await until(() => denied.isNotEmpty, 'the refusal');
      expect(denied, [
        const DenialReason.reaction(ReactionDenial.notInChatList),
      ]);
      expect(bound.reactions.effectiveAt(3), MessageReactions.none);
    });
  });
}

UserChatMessage _row(int id) => UserChatMessage(
  id: id,
  sender: 'ada',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  content: 'message $id',
);

/// The `send_message` function: it stores each message once per client
/// message id and is out of reach while [reachable] is false. The read
/// marks go through the RPC `read_history`, as the signed-in user.
final class _Backend implements BackendTransport {
  _Backend({required int nextId}) : _nextId = nextId;

  int _nextId;
  bool reachable = true;
  bool loseNextAnswer = false;
  String? refuseNext;
  int calls = 0;

  /// Each delete_message request, in order.
  final List<Map<String, dynamic>> deletes = [];

  /// Each read mark read_history stored, in order.
  final List<int> readMarks = [];

  /// Each set of reactions taken, in order.
  final List<Map<String, Object?>> reactionSets = [];

  /// The stored bodies, by client message id, in the order stored.
  final Map<String, String> stored = {};
  final Map<String, int> _ids = {};

  @override
  Future<bool> probe() async => reachable;

  @override
  Future<Map<String, dynamic>> invoke(
    String name,
    Map<String, dynamic> body,
  ) async {
    calls++;
    if (!reachable) {
      throw BackendConnectionException('no route', transient: true);
    }
    switch (name) {
      case 'delete_message':
        deletes.add(body);
        return {'deleted': true};
    }
    expect(name, 'send_message');
    if (refuseNext case final slug?) {
      refuseNext = null;
      return {
        'error': {'code': 3001, 'slug': slug, 'message': 'no'},
      };
    }
    final clientMessageId = body['client_message_id'] as String;
    final content = body['content'] as String;
    final id = _ids.putIfAbsent(clientMessageId, () {
      stored[clientMessageId] = content;
      return _nextId++;
    });
    if (loseNextAnswer) {
      loseNextAnswer = false;
      throw BackendConnectionException('timed out', transient: true);
    }
    return {
      'message': {
        'id': id,
        'chat_id': 1,
        'sender_id': 1,
        'created_at': 1583108356,
        'updated_at': 1583108356,
        'kind': 0,
        'flags': 0,
        'reply_to_id': null,
        'content': stored[clientMessageId],
        'rich_content': null,
        'extra': {'legacy_sender': 'Hixie'},
        'client_message_id': clientMessageId,
      },
    };
  }

  @override
  bool get signedIn => true;

  @override
  Future<void> signInAnonymously() async {}

  @override
  Future<Object?> rpc(String function, Map<String, Object?> params) async {
    calls++;
    if (!reachable) throw const BackendUnreachable('no route');
    if (function == 'set_message_reactions') {
      if (refuseNext case final slug?) {
        refuseNext = null;
        throw BackendRefused(slug, slug);
      }
      reactionSets.add(params);
      return const <String, Object?>{'reactions': null};
    }
    expect(function, 'read_history');
    readMarks.add(params['p_max_id']! as int);
    return const <String, Object?>{};
  }

  @override
  void Function() followInserts({
    required String table,
    required String column,
    required Object value,
    required void Function(Map<String, dynamic> row) onInsert,
    required void Function({required bool up}) onLink,
  }) => fail('unexpected follow of $table');

  @override
  void Function() followBroadcast({
    required String topic,
    required void Function(String event, Map<String, dynamic> payload) onEvent,
    required void Function({required bool up}) onLink,
  }) => fail('unexpected follow of $topic');
}
