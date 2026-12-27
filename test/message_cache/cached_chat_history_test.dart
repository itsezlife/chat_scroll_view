import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const chat = CachedChatId('chat.1');
  late FakeMessageCache cache;
  late _Source source;

  setUp(() {
    cache = FakeMessageCache();
    source = _Source()
      ..useMessageCache(cache, chat: chat, codec: const _MessageCodec());
  });
  tearDown(() => source.dispose());

  Future<void> seedCache(List<_Message> messages) => cache.write(chat, 0, 63, [
    for (final message in messages) const _MessageCodec().encode(message),
  ]);

  group('a span the cache does not hold whole', () {
    test('is fetched from the server and written to the cache', () async {
      source.server.addAll({1: _Message(1, 'a'), 5: _Message(5, 'b')});

      final fetched = await source.fetchRange(fromId: 0, toId: 63);
      await _settle();

      expect(_texts(fetched), {1: 'a', 5: 'b'});
      final span = await cache.read(chat, 0, 63);
      expect(span.complete, isTrue);
      expect(span.messages.map((m) => m.id), [1, 5]);
    });

    test('fails with the server when the server fails', () async {
      source.failure = Exception('offline');
      await cache.put(chat, [const _MessageCodec().encode(_Message(1, 'a'))]);

      await expectLater(
        source.fetchRange(fromId: 0, toId: 63),
        throwsException,
      );
    });

    test('leaves the outbox\'s provisional rows out of the cache', () async {
      source
        ..server.addAll({1: _Message(1, 'a'), 2: _Message(2, 'mine')})
        ..identityOf = (message) =>
            (message as _Message).text == 'mine' ? 'client-2' : null;

      final fetched = await source.fetchRange(fromId: 0, toId: 63);
      await _settle();

      expect(fetched, hasLength(2));
      expect((await cache.read(chat, 0, 63)).messages.map((m) => m.id), [1]);
    });
  });

  group('a read beside the viewport\'s', () {
    test('has the span only when the cache holds it whole, and asks the '
        'server nothing', () async {
      expect(await source.cachedSpan(0, 63), isNull);
      await seedCache([_Message(1, 'cached')]);

      expect(_texts((await source.cachedSpan(0, 63))!), {1: 'cached'});
      expect(await source.cachedSpan(0, 64), isNull);
      expect(source.serverCalls, 0);
    });

    test('hands the server\'s answer to the cache, which then has the '
        'span', () async {
      await source.askSpan(
        0,
        63,
        () async => [_Message(1, 'a'), _Message(5, 'b')],
      );
      await _settle();

      expect(_texts((await source.cachedSpan(0, 63))!), {1: 'a', 5: 'b'});
    });

    test('keeps a message that arrives while the server is asked', () async {
      final gate = Completer<void>();
      final asked = source.askSpan(0, 63, () async {
        await gate.future;
        return [_Message(1, 'a')];
      });
      await cache.put(chat, [const _MessageCodec().encode(_Message(5, 'b'))]);
      source.applyUpdates(
        SyncChatChanges(chat, upserted: const {5}, newestId: 5),
      );
      gate.complete();

      expect(_texts(await asked), {1: 'a', 5: 'b'});
      await _settle();
      expect(_texts((await source.cachedSpan(0, 63))!), {1: 'a', 5: 'b'});
    });
  });

  group('a span the cache holds whole', () {
    test('is answered from the cache before the server answers', () async {
      await seedCache([_Message(1, 'cached')]);
      source.server[1] = _Message(1, 'cached');
      final gate = source.gate = Completer<void>();

      final fetched = await source.fetchRange(fromId: 0, toId: 63);

      expect(_texts(fetched), {1: 'cached'});
      expect(source.serverCalls, 1, reason: 'the refresh is on its way');
      gate.complete();
      await _settle();
      expect(cache.writeCount, 1, reason: 'an unchanged span is not written');
    });

    test('is answered offline, and the failed refresh is reported', () async {
      final events = RecordingDiagnostics.install();
      await seedCache([_Message(1, 'cached')]);
      source.failure = Exception('offline');

      final fetched = await source.fetchRange(fromId: 0, toId: 63);
      await _settle();

      expect(_texts(fetched), {1: 'cached'});
      expect(events.whereOp(CachedChatHistoryOp.refreshFailed), hasLength(1));
    });

    test('a refresh that finds the server changed rewrites the cache and '
        'refetches the loaded chunks from it once', () async {
      await seedCache([_Message(1, 'old'), _Message(2, 'gone')]);
      source
        ..server[1] = _Message(1, 'edited', edits: 1)
        ..server[3] = _Message(3, 'new')
        // The viewport holds what the cache served.
        ..upsertMessages([_Message(1, 'old'), _Message(2, 'gone')]);
      var stale = 0;
      source.addDataListener(() => stale++);

      await source.fetchRange(fromId: 0, toId: 63);
      await _settle();

      expect(source.getMessage(2), isNull, reason: 'the server has it no more');
      expect(
        stale,
        2,
        reason: 'the row removed, the loaded chunk marked stale',
      );
      final refetched = await source.fetchRange(fromId: 0, toId: 63);
      await _settle();
      expect(_texts(refetched), {1: 'edited', 3: 'new'});
      expect(source.serverCalls, 1, reason: 'the refetch is the refresh');
    });

    test('a refresh that finds a row gone leaves an end the server moved '
        'meanwhile, its row not loaded yet', () async {
      await seedCache([_Message(1, 'a'), _Message(2, 'gone')]);
      source
        ..server[1] = _Message(1, 'a')
        ..upsertMessages([_Message(1, 'a'), _Message(2, 'gone')])
        ..seedBoundaries(
          oldestKnownId: 1,
          newestKnownId: 9,
          reachedOldest: true,
          reachedNewest: true,
        );
      // The chunk was loaded when the chat ended at 2.
      source.chunkAt(0)!.markAbsentSlot(9);

      await source.fetchRange(fromId: 0, toId: 63);
      await _settle();

      expect(source.getMessage(2), isNull);
      expect(source.newestKnownId, 9);
    });

    test('an undecodable message is fetched from the server again', () async {
      await cache.write(chat, 0, 63, [
        CachedMessage(
          id: 1,
          sender: 's',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
          body: '{"v":99}',
        ),
      ]);
      source.server[1] = _Message(1, 'fresh');

      final fetched = await source.fetchRange(fromId: 0, toId: 63);

      expect(_texts(fetched), {1: 'fresh'});
    });

    test('a cache that cannot be read sends the fetch to the server', () async {
      final events = RecordingDiagnostics.install();
      await seedCache([_Message(1, 'cached')]);
      source.server[1] = _Message(1, 'server');
      cache.failure = Exception('disk');

      final fetched = await source.fetchRange(fromId: 0, toId: 63);

      expect(_texts(fetched), {1: 'server'});
      expect(events.whereOp(CachedChatHistoryOp.cacheFailed), isNotEmpty);
    });
  });

  group('a catch-up of the chat', () {
    // The window: the cache's span shown (rows 1–3 of chunk 0), and a
    // second chunk loaded (row 70), as the viewport holds them.
    setUp(() async {
      await seedCache([_Message(1, 'a'), _Message(2, 'b'), _Message(3, 'c')]);
      await cache.write(chat, 64, 127, [
        const _MessageCodec().encode(_Message(70, 'far')),
      ]);
      source
        ..upsertMessages([
          _Message(1, 'a'),
          _Message(2, 'b'),
          _Message(3, 'c'),
          _Message(70, 'far'),
        ])
        ..seedBoundaries(
          oldestKnownId: 1,
          newestKnownId: 70,
          reachedOldest: true,
          reachedNewest: true,
        );
    });

    // What each outcome does to the loaded window.
    final table = <({String name, CatchUpOutcome outcome, int stale})>[
      (
        name: 'applied',
        outcome: const CatchUpOutcome.applied(upserted: {1}, deleted: {2}),
        stale: 2,
      ),
      (name: 'up to date', outcome: CatchUpOutcome.upToDate, stale: 0),
      (name: 'too far', outcome: CatchUpOutcome.tooFar, stale: 1),
      (name: 'unreachable', outcome: CatchUpOutcome.unreachable, stale: 0),
      (name: 'failed', outcome: CatchUpOutcome.failed(Exception()), stale: 0),
    ];
    for (final entry in table) {
      test('${entry.name}: ${entry.stale} notification', () async {
        var stale = 0;
        source
          ..addDataListener(() => stale++)
          ..applyCatchUp(entry.outcome);

        expect(stale, entry.stale);
      });
    }

    test('applied: only the chunks it touched are refetched, from the cache '
        'with no refresh', () async {
      // The catch-up wrote the changes before telling the chat.
      await cache.put(chat, [
        const _MessageCodec().encode(_Message(1, 'edited', edits: 1)),
      ]);
      await cache.delete(chat, [2]);

      source.applyCatchUp(
        const CatchUpOutcome.applied(upserted: {1}, deleted: {2}),
      );
      final refetched = await source.fetchRange(fromId: 0, toId: 63);
      await _settle();

      expect(_texts(refetched), {1: 'edited', 3: 'c'});
      expect(source.serverCalls, 0);
    });

    test(
      'applied: a message newer than the newest known moves the tail',
      () async {
        await cache.put(chat, [
          const _MessageCodec().encode(_Message(72, 'new')),
        ]);

        source.applyCatchUp(
          const CatchUpOutcome.applied(upserted: {72}, deleted: {}),
        );

        expect(source.newestKnownId, 72);
      },
    );

    test('too far: every loaded span is served again and refreshed', () async {
      source
        ..server.addAll({1: _Message(1, 'a'), 3: _Message(3, 'c')})
        ..applyCatchUp(CatchUpOutcome.tooFar);

      final served = await source.fetchRange(fromId: 0, toId: 63);
      await _settle();

      expect(_texts(served), {1: 'a', 2: 'b', 3: 'c'}, reason: 'rows kept');
      expect(source.serverCalls, 1, reason: 'revalidated as it is shown');
      expect((await cache.read(chat, 2, 2)).messages, isEmpty);
    });

    test('followCatchUp hears the chat\'s outcomes until dispose', () async {
      final server = _Changes();
      final catchUp = MessageCatchUp(cache: cache, server: server);
      source.followCatchUp(catchUp);
      var stale = 0;
      source.addDataListener(() => stale++);

      await catchUp.run([chat]);
      expect(stale, 1);

      source.dispose();
      source = _Source()
        ..useMessageCache(cache, chat: chat, codec: const _MessageCodec());
      await catchUp.run([chat]);
    });
  });

  group('a committed write of account sync', () {
    // The window as the catch-up group's: rows 1–3 of chunk 0 and row 70,
    // the chat's end known at 70.
    setUp(() async {
      await seedCache([_Message(1, 'a'), _Message(2, 'b'), _Message(3, 'c')]);
      source
        ..upsertMessages([
          _Message(1, 'a'),
          _Message(2, 'b'),
          _Message(3, 'c'),
          _Message(70, 'far'),
        ])
        ..seedBoundaries(
          oldestKnownId: 1,
          newestKnownId: 70,
          reachedOldest: true,
          reachedNewest: true,
        );
    });

    // What each change does to the loaded window: the notifications it
    // makes and where the chat's end is after it.
    final table =
        <({String name, SyncChatChanges changes, int stale, int newest})>[
          (
            name: 'a new message moves the end, its loaded chunk refetched',
            changes: SyncChatChanges(chat, upserted: const {71}, newestId: 71),
            stale: 1,
            newest: 71,
          ),
          (
            name: 'an edit of a loaded row refetches it',
            changes: SyncChatChanges(chat, upserted: const {1}),
            stale: 1,
            newest: 70,
          ),
          (
            name: 'a delete of a loaded row removes it',
            changes: SyncChatChanges(chat, deleted: const {2}),
            stale: 1,
            newest: 70,
          ),
          (
            name: 'reactions of a loaded row refetch it',
            changes: SyncChatChanges(chat, reacted: const {1}),
            stale: 1,
            newest: 70,
          ),
          (
            name: 'reactions of a row not loaded are left',
            changes: SyncChatChanges(chat, reacted: const {40}),
            stale: 0,
            newest: 70,
          ),
          (
            name: 'an opened loaded row is refetched',
            changes: SyncChatChanges(chat, opened: const {1: null}),
            stale: 1,
            newest: 70,
          ),
          (
            name: 'an opened row not loaded is left',
            changes: SyncChatChanges(chat, opened: const {40: null}),
            stale: 0,
            newest: 70,
          ),
          (
            name: 'a change of a row not loaded is left',
            changes: SyncChatChanges(chat, upserted: const {40}),
            stale: 0,
            newest: 70,
          ),
          (
            name: 'too long serves every loaded span again',
            changes: SyncChatChanges(chat, tooLong: true),
            stale: 1,
            newest: 70,
          ),
          (
            name: 'read marks alone change nothing',
            changes: SyncChatChanges(
              chat,
              readInboxMaxId: 70,
              stillUnread: 0,
              readOutboxMaxId: 3,
            ),
            stale: 0,
            newest: 70,
          ),
          (
            name: 'another chat\'s changes are not this chat\'s',
            changes: SyncChatChanges(
              const CachedChatId('chat.2'),
              upserted: const {1},
              newestId: 90,
            ),
            stale: 0,
            newest: 70,
          ),
        ];
    for (final row in table) {
      test('${row.name}: ${row.stale} notification, end ${row.newest}', () {
        var stale = 0;
        source
          ..addDataListener(() => stale++)
          ..applyUpdates(row.changes);

        expect(stale, row.stale);
        expect(source.newestKnownId, row.newest);
      });
    }

    test('a new message shows in a loaded chunk whose places past the end '
        'were answered empty', () async {
      await cache.write(chat, 0, 191, [
        const _MessageCodec().encode(_Message(1, 'a')),
        const _MessageCodec().encode(_Message(70, 'far')),
      ]);
      // As the viewport asks: the whole chunk, ids 71 to 127 marked absent.
      source
        ..server.addAll({1: _Message(1, 'a'), 70: _Message(70, 'far')})
        ..invalidate()
        ..requestChunks(1, 1);
      await _settle();
      await cache.put(chat, [
        const _MessageCodec().encode(_Message(71, 'new')),
      ]);

      source
        ..applyUpdates(
          SyncChatChanges(chat, upserted: const {71}, newestId: 71),
        )
        ..requestChunks(1, 1);
      await _settle();

      expect((source.getMessage(71) as _Message?)?.text, 'new');
    });

    test('the first message of an empty chat is its both ends', () {
      source
        ..seedBoundaries(
          oldestKnownId: null,
          newestKnownId: null,
          reachedOldest: true,
          reachedNewest: true,
        )
        ..applyUpdates(
          SyncChatChanges(chat, upserted: const {71, 72}, newestId: 72),
        );
      expect((source.oldestKnownId, source.newestKnownId), (71, 72));
    });

    test('a deleted row leaves the chat, and the end stays when it was not '
        'the last', () {
      source.applyUpdates(
        SyncChatChanges(
          chat,
          upserted: const {90},
          newestId: 90,
          deleted: const {70},
        ),
      );
      expect(source.getMessage(70), isNull);
      expect(source.newestKnownId, 90);
    });

    test('too long refreshes a span a change had made fresh', () async {
      source
        ..applyUpdates(SyncChatChanges(chat, upserted: const {1}))
        ..applyUpdates(SyncChatChanges(chat, tooLong: true));
      await source.fetchRange(fromId: 0, toId: 63);
      await _settle();
      expect(source.serverCalls, 1);
    });

    for (final cached in [true, false]) {
      test('a message that arrives while the server answers is kept, the span '
          '${cached ? 'refreshed' : 'fetched'}', () async {
        if (!cached) await cache.clear();
        source.server.addAll({1: _Message(1, 'a'), 2: _Message(2, 'edited')});
        final gate = source.gate = Completer<void>();
        final fetched = source.fetchRange(fromId: 0, toId: 63);
        await _settle();

        await cache.put(chat, [
          const _MessageCodec().encode(_Message(4, 'meanwhile')),
        ]);
        source.applyUpdates(
          SyncChatChanges(chat, upserted: const {4}, newestId: 4),
        );
        gate.complete();
        await fetched;
        await _settle();

        final after = await source.fetchRange(fromId: 0, toId: 63);
        expect(_texts(after), {1: 'a', 2: 'edited', 4: 'meanwhile'});
      });
    }

    test('an end not known yet is not moved', () {
      source.seedBoundaries(reachedNewest: false);

      source.applyUpdates(
        SyncChatChanges(chat, upserted: const {71}, newestId: 71),
      );

      expect(source.newestKnownId, 70);
    });

    test('an edit is refetched from the cache, with no refresh', () async {
      await cache.put(chat, [
        const _MessageCodec().encode(_Message(1, 'edited', edits: 1)),
      ]);

      source.applyUpdates(SyncChatChanges(chat, upserted: const {1}));
      final refetched = await source.fetchRange(fromId: 0, toId: 63);
      await _settle();

      expect(_texts(refetched), {1: 'edited', 2: 'b', 3: 'c'});
      expect(source.serverCalls, 0);
    });

    test('changed reactions are refetched from the cache, with no '
        'refresh', () async {
      await cache.put(chat, [
        const _MessageCodec().encode(_Message(1, 'with a chip')),
      ]);

      source.applyUpdates(SyncChatChanges(chat, reacted: const {1}));
      final refetched = await source.fetchRange(fromId: 0, toId: 63);
      await _settle();

      expect(_texts(refetched), {1: 'with a chip', 2: 'b', 3: 'c'});
      expect(source.serverCalls, 0);
    });

    test('a row the outbox holds is left to the outbox', () {
      var stale = 0;
      source.identityOf = (message) => message.id == 3 ? 'client-3' : null;
      source
        ..addDataListener(() => stale++)
        ..applyUpdates(SyncChatChanges(chat, upserted: const {3}));

      expect(stale, 0);
    });

    test('followSync hears the engine\'s writes of the chat until '
        'dispose', () async {
      final server = FakeSyncSource()
        ..putChat(ChatSummary(chat: chat, title: 't'));
      final store = FakeSyncStore(messages: cache);
      final engine = SyncEngine(source: server, store: store)..launched();
      addTearDown(engine.dispose);
      await _settle();
      source.followSync(engine);

      server.append([
        SyncUpdate.newMessage(
          chat,
          const _MessageCodec().encode(_Message(71, 'new')),
          preview: MessagePreview.text('new'),
        ),
      ]);
      await _settle();
      expect(source.newestKnownId, 71);

      source.dispose();
      source = _Source()
        ..useMessageCache(cache, chat: chat, codec: const _MessageCodec());
      server.append([
        SyncUpdate.newMessage(
          chat,
          const _MessageCodec().encode(_Message(72, 'newer')),
          preview: MessagePreview.text('newer'),
        ),
      ]);
      await _settle();
    });
  });

  group('rows the chat changes itself', () {
    test(
      'a confirmed insert or update is written, a removal tombstoned',
      () async {
        await seedCache([_Message(1, 'a'), _Message(2, 'b')]);
        source
          ..upsertMessages([_Message(1, 'a'), _Message(2, 'b')])
          ..seedBoundaries(oldestKnownId: 1, newestKnownId: 2)
          ..insertMessage(_Message(3, 'sent'))
          ..updateMessage(_Message(1, 'edited', edits: 1))
          ..removeMessages([2]);
        await _settle();

        final span = await cache.read(chat, 0, 63);
        expect(
          {
            for (final m in span.messages)
              m.id: (const _MessageCodec().decode(m) as _Message).text,
          },
          {1: 'edited', 3: 'sent'},
        );
        expect(span.complete, isTrue);
      },
    );

    test('a provisional row is not written', () async {
      source
        ..identityOf = ((message) => 'client')
        ..insertMessage(_Message(3, 'on its way'));
      await _settle();

      expect((await cache.read(chat, 0, 63)).messages, isEmpty);
    });

    test('a row showing an unconfirmed change (a pending edit) is not '
        'written: the cache keeps the server\'s version until the host '
        'hands the confirmed row over', () async {
      await seedCache([_Message(1, 'a')]);
      var pending = true;
      source
        ..showsUnconfirmed = ((message) => pending && message.id == 1)
        ..upsertMessages([_Message(1, 'a')])
        ..seedBoundaries(oldestKnownId: 1, newestKnownId: 1)
        ..updateMessage(_Message(1, 'edited', edits: 1));
      await _settle();
      Future<String> cachedText() async {
        final row = (await cache.read(chat, 0, 63)).messages.single;
        return (const _MessageCodec().decode(row) as _Message).text;
      }

      expect(await cachedText(), 'a');

      pending = false;
      source.rememberMessages([source.getMessage(1)!]);
      await _settle();
      expect(await cachedText(), 'edited');
    });

    test('rememberMessages writes rows the source upserts silently', () async {
      source.rememberMessages([_Message(7, 'live')]);
      await _settle();

      expect((await cache.read(chat, 0, 63)).messages.map((m) => m.id), [7]);
    });
  });

  group('a change while the server answers a span not cached', () {
    // The server's answer for chunk 0, held until the change is made.
    Future<Map<int, String>> answered(FutureOr<void> Function() change) async {
      final gate = source.gate = Completer<void>();
      final fetched = source.fetchRange(fromId: 0, toId: 63);
      await _settle();
      await change();
      gate.complete();
      final rows = _texts(await fetched);
      await _settle();
      return rows;
    }

    Future<Set<int>> cachedIds() async => {
      for (final row in (await cache.read(chat, 0, 63)).messages) row.id,
    };

    setUp(() {
      source
        ..server.addAll({1: _Message(1, 'a'), 2: _Message(2, 'b')})
        ..seedBoundaries(
          oldestKnownId: 1,
          newestKnownId: 2,
          reachedOldest: true,
          reachedNewest: true,
        );
    });

    test('of a row the cache does not hold leaves the answer\'s', () async {
      final rows = await answered(
        () => source.applyUpdates(SyncChatChanges(chat, reacted: const {2})),
      );

      expect(rows, {1: 'a', 2: 'b'});
      expect(await cachedIds(), {1, 2});
    });

    test('that opens a row\'s media keeps it opened', () async {
      final rows = await answered(() async {
        await cache.put(chat, [
          const _MessageCodec().encode(_Message(1, 'a', isOpened: true)),
        ]);
        source.applyUpdates(SyncChatChanges(chat, opened: const {1: null}));
      });

      expect(rows, {1: 'a', 2: 'b'});
      expect(
        {
          for (final row in (await cache.read(chat, 0, 63)).messages)
            row.id: row.contentOpened,
        },
        {1: true, 2: false},
      );
    });

    test('whose write to the cache fails leaves the answer\'s', () async {
      final rows = await answered(() async {
        cache.failure = Exception('disk');
        source.rememberMessages([_Message(2, 'edited', edits: 1)]);
        await _settle();
        cache.failure = null;
      });

      expect(rows, {1: 'a', 2: 'b'});
      expect(await cachedIds(), {1, 2});
    });

    test('that cannot be read back leaves the answer\'s, and the span is not '
        'taken for whole', () async {
      await cache.put(chat, [const _MessageCodec().encode(_Message(4, 'new'))]);
      final rows = await answered(() {
        source.applyUpdates(
          SyncChatChanges(chat, upserted: const {2, 4}, newestId: 4),
        );
        cache.failure = Exception('disk');
      });
      cache.failure = null;

      expect(rows, {1: 'a', 2: 'b'});
      expect(await cachedIds(), {4});
      expect(cache.completeSpansOf(chat), isEmpty);
    });

    test('that does not decode leaves the answer\'s, and keeps the row it '
        'does not have', () async {
      final rows = await answered(() async {
        await cache.put(chat, [
          for (final id in [2, 4])
            CachedMessage(
              id: id,
              sender: 's',
              createdAt: DateTime.utc(2026),
              updatedAt: DateTime.utc(2026),
              body: '{"v":99}',
            ),
        ]);
        source.applyUpdates(
          SyncChatChanges(chat, upserted: const {2, 4}, newestId: 4),
        );
      });

      expect(rows, {1: 'a', 2: 'b'});
      expect(await cachedIds(), {2, 4});
      expect(cache.completeSpansOf(chat), isEmpty);
    });

    test('that deletes a row of the chat\'s own keeps it deleted', () async {
      final rows = await answered(() => source.removeMessages([2]));

      expect(rows, {1: 'a'});
      expect(await cachedIds(), {1});
    });

    test('that deletes a loaded row keeps it deleted', () async {
      source.upsertMessages([_Message(2, 'b')]);
      final rows = await answered(() => source.removeMessages([2]));

      expect(rows, {1: 'a'});
      expect(await cachedIds(), {1});
    });

    test('and one more as the answer is written is found again', () async {
      final slow = _SlowWrites(cache);
      final late = _Source()
        ..useMessageCache(slow, chat: chat, codec: const _MessageCodec())
        ..server.addAll({1: _Message(1, 'a'), 2: _Message(2, 'b')})
        ..seedBoundaries(
          oldestKnownId: 1,
          newestKnownId: 2,
          reachedOldest: true,
          reachedNewest: true,
        );
      addTearDown(late.dispose);
      late.requestChunks(0, 0);
      await _settle();
      expect(slow.waiting, isNotNull, reason: 'the answer is being written');

      // Committed after the rows were gathered and before they are written.
      await cache.put(chat, [const _MessageCodec().encode(_Message(3, 'c'))]);
      late.applyUpdates(
        SyncChatChanges(chat, upserted: const {3}, newestId: 3),
      );
      late.server[3] = _Message(3, 'c');
      slow.waiting!.complete();
      for (var i = 0; i < 4; i++) {
        await _settle();
        slow.passes = true;
        late.requestChunks(0, 0);
      }

      expect((late.getMessage(3) as _Message?)?.text, 'c');
      expect(await cachedIds(), {1, 2, 3});
    });
  });

  group('bounds', () {
    test('are kept as they change and restored into another source', () async {
      source.seedBoundaries(
        oldestKnownId: 1,
        newestKnownId: 90,
        reachedOldest: true,
        reachedNewest: true,
      );
      await _settle();

      final restored = _Source()
        ..useMessageCache(cache, chat: chat, codec: const _MessageCodec());
      addTearDown(restored.dispose);

      expect(await restored.restoreBoundsFromCache(), isTrue);
      expect(restored.oldestKnownId, 1);
      expect(restored.newestKnownId, 90);
      expect(restored.reachedOldest, isTrue);
    });

    test('a chat with none restores nothing', () async {
      expect(await source.restoreBoundsFromCache(), isFalse);
      expect(source.newestKnownId, isNull);
    });
  });

  test(
    'cachedMessages reads any span the cache holds, complete or not',
    () async {
      await cache.put(chat, [
        const _MessageCodec().encode(_Message(4, 'a')),
        const _MessageCodec().encode(_Message(70, 'b')),
      ]);

      expect(_texts(await source.cachedMessages(0, 80)), {4: 'a', 70: 'b'});
    },
  );

  test('without a cache every fetch goes to the server', () async {
    final plain = _Source();
    addTearDown(plain.dispose);
    plain.server[1] = _Message(1, 'a');

    expect(_texts(await plain.fetchRange(fromId: 0, toId: 63)), {1: 'a'});
    expect(await plain.cachedMessages(0, 63), isEmpty);
  });
}

Map<int, String> _texts(List<IChatMessage> messages) => {
  for (final message in messages) message.id: (message as _Message).text,
};

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

final class _Message implements IChatMessage {
  _Message(this.id, this.text, {int edits = 0, this.isOpened = false})
    : createdAt = DateTime.utc(2026, 1, 1, 0, 0, id),
      updatedAt = DateTime.utc(2026, 1, 1, 0, 0, id + edits);

  _Message._(
    this.id,
    this.text,
    this.createdAt,
    this.updatedAt, {
    required this.isOpened,
  });

  @override
  final int id;

  final String text;

  final bool isOpened;

  @override
  String get sender => 'user$id';

  @override
  final DateTime createdAt;

  @override
  final DateTime updatedAt;
}

final class _MessageCodec extends Codec<IChatMessage, CachedMessage> {
  const _MessageCodec();

  @override
  Converter<IChatMessage, CachedMessage> get encoder => const _Encoder();

  @override
  Converter<CachedMessage, IChatMessage> get decoder => const _Decoder();
}

final class _Encoder extends Converter<IChatMessage, CachedMessage> {
  const _Encoder();

  @override
  CachedMessage convert(IChatMessage input) => CachedMessage(
    id: input.id,
    sender: input.sender,
    createdAt: input.createdAt,
    updatedAt: input.updatedAt,
    body: jsonEncode({'v': 1, 'text': (input as _Message).text}),
    contentOpened: input.isOpened,
  );
}

final class _Decoder extends Converter<CachedMessage, IChatMessage> {
  const _Decoder();

  @override
  _Message convert(CachedMessage input) => switch (jsonDecode(input.body)) {
    {'v': 1, 'text': final String text} => _Message._(
      input.id,
      text,
      input.createdAt,
      input.updatedAt,
      isOpened: input.contentOpened,
    ),
    _ => throw const FormatException('Unknown message body'),
  };
}

final class _Source extends ChatDataSource with CachedChatHistory {
  final server = <int, _Message>{};
  int serverCalls = 0;
  Completer<void>? gate;
  Exception? failure;

  @override
  Future<List<IChatMessage>> fetchFromServer({
    required int fromId,
    required int toId,
  }) async {
    serverCalls++;
    if (gate case final gate?) await gate.future;
    if (failure case final failure?) throw failure;
    final ids = server.keys.where((id) => id >= fromId && id <= toId).toList()
      ..sort();
    return [for (final id in ids) server[id]!];
  }
}

/// A cache whose span writes wait for [waiting] until [passes].
final class _SlowWrites implements MessageCache {
  _SlowWrites(this._cache);

  final MessageCache _cache;
  Completer<void>? waiting;
  bool passes = false;

  @override
  Future<void> write(
    CachedChatId chat,
    int fromId,
    int toId,
    List<CachedMessage> messages,
  ) async {
    if (!passes) await (waiting = Completer<void>()).future;
    await _cache.write(chat, fromId, toId, messages);
  }

  @override
  Future<CachedSpan> read(CachedChatId chat, int fromId, int toId) =>
      _cache.read(chat, fromId, toId);

  @override
  Future<void> writeBounds(CachedChatId chat, CachedChatBounds bounds) =>
      _cache.writeBounds(chat, bounds);

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A server that answers every catch-up too far.
final class _Changes implements MessageChangesSource {
  @override
  Future<MessageChanges> changesSince(
    CachedChatId chat,
    String? cursor,
  ) async => const MessageChanges.tooFar(cursor: 'head');
}
