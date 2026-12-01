import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

void main() {
  const chat = CachedChatId('chat.1');
  const other = CachedChatId('chat.2');

  CachedMessage row(int id, [String body = 'b']) => CachedMessage(
    id: id,
    sender: 's',
    createdAt: DateTime.utc(2026, 1, 1, 0, 0, id),
    updatedAt: DateTime.utc(2026, 1, 1, 0, 0, id),
    body: '$body$id',
  );

  late FakeMessageCache cache;
  late _Server server;
  late MessageCatchUp catchUp;

  setUp(() async {
    cache = FakeMessageCache();
    await cache.write(chat, 0, 63, [row(1), row(2), row(3)]);
    await cache.writeCursor(chat, 'c0');
    server = _Server();
    catchUp = MessageCatchUp(cache: cache, server: server);
  });

  Future<List<int>> live() async => [
    for (final message in (await cache.read(chat, 0, 63)).messages) message.id,
  ];

  // One row per outcome of the policy: what the server answers → the cache,
  // the cursor, the outcome.
  final table =
      <
        ({
          String name,
          FutureOr<MessageChanges> Function() answer,
          List<int> live,
          String cursor,
          CatchUpOutcome outcome,
        })
      >[
        (
          name: 'changes',
          answer: () => MessageChanges.since([
            MessageChange.upsert(row(2, 'edited')),
            const MessageChange.delete(3),
            MessageChange.upsert(row(4)),
          ], cursor: 'c1'),
          live: [1, 2, 4],
          cursor: 'c1',
          outcome: const CatchUpOutcome.applied(upserted: {2, 4}, deleted: {3}),
        ),
        (
          name: 'no changes',
          answer: () => const MessageChanges.since([], cursor: 'c1'),
          live: [1, 2, 3],
          cursor: 'c1',
          outcome: CatchUpOutcome.upToDate,
        ),
        (
          name: 'too far',
          answer: () => const MessageChanges.tooFar(cursor: 'head'),
          live: [1, 2, 3],
          cursor: 'head',
          outcome: CatchUpOutcome.tooFar,
        ),
        (
          name: 'offline mid-catch-up',
          answer: () => throw const MessageChangesUnreachable('offline'),
          live: [1, 2, 3],
          cursor: 'c0',
          outcome: CatchUpOutcome.unreachable,
        ),
        (
          name: 'a server error',
          answer: () => throw StateError('internal_error'),
          live: [1, 2, 3],
          cursor: 'c0',
          outcome: CatchUpOutcome.failed(StateError('internal_error')),
        ),
      ];

  for (final entry in table) {
    test('${entry.name}: the cache, the cursor and the outcome', () async {
      server.answer = entry.answer;

      final outcomes = await catchUp.run([chat]);

      expect(server.asked, [(chat, 'c0')]);
      expect(await live(), entry.live);
      expect(await cache.readCursor(chat), entry.cursor);
      switch ((outcomes[chat], entry.outcome)) {
        case (CatchUpOutcome$Failed(), CatchUpOutcome$Failed()):
          break;
        case (final actual, final expected):
          expect(actual, expected);
      }
    });
  }

  test('the server is asked without a cursor for a chat that has none, and '
      'its present cursor is kept', () async {
    await cache.put(other, [row(9)]);
    server.answer = () => const MessageChanges.tooFar(cursor: 'head');

    final outcomes = await catchUp.run([other]);

    expect(server.asked, [(other, null)]);
    expect(outcomes, {other: CatchUpOutcome.tooFar});
    expect(await cache.readCursor(other), 'head');
    expect((await cache.read(other, 0, 63)).messages, [row(9)]);
  });

  test(
    'a message deleted and then sent again under its id is stored',
    () async {
      server.answer = () => MessageChanges.since([
        const MessageChange.delete(3),
        MessageChange.upsert(row(3, 'again')),
      ], cursor: 'c1');

      await catchUp.run([chat]);

      expect((await cache.read(chat, 3, 3)).messages, [row(3, 'again')]);
    },
  );

  test('offline stops the run: the chats after it are not asked', () async {
    server.answer = () => throw const MessageChangesUnreachable();

    final outcomes = await catchUp.run([chat, other]);

    expect(server.asked, [(chat, 'c0')]);
    expect(outcomes, {
      chat: CatchUpOutcome.unreachable,
      other: CatchUpOutcome.unreachable,
    });
  });

  test(
    'a cache that cannot be written fails the chat and keeps its cursor',
    () async {
      server.answer = () =>
          MessageChanges.since([MessageChange.upsert(row(5))], cursor: 'c1');
      final failing = _CursorFailingCache(cache);
      catchUp = MessageCatchUp(cache: failing, server: server);

      final outcomes = await catchUp.run([chat]);

      expect(outcomes[chat], isA<CatchUpOutcome$Failed>());
      expect(await cache.readCursor(chat), 'c0');
    },
  );

  test(
    'a follower of the chat hears its outcome after it is written',
    () async {
      server.answer = () =>
          MessageChanges.since([MessageChange.upsert(row(5))], cursor: 'c1');
      final heard = <CatchUpOutcome>[];
      final stop = catchUp.follow(chat, (outcome) async {
        heard.add(outcome);
      });
      catchUp.follow(other, (_) => fail('another chat'));

      await catchUp.run([chat]);
      stop();
      await catchUp.run([chat]);

      expect(heard, [
        const CatchUpOutcome.applied(upserted: {5}, deleted: {}),
      ]);
      expect(await live(), contains(5));
    },
  );

  test('a run asked during another waits for it', () async {
    final gate = Completer<void>();
    var calls = 0;
    server.answer = () async {
      calls++;
      if (calls == 1) await gate.future;
      return MessageChanges.since(const [], cursor: 'c$calls');
    };

    final first = catchUp.run([chat]);
    final second = catchUp.run([chat]);
    await Future<void>.delayed(Duration.zero);
    expect(calls, 1);
    gate.complete();
    await (first, second).wait;

    expect(server.asked, [(chat, 'c0'), (chat, 'c1')]);
    expect(await cache.readCursor(chat), 'c2');
  });

  test('reports each chat\'s outcome without user content', () async {
    final diagnostics = RecordingDiagnostics.install();
    server.answer = () => MessageChanges.since([
      MessageChange.upsert(row(2, 'secret')),
      const MessageChange.delete(3),
    ], cursor: 'c1');

    await catchUp.run([chat]);

    expect(diagnostics.events, [
      isChatEvent(
        op: MessageCatchUpOp.caughtUp,
        fields: {'outcome': 'applied', 'upserted': 1, 'deleted': 1},
      ),
    ]);
  });
}

final class _Server implements MessageChangesSource {
  FutureOr<MessageChanges> Function() answer = () =>
      const MessageChanges.since([], cursor: 'c');
  final asked = <(CachedChatId, String?)>[];

  @override
  Future<MessageChanges> changesSince(CachedChatId chat, String? cursor) async {
    asked.add((chat, cursor));
    return answer();
  }
}

/// [inner], except that the cursor cannot be written.
final class _CursorFailingCache implements MessageCache {
  _CursorFailingCache(this.inner);

  final MessageCache inner;

  @override
  Future<void> writeCursor(CachedChatId chat, String cursor) =>
      Future.error(StateError('disk full'));

  @override
  Future<String?> readCursor(CachedChatId chat) => inner.readCursor(chat);

  @override
  Future<void> put(CachedChatId chat, List<CachedMessage> messages) =>
      inner.put(chat, messages);

  @override
  Future<void> delete(CachedChatId chat, Iterable<int> ids) =>
      inner.delete(chat, ids);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
