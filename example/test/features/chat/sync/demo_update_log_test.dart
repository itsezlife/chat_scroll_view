/// The demo server's update log: the account sync contract, one update per
/// server change, the server's counters, and the live feed lost and back.
///
/// **Seam:** `DemoUpdateLog` over an in-memory `DemoChatServer`, observed
/// through `SyncSource` and its live feed.
library;

import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/demo_update_log.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

const _user = 'Me';
const _shipped = 10;

final _directory = [
  DemoSyncChat(
    id: 'ada',
    title: 'Ada',
    preview: 'Sent a sticker',
    date: DateTime.utc(2026),
  ),
  DemoSyncChat(
    id: 'grace',
    title: 'Grace',
    preview: 'See you tomorrow',
    date: DateTime.utc(2025, 12, 31),
  ),
];

Future<(DemoChatServer, DemoUpdateLog)> _logOver({
  ValueListenable<bool>? reachable,
  KeyValueStore? store,
}) async {
  final server = DemoChatServer(peerDelay: Duration.zero);
  final log = await DemoUpdateLog.load(
    server: server,
    chats: _directory,
    user: _user,
    shippedCount: _shipped,
    reachable: reachable,
    store: store,
    latency: Duration.zero,
  );
  addTearDown(() {
    log.dispose();
    server.dispose();
  });
  return (server, log);
}

void main() {
  SyncSourceContract.run(() async {
    final (_, log) = await _logOver();
    return SyncSourceHarness(
      source: log,
      change: () async => log.postPeer('ada', body: 'hello'),
      unknownChat: const CachedChatId('nobody'),
    );
  });

  group('each server change is one update', () {
    // The change, and the kind of update the log appends for it.
    final table =
        <
          ({
            String change,
            void Function(DemoChatServer, DemoUpdateLog) act,
            Type update,
          })
        >[
          (
            change: 'a peer posts',
            act: (_, log) => log.postPeer('ada', body: 'hi'),
            update: SyncUpdate$NewMessage,
          ),
          (
            change: 'a stored message is edited',
            act: (server, _) => server.editMessage('ada', _shipped, body: 'x'),
            update: SyncUpdate$EditMessage,
          ),
          (
            change: 'a message is deleted',
            act: (server, _) => server.deleteMessages('ada', [_shipped]),
            update: SyncUpdate$DeleteMessages,
          ),
          (
            change: 'a peer reads',
            act: (server, _) => server.markRead('ada', 4),
            update: SyncUpdate$ReadOutbox,
          ),
          (
            change: 'the user reads',
            act: (server, _) => server.markReadByUser('ada', _shipped),
            update: SyncUpdate$ReadInbox,
          ),
        ];
    for (final row in table) {
      test('${row.change}: ${row.update}', () async {
        final (server, log) = await _logOver();
        log.postPeer('ada', body: 'first');
        final before = await log.state();

        row.act(server, log);
        final answer = await log.difference(before);

        expect(answer, isA<Difference$Complete>());
        final updates = (answer as Difference$Complete).updates;
        expect(updates, hasLength(1));
        expect(updates.single.runtimeType, row.update);
      });
    }

    test(
      'a chat the account does not list is in the log, not the list',
      () async {
        final (server, log) = await _logOver();
        server.open('lone', nextId: 3);
        final before = await log.state();

        server.postPeer('lone');

        expect(await log.difference(before), isA<Difference$Complete>());
        expect(await log.chatsById([const CachedChatId('lone')]), isEmpty);
      },
    );

    test('an edit of the shipped history is not in the log', () async {
      final (server, log) = await _logOver();
      server.open('ada', nextId: _shipped);
      final before = await log.state();

      server.editMessage('ada', 3, body: 'x');

      expect(await log.difference(before), isA<Difference$Empty>());
    });
  });

  group('the server\'s counters', () {
    test('an incoming message above the read mark is unread, the user\'s '
        'own is not, and a read leaves what is past it', () async {
      final (server, log) = await _logOver();
      final peer = log.postPeer('ada', body: 'one');
      log.postPeer('ada', body: 'two');
      final before = await log.state();

      server.markReadByUser('ada', peer.id);
      final answer = await log.difference(before) as Difference$Complete;
      final summary = (await log.chatsById([const CachedChatId('ada')])).single;

      expect(
        answer.updates.single,
        SyncUpdate.readInbox(
          const CachedChatId('ada'),
          maxId: peer.id,
          stillUnread: 1,
        ),
      );
      expect(summary.unreadCount, 1);
      expect(summary.topMessage?.preview, 'two');
    });

    test('a chat with no stored message shows its shipped newest', () async {
      final (_, log) = await _logOver();

      final summary = (await log.chatsById([
        const CachedChatId('grace'),
      ])).single;

      expect(summary.topMessage?.id, _shipped - 1);
      expect(summary.topMessage?.preview, 'See you tomorrow');
      expect(summary.unreadCount, 0);
    });

    test('the user\'s own message carries its client message id', () async {
      final (server, log) = await _logOver();
      server.open('ada', nextId: _shipped);
      final before = await log.state();

      await server.send(
        const DemoServerSend(
          chatId: 'ada',
          clientMessageId: 'c1',
          sender: _user,
          body: 'mine',
        ),
      );
      final answer = await log.difference(before) as Difference$Complete;

      expect(
        answer.updates.single,
        isA<SyncUpdate$NewMessage>()
            .having((update) => update.outgoing, 'outgoing', isTrue)
            .having((update) => update.clientMessageId, 'cmid', 'c1'),
      );
    });
  });

  group('the live feed', () {
    test('a lost feed delivers nothing; back, it resubscribes', () async {
      final (_, log) = await _logOver();
      final batches = <UpdateBatch>[];
      var resubscribed = 0;
      log.listen(onBatch: batches.add, onResubscribed: () => resubscribed++);

      log
        ..feedLost()
        ..postPeer('ada', body: 'while away')
        ..feedBack();

      expect(batches, isEmpty);
      expect(resubscribed, 1);
    });

    test('an unreachable server fails requests and drops the feed until it '
        'is back', () async {
      final reachable = ValueNotifier(true);
      addTearDown(reachable.dispose);
      final (_, log) = await _logOver(reachable: reachable);
      var resubscribed = 0;
      final batches = <UpdateBatch>[];
      log.listen(onBatch: batches.add, onResubscribed: () => resubscribed++);

      reachable.value = false;
      log.postPeer('ada', body: 'cut');

      await expectLater(log.state(), throwsA(isA<SyncUnreachable>()));
      expect(batches, isEmpty);
      reachable.value = true;
      expect(resubscribed, 1);
    });
  });

  group('kept across runs', () {
    test('the cursor and the read marks are kept; a cursor from before this '
        'run is answered too long', () async {
      final store = FakeKeyValueStore();
      final (server, first) = await _logOver(store: store);
      final peer = first.postPeer('ada', body: 'one');
      server.markReadByUser('ada', peer.id);
      final old = await first.state();
      first.postPeer('ada', body: 'two');
      await pumpEventQueue();

      final second = await DemoUpdateLog.load(
        server: server,
        chats: _directory,
        user: _user,
        shippedCount: _shipped,
        store: store,
        latency: Duration.zero,
      );
      addTearDown(second.dispose);

      expect(second.pts, first.pts);
      expect(
        await second.difference(await second.state()),
        isA<Difference$Empty>(),
      );
      expect(await second.difference(old), isA<Difference$TooLong>());
      final summary = (await second.chatsById([
        const CachedChatId('ada'),
      ])).single;
      expect(summary.readInboxMaxId, peer.id);
      expect(summary.unreadCount, 1);
    });
  });
}
