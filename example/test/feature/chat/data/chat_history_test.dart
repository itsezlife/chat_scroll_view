import 'dart:async';

import 'package:chat_outbox/chat_outbox.dart' show OutboxNumbering;
import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_history_remote.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_histories.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_message_cache_codec.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_history.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_account.dart';

const ChatId _chat = ChatId('ada');

/// The newest message the chat ships with.
const int _last = 5999;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ChatServer$Fake server;
  late FakeMessageCache cache;
  late OutboxHistory$Fake sent;
  late _CountedRemote remote;

  setUp(() {
    server = ChatServer$Fake(
      seed: AccountSeed(
        self: TestAccount.me,
        histories: BundledHistories(
          messages: BundledMessages.sizes,
          self: TestAccount.me,
        ),
      ),
    )..open(_chat, nextId: _last + 1);
    cache = FakeMessageCache();
    sent = OutboxHistory$Fake(server, ChatServerRows(OutgoingMedia()));
    remote = _CountedRemote(
      ChatHistoryRemote$Fake(server, ChatServerRows(OutgoingMedia())),
    );
  });

  Future<ChatHistory> open({MessageCatchUp? catchUp}) async {
    final history = await ChatHistory.open(
      remote,
      chat: _chat,
      numbering: OutboxNumbering.local(history: sent),
      cache: cache,
      catchUp: catchUp,
    );
    addTearDown(history.dispose);
    return history;
  }

  // The chat read once and shut: its newest rows are on the device.
  Future<void> readOnce() async {
    final history = await open();
    await history.openWindow(_last - 10, _last);
    await _settle();
    history.dispose();
    await _settle();
    remote.asked.clear();
    remote.answered.clear();
  }

  group('a chat whose sent messages the device numbers', () {
    test('opened again, shows its rows from the device before the server '
        'answers anything', () async {
      await readOnce();
      remote.stall = Completer<void>();

      final history = await open();
      expect(history.openedFromCache, isTrue);
      expect((history.oldestKnownId, history.newestKnownId), (0, _last));
      final rows = await history.openWindow(_last - 10, _last);
      expect(rows.map((row) => row.id).last, _last);
      expect(rows, hasLength(11));

      // The refresh is behind it.
      expect(remote.answered, isEmpty);
      remote.stall!.complete();
      await _settle();
      expect(remote.answered, isNotEmpty);
      expect(history.newestKnownId, _last);
    });

    test('opened the first time, reads the rows it opens at from the '
        'server', () async {
      final history = await open();
      expect(history.openedFromCache, isFalse);
      final rows = await history.openWindow(_last - 3, _last);
      expect(rows.map((row) => row.id), [
        for (var id = _last - 3; id <= _last; id++) id,
      ]);
    });

    test('serves back the rows placed past the shared ones, and keeps them '
        'out of the cache', () async {
      final history = await open();
      await _settle();
      history.insertMessage(_row(_last + 1, 'Sent'), reason: 'server');
      await _settle();

      final rows = await history.fetchRange(
        fromId: _last - 1,
        toId: _last + 40,
      );
      await _settle();
      expect(rows.map((row) => row.id), [_last - 1, _last, _last + 1]);
      expect(history.newestKnownId, _last + 1, reason: 'a page keeps the end');
      expect(
        (await cache.read(_chat, _last + 1, _last + 40)).messages,
        isEmpty,
      );
      expect((await cache.readBounds(_chat))?.newestId, _last);
    });

    test('shows none of account sync\'s rows past the shared ones', () async {
      await readOnce();
      // The same place on the server is another message.
      await cache.put(_chat, [
        const ChatMessageCacheCodec().encode(_row(_last + 1, 'Of the server')),
      ]);
      final history = await open();
      final rows = await history.fetchRange(
        fromId: _last - 1,
        toId: _last + 40,
      );
      expect(rows.map((row) => row.id), [_last - 1, _last]);
      expect(history.newestKnownId, _last);
    });

    test('a row placed where the last shared message was deleted is the '
        'device\'s', () async {
      final history = await open();
      await history.openWindow(_last - 10, _last);
      server.deleteMessages(_chat, [_last]);
      history
        ..removeMessages([_last])
        ..finalizeRemoval(_last);
      await _settle();
      history.insertMessage(_row(_last, 'Sent'), reason: 'server');
      await _settle();

      final rows = await history.fetchRange(fromId: _last - 1, toId: _last);
      expect(_textOf(rows.last), 'Sent');
      history.dispose();
      await _settle();
      expect((await cache.readBounds(_chat))?.newestId, _last - 1);
    });

    test('a deleted message stays gone, and an edited one edited, at the next '
        'open', () async {
      await readOnce();
      server
        ..deleteMessages(_chat, [_last - 1])
        ..editMessage(_chat, _last - 2, body: 'Edited');
      final first = await open();
      await first.fetchRange(fromId: _last - 10, toId: _last);
      await _settle();
      first.dispose();

      final history = await open();
      final rows = await history.openWindow(_last - 2, _last);
      expect(rows.map((row) => row.id), [_last - 2, _last]);
      expect(_textOf(rows.first), 'Edited');
    });

    test('a scan prefers the row the chat holds, and is kept for the '
        'next', () async {
      final history = await open();
      final scanned = await history.messagesBetween(100, 140);
      expect(scanned, hasLength(41));
      await _settle();
      remote.asked.clear();
      history.updateMessage(_row(120, 'Edited here'));
      await _settle();
      final again = await history.messagesBetween(100, 140);
      expect(_textOf(again[20]), 'Edited here');
      expect(remote.asked, isEmpty);
    });

    test('a catch-up changes the shared messages only', () async {
      await readOnce();
      final catchUp = MessageCatchUp(cache: cache, server: remote.changes!);
      await catchUp.run([_chat]);
      final history = await open(catchUp: catchUp);
      await history.fetchRange(fromId: _last - 10, toId: _last);
      server
        ..editMessage(_chat, _last, body: 'Edited elsewhere')
        ..postPeer(_chat, body: 'New');
      await catchUp.run([_chat]);
      await _settle();
      final rows = await history.fetchRange(fromId: _last - 1, toId: _last + 9);
      expect(rows.map((row) => row.id), [_last - 1, _last]);
      expect(_textOf(rows.last), 'Edited elsewhere');
      expect(history.newestKnownId, _last);
    });
  });

  test('a chat the server numbers takes the rows sent into it as its '
      'own', () async {
    final numbered = ChatHistoryRemote$Fake(
      server,
      ChatServerRows(OutgoingMedia()),
      withSent: true,
    );
    server.postPeer(_chat, body: 'New');
    // From the server, then from the device.
    for (var opens = 0; opens < 2; opens++) {
      final history = await ChatHistory.open(
        numbered,
        chat: _chat,
        numbering: const OutboxNumbering.server(),
        cache: cache,
      );
      addTearDown(history.dispose);
      expect(history.newestKnownId, _last + 1);
      final rows = await history.fetchRange(fromId: _last, toId: _last + 9);
      await _settle();
      expect(rows.map((row) => row.id), [_last, _last + 1]);
      expect(await history.cachedSpan(_last, _last + 1), hasLength(2));
    }
  });

  group('a chat the server numbers, read once', () {
    // Opened within a deadline the test's latency is over.
    Future<ChatHistory> openAgain() async {
      final history = await ChatHistory.open(
        ChatHistoryRemote$Fake(
          server,
          ChatServerRows(OutgoingMedia()),
          withSent: true,
        ),
        chat: _chat,
        numbering: const OutboxNumbering.server(),
        cache: cache,
        deadline: const Duration(milliseconds: 20),
      );
      addTearDown(history.dispose);
      return history;
    }

    setUp(() async {
      final first = await openAgain();
      await first.fetchRange(fromId: _last - 10, toId: _last);
      await _settle();
      first.dispose();
      server.postPeer(_chat, body: 'New');
    });

    test('opens from the device when the server is slow, and takes the late '
        'answer', () async {
      server.requests.latencies[ChatServerRequest.historyEnds] = const Duration(
        milliseconds: 100,
      );

      final history = await openAgain();
      expect(history.openedFromCache, isTrue);
      expect(history.newestKnownId, _last);

      await _settle();
      await _settle();
      expect(history.newestKnownId, _last + 1);
    });

    test('opens from the device when the server is not reached', () async {
      server.requests.isCut = () => true;

      final history = await openAgain();
      expect(history.openedFromCache, isTrue);
      expect(history.newestKnownId, _last);
    });

    test('does not open when the server refuses it: the device\'s copy is not '
        'shown past a refusal', () async {
      server.requests.refusals[ChatServerRequest.historyEnds] = 'not_a_member';

      await expectLater(openAgain(), throwsA(isA<ChatServerRefused>()));
    });

    test('that opened from the device before a slow refusal stays open on what '
        'the device has', () async {
      server.requests
        ..latencies[ChatServerRequest.historyEnds] = const Duration(
          milliseconds: 100,
        )
        ..refusals[ChatServerRequest.historyEnds] = 'not_a_member';

      final history = await openAgain();
      await _settle();
      await _settle();

      expect(history.openedFromCache, isTrue);
      expect(history.newestKnownId, _last);
      expect(await history.cachedSpan(_last - 1, _last), hasLength(2));
    });
  });
}

ChatMessage$User _row(int id, String text) => ChatMessage$User(
  id: id,
  sender: 'You',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  content: text,
);

String _textOf(IChatMessage row) => (row as ChatMessage$User).body.text;

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 60));

/// [_remote], its calls counted and held while [stall] is set.
final class _CountedRemote implements ChatHistoryRemote {
  _CountedRemote(this._remote);

  final ChatHistoryRemote _remote;

  final List<String> asked = [];
  final List<String> answered = [];
  Completer<void>? stall;

  Future<T> _count<T>(String call, Future<T> Function() ask) async {
    asked.add(call);
    if (stall case final stall?) await stall.future;
    final answer = await ask();
    answered.add(call);
    return answer;
  }

  @override
  Future<ChatHistorySpan> span(
    CachedChatId chat, {
    required int fromId,
    required int toId,
    bool scan = false,
  }) => _count(
    'span',
    () => _remote.span(chat, fromId: fromId, toId: toId, scan: scan),
  );

  @override
  IChatMessage rowOf(CachedMessage row) => _remote.rowOf(row);

  @override
  Future<ChatHistoryEnds> ends(CachedChatId chat) =>
      _count('ends', () => _remote.ends(chat));

  @override
  bool get keepsReadMarks => _remote.keepsReadMarks;

  @override
  Future<int?> readMark(CachedChatId chat) => _remote.readMark(chat);

  @override
  MessageChangesSource? get changes => _remote.changes;
}
