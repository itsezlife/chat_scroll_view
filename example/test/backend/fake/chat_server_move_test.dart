/// The stored messages of a chat moved after a longer starting history, with
/// everything the server and the update log keep of them.
///
/// **Seam:** [ChatServerMove] over a chat's log, and [SyncSource$Fake.load]
/// over stores an earlier run kept.
library;

import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_log.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_move.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/history_changes.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_account.dart';

final _at = DateTime.utc(2026, 12, 25);

ChatServerMessage _message(int id, {String? clientMessageId}) =>
    ChatServerMessage(
      id: id,
      sender: 'Ada',
      body: 'message $id',
      sentAt: _at,
      clientMessageId: clientMessageId,
    );

void main() {
  group('ChatServerMove', () {
    test('what the server keeps of a stored message goes with it, what it '
        'keeps of the history stays', () {
      final log = ChatServerLog(
        nextId: 13,
        readUpTo: 11,
        messages: [
          _message(10, clientMessageId: 'a'),
          _message(12),
        ],
        changes: const {3: HistoryChange.deleted()},
        reactions: const {'3': <Object?>[], '10': <Object?>[]},
        opened: {4: null, 12: _at},
      );

      final moved = ChatServerMove.of(log, count: 15)!.apply(log);

      expect([for (final m in moved.messages) m.id], [15, 17]);
      expect(
        [for (final m in moved.messages) m.body],
        ['message 10', 'message 12'],
      );
      expect(moved.messages.first.clientMessageId, 'a');
      expect(moved.nextId, 18);
      expect(moved.readUpTo, 16);
      expect(moved.changes.keys, [3]);
      expect(moved.reactions.keys, ['3', '15']);
      expect(moved.opened, {4: null, 17: _at});
    });

    test('a mark before the stored messages covers the longer history', () {
      final log = ChatServerLog(nextId: 11, messages: [_message(10)]);
      final move = ChatServerMove.of(log, count: 15)!;

      expect(move.markOf(9), 14);
      expect(move.markOf(10), 15);
    });

    test('a chat with nothing stored gives its next id after the history', () {
      const log = ChatServerLog(nextId: 10);

      expect(ChatServerMove.of(log, count: 15)!.apply(log).nextId, 15);
    });

    test('nothing moves where the messages already come after it', () {
      final log = ChatServerLog(nextId: 11, messages: [_message(10)]);

      expect(ChatServerMove.of(log, count: 10), isNull);
      expect(ChatServerMove.of(log, count: 4), isNull);
    });
  });

  test('a device that follows the log is told to read again, and the unread '
      'messages stay unread', () async {
    const chat = ChatId('ada');
    final store = FakeKeyValueStore();
    Future<(ChatServer$Fake, SyncSource$Fake)> run(int shipped) async {
      final server = await ChatServer$Fake.load(
        store,
        seed: TestAccount.of(const [
          SeedChat(id: chat, title: 'Ada'),
        ], shipped: shipped),
      );
      final log = await SyncSource$Fake.load(
        server: server,
        describe: (key) => null,
        store: store,
      );
      return (server, log);
    }

    final (firstServer, firstLog) = await run(10);
    for (var n = 0; n < 3; n++) {
      firstLog.postPeer(chat, body: 'posted $n');
    }
    final cursor = await firstLog.state();
    await pumpEventQueue();
    firstLog.dispose();
    firstServer.dispose();

    final (server, log) = await run(14);
    addTearDown(() {
      log.dispose();
      server.dispose();
    });
    expect([for (final m in server.history(chat)) m.id], [14, 15, 16]);
    expect(await log.difference(cursor), isA<Difference$TooLong>());
    final summary = (await log.chats(limit: 10)).chats.single;
    expect(summary.topMessage?.id, 16);
    expect(summary.unreadCount, 3);
  });

  test('a chat the account does not have stays as it is', () async {
    const chat = ChatId('elsewhere');
    final store = FakeKeyValueStore();
    Future<ChatServer$Fake> load() => ChatServer$Fake.load(
      store,
      seed: TestAccount.of(const [], shipped: 10),
    );
    final first = await load();
    first.open(chat, nextId: 3);
    await pumpEventQueue();
    first.dispose();

    final server = await load();
    addTearDown(server.dispose);
    expect(await server.moveAfterHistories(), isEmpty);
    expect(server.nextIdOf(chat), 3);
  });
}
