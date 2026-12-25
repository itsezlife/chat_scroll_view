import 'dart:convert';
import 'dart:math' as math;

import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_history_remote.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_histories.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_message_cache_codec.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/backend_transport_fake.dart';
import '../support/test_account.dart';
import '../support/test_history.dart';

/// One backend with one chat of messages, as the contract drives it.
typedef _Rig = ({
  ChatHistoryRemote remote,
  CachedChatId chat,
  int oldest,
  int newest,
  void Function(int id) delete,
  void Function(int id, String text) edit,
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  _contract('in process', () => _inProcess(withSent: false));
  _contract(
    'in process, sent messages at the server\'s ids',
    () => _inProcess(withSent: true),
  );
  _contract('over Supabase', _supabase);

  test('in process, what was sent is the chat\'s end only where the server '
      'numbers the rows', () async {
    for (final withSent in [false, true]) {
      final server = ChatServer$Fake(seed: _sizes);
      final rig = _inProcess(withSent: withSent, server: server);
      final sent = server.postPeer(const ChatId('ada'), body: 'New');
      expect(sent.id, rig.newest + 1);

      final range = await rig.remote.span(
        rig.chat,
        fromId: rig.newest,
        toId: rig.newest + 9,
      );
      expect(range.messages.map((row) => row.id), [
        rig.newest,
        if (withSent) sent.id,
      ]);
      expect(
        (await rig.remote.ends(rig.chat)).newestId,
        withSent ? sent.id : rig.newest,
      );
    }
  });

  test('in process, a row the update log keeps is read too', () {
    final server = ChatServer$Fake(seed: _sizes);
    final rig = _inProcess(withSent: false, server: server);
    final sent = server.postPeer(const ChatId('ada'), body: 'New');
    final row = rig.remote.rowOf(
      CachedMessage(
        id: sent.id,
        sender: sent.sender,
        createdAt: sent.sentAt,
        updatedAt: sent.sentAt,
        body: jsonEncode(const ChatServerMessageCodec().encode(sent)),
      ),
    );
    expect((row.id, (row as ChatMessage$User).body.text), (sent.id, 'New'));
  });

  test('over Supabase, a server not reached is said so', () async {
    final remote = TestHistory.remoteOf(
      BackendTransport$Fake(
        invoke: (_, _) => throw const BackendFailure.unreachable('offline'),
      ).client,
    );
    const chat = ChatId.ofBackend(1);
    final unreachable = throwsA(isA<ChatHistoryUnreachable>());
    await expectLater(remote.ends(chat), unreachable);
    await expectLater(remote.span(chat, fromId: 1, toId: 9), unreachable);
  });
}

// What a chat's history counts on, whichever server answers.
void _contract(String name, _Rig Function() make) {
  group('$name:', () {
    test('a span in the middle has its messages in order, and more on both '
        'sides', () async {
      final rig = make();
      final from = rig.oldest + 70;
      final range = await rig.remote.span(
        rig.chat,
        fromId: from,
        toId: from + 9,
      );
      expect(range.messages.map((row) => row.id), [
        for (var id = from; id < from + 10; id++) id,
      ]);
      expect((range.hasOlder, range.hasNewer), (true, true));
    });

    test('a span over an end says where the chat ends', () async {
      final rig = make();
      final first = await rig.remote.span(
        rig.chat,
        fromId: rig.oldest,
        toId: rig.oldest + 9,
      );
      expect((first.hasOlder, first.oldestId), (false, rig.oldest));
      expect(first.hasNewer, isTrue);
      final last = await rig.remote.span(
        rig.chat,
        fromId: rig.newest - 4,
        toId: rig.newest + 50,
      );
      expect((last.hasNewer, last.newestId), (false, rig.newest));
      expect(last.messages.last.id, rig.newest);
    });

    test('the ends are the chat\'s, the oldest where it is known', () async {
      final rig = make();
      final ends = await rig.remote.ends(rig.chat);
      expect(ends.newestId, rig.newest);
      expect(ends.oldestId, anyOf(isNull, rig.oldest));
    });

    test('a scan answers what a read does', () async {
      final rig = make();
      Future<List<int>> read({required bool scan}) async => [
        for (final row in (await rig.remote.span(
          rig.chat,
          fromId: rig.oldest + 3,
          toId: rig.oldest + 80,
          scan: scan,
        )).messages)
          row.id,
      ];
      expect(await read(scan: true), await read(scan: false));
    });

    test('a deleted message is not answered, an edited one as it is '
        'now', () async {
      final rig = make();
      final at = rig.oldest + 100;
      rig
        ..delete(at)
        ..edit(at + 1, 'As it is now');
      final range = await rig.remote.span(
        rig.chat,
        fromId: at - 1,
        toId: at + 1,
      );
      expect(range.messages.map((row) => row.id), [at - 1, at + 1]);
      expect(
        (range.messages.last as ChatMessage$User).body.text,
        'As it is now',
      );
    });

    test('the changes since a cursor are the edits and the deletes after it; '
        'none for no cursor', () async {
      final rig = make();
      final changes = rig.remote.changes!;
      final at = rig.oldest + 100;
      final start = await changes.changesSince(rig.chat, null);
      expect(start, isA<MessageChanges$TooFar>());

      rig
        ..delete(at)
        ..edit(at + 1, 'As it is now');
      final since =
          await changes.changesSince(rig.chat, start.cursor)
              as MessageChanges$Since;
      expect([
        for (final change in since.changes)
          (change.id, change is MessageChange$Delete),
      ], unorderedEquals([(at, true), (at + 1, false)]));
      final after =
          await changes.changesSince(rig.chat, since.cursor)
              as MessageChanges$Since;
      expect(after.changes, isEmpty);
    });

    test('a message kept as the history gave it is read back', () async {
      final rig = make();
      final range = await rig.remote.span(
        rig.chat,
        fromId: rig.oldest,
        toId: rig.oldest,
      );
      final message = range.messages.single as ChatMessage$User;
      final kept = const ChatMessageCacheCodec().encode(message);
      final back = rig.remote.rowOf(kept) as ChatMessage$User;
      expect(
        (back.id, back.senderId, back.body.text),
        (message.id, message.senderId, message.body.text),
      );
    });

    test('a row in no form of the server throws', () {
      final at = DateTime.utc(2026);
      expect(
        () => make().remote.rowOf(
          CachedMessage(
            id: 1,
            sender: 'Ada',
            createdAt: at,
            updatedAt: at,
            body: 'not json',
          ),
        ),
        throwsFormatException,
      );
    });

    test('a read mark is answered where the server keeps them', () async {
      final rig = make();
      expect(
        await rig.remote.readMark(rig.chat),
        rig.remote.keepsReadMarks ? rig.oldest + 5 : isNull,
      );
    });
  });
}

final _sizes = AccountSeed(
  self: TestAccount.me,
  histories: BundledHistories(
    messages: BundledMessages.sizes,
    self: TestAccount.me,
  ),
);

_Rig _inProcess({required bool withSent, ChatServer$Fake? server}) {
  const chat = ChatId('ada');
  const newest = 5999;
  final demo = (server ?? ChatServer$Fake(seed: _sizes))
    ..open(chat, nextId: newest + 1);
  return (
    remote: ChatHistoryRemote$Fake(
      demo,
      ChatServerRows(OutgoingMedia()),
      withSent: withSent,
      pageLatency: Duration.zero,
    ),
    chat: chat,
    oldest: 0,
    newest: newest,
    delete: (id) => demo.deleteMessages(chat, [id]),
    edit: (id, text) => demo.editMessage(chat, id, body: text),
  );
}

_Rig _supabase() {
  const newest = 200;
  final texts = {for (var id = 1; id <= newest; id++) id: 'm$id'};
  final log = <int>[];
  Map<String, Object?> row(int id) => {
    'id': id,
    'chat_id': 1,
    'sender_id': 1,
    'created_at': 1583108356,
    'updated_at': 1583108356,
    'kind': 0,
    'flags': 0,
    'content': texts[id],
  };
  final transport = BackendTransport$Fake(
    invoke: (function, body) {
      switch (function) {
        case 'load_chat':
          return {
            'chat': {'last_message': row(texts.keys.reduce(math.max))},
          };
        case 'load_messages':
          final (from, to) = (body['from_id']! as int, body['to_id']! as int);
          final ids = texts.keys.toList()..sort();
          return {
            'messages': [
              for (final id in ids)
                if (id >= from && id <= to) row(id),
            ],
            'has_older': ids.first < from,
            'has_newer': ids.last > to,
            'oldest_id': ids.first,
            'newest_id': ids.last,
          };
        case 'changes_since':
          final since = switch (body['cursor']) {
            final String cursor => int.parse(cursor),
            _ => null,
          };
          return {
            'changes': [
              for (final id in {...log.skip(since ?? log.length)})
                texts.containsKey(id)
                    ? {'id': id, 'deleted': false, 'message': row(id)}
                    : {'id': id, 'deleted': true},
            ],
            'cursor': '${log.length}',
            'too_far': since == null,
          };
        case 'get_read_state':
          return {'last_read_message_id': 6};
        default:
          throw StateError('unexpected $function');
      }
    },
  );
  return (
    remote: TestHistory.remoteOf(transport.client),
    chat: const ChatId.ofBackend(1),
    oldest: 1,
    newest: newest,
    delete: (id) {
      texts.remove(id);
      log.add(id);
    },
    edit: (id, text) {
      texts[id] = text;
      log.add(id);
    },
  );
}
