/// The backend's account sync source: the sync source contract over an
/// in-memory backend, the session's sign-in and join, failures, unknown
/// kinds and the live feed's drops and returns.
///
/// **Seam:** `SyncSource$Supabase` over `BackendServer$Fake` (a
/// `BackendTransport` answering as the SQL functions do), observed through
/// `SyncSource`; no network.
library;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_request_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/sync_source_supabase.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/backend_server_fake.dart';

(BackendServer$Fake, SyncSource$Supabase, FakeKeyValueStore) _source({
  BackendServer$Fake? server,
  FakeKeyValueStore? store,
}) {
  final backend = server ?? BackendServer$Fake();
  final kept = store ?? FakeKeyValueStore();
  final source = SyncSource$Supabase(
    client: backend.client,
    session: BackendSession(client: backend.client, store: kept),
    resubscribeAfter: const Duration(milliseconds: 10),
    describe: BundledPacks.describe,
  );
  return (backend, source, kept);
}

void main() {
  SyncSourceContract.run(() {
    final (server, source, _) = _source();
    return SyncSourceHarness(
      source: source,
      // Realtime delivers only what is written once a feed is subscribed,
      // which takes the session's join first: the change waits for it.
      change: () async {
        await pumpEventQueue();
        server.send(1);
      },
      unknownChat: const CachedChatId('backend.999'),
      close: source.dispose,
    );
  }, liveWait: const Duration(seconds: 2));

  group('session', () {
    test('signs in anonymously and joins as the demo user once', () async {
      final (server, source, store) = _source();

      await source.state();
      await source.state();

      expect(server.signIns, 1);
      expect(server.me, 1);
      expect(
        [
          for (final (name, _) in server.calls) name,
        ].where((name) => name == 'join_demo'),
        hasLength(1),
      );
      expect(await store.read('backend_session', 'user_id'), isNotNull);
    });

    test(
      'a later launch still signed in asks nothing to know its user',
      () async {
        final server = BackendServer$Fake();
        final store = FakeKeyValueStore();
        await BackendSession(client: server.client, store: store).userId();
        server.calls.clear();

        final again = BackendSession(client: server.client, store: store);
        final id = await again.userId();

        expect(id, 1);
        expect(server.calls, isEmpty);
      },
    );

    test('joins as a new guest when the demo user is taken', () async {
      final server = BackendServer$Fake()..taken.add(1);

      final id = await BackendSession(
        client: server.client,
        store: FakeKeyValueStore(),
      ).userId();

      expect(id, greaterThanOrEqualTo(1000));
    });
  });

  group('failures', () {
    test('a server not reached is SyncUnreachable', () async {
      final (server, source, _) = _source();
      server.reachable = false;

      await expectLater(source.state(), throwsA(isA<SyncUnreachable>()));
      await expectLater(
        source.difference(SyncState(pts: 0, date: DateTime.utc(2026))),
        throwsA(isA<SyncUnreachable>()),
      );
    });

    test('a refusal goes up as it is', () async {
      final (server, source, _) = _source();
      server.refuse['get_difference'] = 'malformed_frame';

      await expectLater(
        source.difference(SyncState(pts: 0, date: DateTime.utc(2026))),
        throwsA(
          isA<BackendFailure$Refused>().having(
            (r) => r.slug,
            'slug',
            'malformed_frame',
          ),
        ),
      );
    });

    test('an answer missing a field is refused, not defaulted', () async {
      final (server, source, _) = _source();
      server.answers['get_difference'] = {
        'updates': <Object?>[],
        'state': {'pts': 1},
        'slice': false,
        'too_long': false,
      };

      await expectLater(
        source.difference(SyncState(pts: 0, date: DateTime.utc(2026))),
        throwsA(isNot(isA<SyncUnreachable>())),
      );
    });

    test('a log purged past the cursor answers too long', () async {
      final (server, source, _) = _source();
      final from = await source.state();
      server
        ..send(1)
        ..purge(1);

      expect(await source.difference(from), isA<Difference$TooLong>());
    });
  });

  test('a kind this build does not know still moves the cursor', () async {
    final (server, source, _) = _source();
    final from = await source.state();
    server.appendUnknown(1);

    final answer = await source.difference(from);

    expect(answer, isA<Difference$Complete>());
    expect((answer as Difference$Complete).updates, [
      const SyncUpdate.unknown('future_kind'),
    ]);
    expect(answer.state.pts, from.pts + 1);
  });

  group('live feed', () {
    test('a drop and the return is a resubscribe; the first is not', () async {
      final (server, source, _) = _source();
      var resubscribes = 0;
      final stop = source.listen(
        onBatch: (_) {},
        onResubscribed: () => resubscribes++,
      );
      addTearDown(stop);
      await pumpEventQueue();
      expect(source.live.value, isTrue);
      expect(resubscribes, 0);

      server.dropFeed();
      expect(source.live.value, isFalse);
      server.restoreFeed();

      expect(resubscribes, 1);
      expect(source.live.value, isTrue);
    });

    test(
      'waits for the session, and its late subscribe is a resubscribe',
      () async {
        final (server, source, _) = _source();
        server.reachable = false;
        var resubscribes = 0;
        final batches = <UpdateBatch>[];
        final stop = source.listen(
          onBatch: batches.add,
          onResubscribed: () => resubscribes++,
        );
        addTearDown(stop);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(server.followers, 0);

        server.reachable = true;
        await Future<void>.delayed(const Duration(milliseconds: 30));
        server.send(1);

        expect(server.followers, 1);
        expect(resubscribes, 1);
        expect(batches.single.updates.single, isA<SyncUpdate$NewMessage>());
      },
    );

    test('a row that does not decode is dropped, the feed goes on', () async {
      final (server, source, _) = _source();
      final batches = <UpdateBatch>[];
      final stop = source.listen(onBatch: batches.add, onResubscribed: () {});
      addTearDown(stop);
      await pumpEventQueue();

      server
        ..deliverRaw(1, {'pts': 1, 'kind': 'new_message'})
        ..send(1);

      expect(batches, hasLength(1));
      expect(batches.single.pts, 1);
    });

    test('stopping it leaves no follower and the link down', () async {
      final (server, source, _) = _source();
      final stop = source.listen(onBatch: (_) {}, onResubscribed: () {});
      await pumpEventQueue();

      stop();

      expect(server.followers, 0);
      expect(source.live.value, isFalse);
    });
  });

  test('pages ask by the server\'s token', () async {
    final (server, source, _) = _source();

    final first = await source.chats(limit: 2);
    final second = await source.chats(limit: 2, after: first.next);

    expect(first.chats, hasLength(2));
    expect(second.chats, hasLength(1));
    expect(second.next, isNull);
    expect(server.calls.last.$2['page_token'], first.next?.value);
  });

  test('the filters are the RPC get_chat_filters\'s', () async {
    final (server, source, _) = _source();
    await source.state();
    server.filters[server.me!] = [
      BackendRequestAdapter.filterOf(
        ChatFilter(
          id: const ChatFilterId(2),
          title: 'Bots',
          kinds: ChatFilterKinds.bots,
          pinned: const [CachedChatId('backend.3')],
        ),
      ).toJson(),
    ];

    final filters = await source.filters();

    expect(server.calls.last.$1, 'get_chat_filters');
    expect(filters.ids, [const ChatFilterId(2)]);
    expect(filters.all.single.kinds, ChatFilterKinds.bots);
    expect(filters.all.single.pinned, [const CachedChatId('backend.3')]);
  });

  test('summaries by id ask only for backend chats', () async {
    final (server, source, _) = _source();

    final summaries = await source.chatsById(const [
      CachedChatId('backend.2'),
      CachedChatId('design-review'),
    ]);

    expect(
      [for (final s in summaries) s.chat],
      [const CachedChatId('backend.2')],
    );
    expect(server.calls.last.$2['chat_ids'], [2]);
  });

  test('stays silent after it is stopped', () async {
    final (server, source, _) = _source();
    final batches = <UpdateBatch>[];
    final stop = source.listen(onBatch: batches.add, onResubscribed: () {});
    await pumpEventQueue();
    stop();

    server.send(1);
    await pumpEventQueue();

    expect(batches, isEmpty);
  });
}
