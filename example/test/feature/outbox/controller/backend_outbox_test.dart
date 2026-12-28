import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_commands_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_messages_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_reactions_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:content_model/content_model.dart'
    show
        MessageReactions,
        Reaction,
        ReactionDenial,
        ReactionTrigger,
        SyncEngine,
        SyncUpdate;
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:mpx_transfer/testing.dart';

import '../../../support/backend_transport_fake.dart';
import '../../../support/test_account.dart';
import '../../../support/test_history.dart';

/// The backend chat sends through the outbox, over the real transfer
/// engine: each attempt carries the message's client message id, which the
/// backend stores once; a send it cannot hear keeps the clock and goes again
/// when the network is back, in the order the user sent; only its refusal
/// fails a message.
void main() {
  const chat = ChatId.ofBackend(1);
  const newest = 5;

  late Directory directory;
  late Transfers transfers;
  late AppOutbox demo;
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
    demo = AppOutbox(
      transfers: OutboxTransfers.of(transfers),
      session: TestAccount.session,
      messages: AccountMessages$Supabase(
        server.transport.client,
        session: TestAccount.session,
        commands: AccountCommands$Supabase(server.transport.client),
      ),
      reactions: AccountReactions$Supabase(
        server.transport.client,
        session: BackendSession(
          client: server.transport.client,
          store: FakeKeyValueStore(),
        ),
      ),
      describe: BundledPacks.describe,
    );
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

  Future<OutboxChat> bind({OutboxDeniedListener? onDenied}) async {
    final source = TestHistory.unopened(server.transport.client)
      ..seedBoundaries(newestKnownId: newest, reachedNewest: true);
    final bound = demo.chat(chat);
    final binding = bound.bind(source);
    if (onDenied case final heard?) binding.addDeniedListener(heard);
    await binding.restore();
    return bound;
  }

  OutgoingStatus statusOf(OutgoingMessage message) =>
      demo.outbox.byClientMessageId(chat, message.clientMessageId)!.status;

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
      expect(bound.binding.deliveryOf(message.position), DeliveryMark.clock);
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
      expect(row, isA<ChatMessage$User>());
      expect((row! as ChatMessage$User).content, text);
      expect(bound.binding.deliveryOf(row.id), isNot(DeliveryMark.clock));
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
    expect(bound.binding.isFailedAt(message.position), isTrue);
    expect(server.stored, isEmpty);
  });

  test('a delete and a read mark made offline go to the backend once the '
      'network is back: the delete by the message id, the read mark the '
      'highest of the burst', () async {
    await open(online: false);
    final bound = await bind();
    server.reachable = false;

    bound.binding
      ..deleteMessages([3])
      ..markRead(2)
      ..markRead(4)
      ..flushActions();
    expect(bound.source!.getMessage(3), isNull, reason: 'gone at once');
    expect(bound.binding.pendingReadMark, 4);
    await until(() => server.calls > 0, 'the first attempt');

    server.reachable = true;
    transfers.connectivityChanged(online: true);
    await until(
      () => server.deletes.isNotEmpty && server.readMarks.isNotEmpty,
      'the actions',
    );
    expect(server.deletes.single['message_id'], 3);
    expect(server.readMarks, [4]);
    await until(
      () => bound.binding.pendingReadMark == null,
      'the read mark settled',
    );
  });

  test('a media send is denied: the backend takes text alone. The chat hears '
      'the denial once, and the row says it was not sent', () async {
    await open(online: true);
    final denied = <(CapabilityAction, DenialReason)>[];
    final bound = await bind(
      onDenied: (action, reason) => denied.add((action, reason)),
    );

    final [message] = bound.sendPlanned(
      [PlannedSend.single(AttachItems.photo('p'), form: SendForm.media)],
      bodies: ['A caption'],
    );
    await until(
      () => statusOf(message!) is OutgoingStatus$Failed,
      'the denial',
    );

    expect(denied, [
      (CapabilityAction.sendPhoto, const DenialReason.everyone()),
    ]);
    expect(bound.binding.isFailedAt(message!.position), isTrue);
    expect(server.calls, 0);
  });

  group('account sync:', () {
    late FakeSyncSource log;
    late SyncEngine engine;
    late OutgoingReceipts receipts;

    setUp(() async {
      log = FakeSyncSource();
      engine = SyncEngine(source: log, store: FakeSyncStore())..launched();
      await open(online: true);
      receipts = OutgoingReceipts(demo.outbox);
      demo.followSync(engine, receipts);
      await pumpEventQueue();
    });
    tearDown(() async {
      receipts.dispose();
      engine.dispose();
    });

    Future<({OutboxChat bound, List<String> heard})> follow() async {
      final bound = await bind();
      final heard = <String>[];
      bound.binding.addReadElsewhereListener(
        (_) => heard.add('read elsewhere'),
      );
      bound.binding.addHistoryStaleListener(() => heard.add('stale'));
      return (bound: bound, heard: heard);
    }

    Future<void> commit(SyncUpdate update) async {
      log.append([update]);
      await pumpEventQueue();
    }

    test('a read mark above the ones this device sent is a read '
        'elsewhere', () async {
      final (bound: _, :heard) = await follow();
      await commit(const SyncUpdate.readInbox(chat, maxId: 5, stillUnread: 0));
      expect(heard, ['read elsewhere']);
    });

    test("this device's own read mark coming back is not", () async {
      final (:bound, :heard) = await follow();
      bound.markRead(5);
      await commit(const SyncUpdate.readInbox(chat, maxId: 4, stillUnread: 1));
      await commit(const SyncUpdate.readInbox(chat, maxId: 5, stillUnread: 0));
      expect(heard, isEmpty);
    });

    test('a history too long to list is stale', () async {
      final (bound: _, :heard) = await follow();
      await commit(const SyncUpdate.chatTooLong(chat));
      expect(heard, ['stale']);
    });

    test("another chat's changes are not this chat's", () async {
      final (bound: _, :heard) = await follow();
      await commit(
        const SyncUpdate.readInbox(
          ChatId.ofBackend(2),
          maxId: 9,
          stillUnread: 0,
        ),
      );
      expect(heard, isEmpty);
    });
  });

  group('reactions', () {
    const heart = Reaction.emoji('❤️');
    const thumb = Reaction.emoji('👍');

    test('a burst reaches the backend as the last set, under the message id, '
        'and stays on the message', () async {
      await open(online: false);
      final bound = await bind();
      bound.source!.upsertMessages([_row(3)]);
      server.reachable = false;

      bound.reactions
        ..react(3, heart, ReactionTrigger.pick)
        ..react(3, thumb, ReactionTrigger.pick);
      bound.binding.flushActions();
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
            (bound.source!.getMessage(3)! as ChatMessage$User).reactions !=
            null,
        'the answer',
      );
      expect(bound.reactions.effectiveAt(3).own, [thumb]);
    });

    test("the backend's refusal takes the reaction off and says why", () async {
      await open(online: true);
      final denied = <DenialReason>[];
      final bound = await bind(onDenied: (_, reason) => denied.add(reason));
      bound.source!.upsertMessages([_row(3)]);
      server.refuseNext = 'reaction_not_in_list';

      bound.reactions.react(3, heart, ReactionTrigger.pick);
      expect(bound.reactions.effectiveAt(3).own, [heart]);
      bound.binding.flushActions();
      await until(() => denied.isNotEmpty, 'the refusal');
      expect(denied, [
        const DenialReason.reaction(ReactionDenial.notInChatList),
      ]);
      expect(bound.reactions.effectiveAt(3), MessageReactions.none);
    });
  });
}

ChatMessage$User _row(int id) => ChatMessage$User(
  id: id,
  sender: 'ada',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  content: 'message $id',
);

/// The `send_message` function: it stores each message once per client
/// message id and is out of reach while [reachable] is false. The read
/// marks go through the RPC `read_history`, as the signed-in user.
final class _Backend {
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

  late final BackendTransport$Fake transport = BackendTransport$Fake(
    invoke: _invoke,
    rpc: _rpc,
  );

  Future<Map<String, dynamic>> _invoke(
    String name,
    Map<String, Object?> body,
  ) async {
    calls++;
    if (!reachable) {
      throw const BackendFailure.unreachable('no route');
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
    final clientMessageId = body['client_message_id']! as String;
    final content = body['content']! as String;
    final id = _ids.putIfAbsent(clientMessageId, () {
      stored[clientMessageId] = content;
      return _nextId++;
    });
    if (loseNextAnswer) {
      loseNextAnswer = false;
      throw const BackendFailure.unreachable('timed out');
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

  Future<Object?> _rpc(String function, Map<String, Object?> params) async {
    calls++;
    if (!reachable) throw const BackendFailure$Unreachable('no route');
    if (function == 'set_message_reactions') {
      if (refuseNext case final slug?) {
        refuseNext = null;
        throw BackendFailure$Refused(slug, slug);
      }
      reactionSets.add(params);
      return const <String, Object?>{'reactions': null};
    }
    expect(function, 'read_history');
    readMarks.add(params['p_max_id']! as int);
    return const <String, Object?>{};
  }
}
