/// `SyncSource$Feed`: account sync over a server that keeps no update log.
///
/// The seam's contract (`SyncSourceContract`) as it holds here:
///
/// | The feed | The contract |
/// | --- | --- |
/// | followed, as the engine follows it before its first request | holds, all nine cases |
/// | not followed | the difference from the present state is too long, not empty; a change moves nothing and is in no difference |
///
/// **Seam:** the source over `AccountFeed$Fake`, the in-process server's face
/// without a log, and over a scripted `AccountFeed` where the order of an
/// event and an answer matters; the real `SyncEngine` where what counts is
/// what the device ends up with.
library;

import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/feed/account_feed.dart';
import 'package:chat_scroll_view_example/src/backend/feed/sync_source_feed.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/feed_account_rig.dart';

void main() {
  group('followed,', () {
    SyncSourceContract.run(() async {
      final server = await FeedServerRig.start();
      final source = server.sourceFor(FakeSyncStore());
      addTearDown(source.listen(onBatch: (_) {}, onResubscribed: () {}));
      return SyncSourceHarness(
        source: source,
        change: () async => server.post(0, 'hello'),
        unknownChat: const CachedChatId('nobody'),
      );
    }, liveWait: const Duration(milliseconds: 200));
  });

  test('the feed tells a message sent without sound, what was opened, and '
      'that an edited message was', () async {
    final server = await FeedServerRig.start();
    final chat = FeedServerRig.id(0);
    final told = <SyncUpdate>[];
    addTearDown(
      server.feed.follow(onEvent: told.add, onLink: ({required up}) {}),
    );

    server.log
      ..postPeer(chat, body: 'hush', silent: true)
      ..postPeer(chat, body: 'aloud');
    server.server
      ..openContent(chat, [0])
      ..editMessage(chat, 0, body: 'edited');

    final openedAt = server.server
        .marksOf(ChatId.ofAccount(chat), 0)
        .contentOpenedAt;
    expect(openedAt, isNotNull);
    expect(
      [
        for (final update in told)
          switch (update) {
            SyncUpdate$NewMessage(:final message, :final silent) => (
              message.id,
              silent: silent,
            ),
            SyncUpdate$EditMessage(:final message) => (
              message.id,
              opened: message.contentOpened,
            ),
            _ => update,
          },
      ],
      [
        (0, silent: true),
        (1, silent: false),
        SyncUpdate.contentOpened(chat, const [0], at: openedAt),
        (0, opened: true),
      ],
    );
  });

  group('not followed,', () {
    test('it cannot say that nothing changed, nor what did', () async {
      final server = await FeedServerRig.start();
      final source = server.sourceFor(FakeSyncStore());
      final before = await source.state();
      expect(await source.difference(before), isA<Difference$TooLong>());

      final here = await source.state();
      server.post(0, 'hello');
      expect((await source.state()).pts, here.pts);
      expect(await source.difference(here), isA<Difference$TooLong>());
    });
  });

  group('the difference', () {
    late _Feed feed;
    late SyncSource$Feed source;
    late List<UpdateBatch> batches;
    late int returns;
    late void Function() stop;

    setUp(() {
      feed = _Feed([for (var n = 0; n < 3; n++) _chat(n)]);
      source = SyncSource$Feed(feed, listed: () async => feed.ids);
      batches = [];
      returns = 0;
      stop = source.listen(
        onBatch: batches.add,
        onResubscribed: () => returns++,
      );
    });

    test('is empty, from the very cursor asked, while the feed was up and '
        'told nothing after it', () async {
      feed.link(up: true);
      final here = await source.state();
      expect(await source.difference(here), Difference.empty(here));
    });

    test('lists what was told after the cursor: a device that asks while it '
        'is on its way, or failed to store it, does not lose it', () async {
      feed.link(up: true);
      final here = await source.state();
      feed
        ..tell(_read(0))
        ..tell(_read(1));

      expect(
        await source.difference(here),
        Difference.complete([_read(0), _read(1)], batches.last.state),
      );
      expect(
        await source.difference(batches.first.state),
        Difference.complete([_read(1)], batches.last.state),
      );
    });

    test('is too long after a drop, once, and past the state it was asked '
        'from', () async {
      feed.link(up: true);
      final here = await source.state();
      feed
        ..link(up: false)
        ..link(up: true);

      final answer = await source.difference(here) as Difference$TooLong;
      expect(answer.state.pts, greaterThan(here.pts));
      expect(
        await source.difference(answer.state),
        Difference.empty(answer.state),
      );
    });

    test('is too long while the feed is down, and again when it is '
        'up', () async {
      final here = await source.state();
      final down = await source.difference(here) as Difference$TooLong;
      feed.link(up: true);
      expect(await source.difference(down.state), isA<Difference$TooLong>());
    });

    test('is too long past what is kept of the feed', () async {
      feed.link(up: true);
      final here = await source.state();
      for (var n = 0; n < 300; n++) {
        feed.tell(_read(0));
      }
      expect(
        await source.difference(batches[290].state),
        isA<Difference$Complete>(),
      );
      expect(await source.difference(here), isA<Difference$TooLong>());
    });

    for (final stored in [1, 5000]) {
      test('is too long from the cursor $stored of an earlier run, and what '
          'is told next goes on past it', () async {
        feed.link(up: true);
        final earlier = SyncState(pts: stored, date: DateTime.utc(2026));

        final answer = await source.difference(earlier) as Difference$TooLong;
        expect(answer.state.pts, greaterThan(stored));
        feed.tell(_read(0));
        expect(batches.single.pts - batches.single.ptsCount, answer.state.pts);
      });
    }

    group('a return', () {
      test('is each time the feed is up again', () async {
        feed.link(up: true);
        await source.state();
        expect(returns, 0, reason: 'nothing was asked before the feed was up');
        feed
          ..link(up: false)
          ..link(up: true)
          ..link(up: false)
          ..link(up: true);
        expect(returns, 2);
      });

      test('is the first connection too, once something was asked before '
          'it', () async {
        await source.chats(limit: 10);
        feed.link(up: true);
        expect(returns, 1);
      });
    });

    test('one feed serves every listener, until the last stops', () async {
      feed.link(up: true);
      final other = <UpdateBatch>[];
      final stopOther = source.listen(
        onBatch: other.add,
        onResubscribed: () {},
      );
      expect(feed.follows, 1);

      stop();
      stop();
      feed.tell(_read(0));
      expect(batches, isEmpty);
      expect(other, hasLength(1));

      stopOther();
      expect(feed.isFollowed, isFalse);
      expect(
        await source.difference(other.single.state),
        isA<Difference$TooLong>(),
        reason: 'nobody heard what happened since',
      );
    });
  });

  group('the chats of a device that starts over', () {
    late _Feed feed;
    late FakeSyncStore store;
    late SyncEngine engine;

    // A device that lists chats 0 to 4, its feed up, pages of two.
    setUp(() async {
      feed = _Feed([for (var n = 0; n < 5; n++) _chat(n)]);
      store = FakeSyncStore();
      final source = SyncSource$Feed(
        feed,
        listed: () async => [
          for (final chat in await store.readChats()) chat.chat,
        ],
      );
      engine = SyncEngine(
        source: source,
        store: store,
        policy: const SyncPolicy(chatPageSize: 2),
      )..launched();
      addTearDown(engine.dispose);
      feed.link(up: true);
      await pumpEventQueue();
      await store.apply(
        SyncApplication(
          state: (await store.readState())!,
          chats: [for (var n = 0; n < 5; n++) _chat(n)],
        ),
      );
      feed.asked.clear();
    });

    Future<Map<String, String>> listed() async => {
      for (final chat in await store.readChats()) chat.chat.value: chat.title,
    };

    Future<void> comeBack() async {
      feed
        ..link(up: false)
        ..link(up: true);
      await pumpEventQueue();
    }

    test('are the server\'s, past the first page too, and those it does not '
        'name are gone', () async {
      feed.chatsNow = [_chat(0), _chat(1, 'one'), _chat(3, 'three'), _chat(4)];
      await comeBack();

      expect(await listed(), {
        'chat.0': 'Chat 0',
        'chat.1': 'one',
        'chat.3': 'three',
        'chat.4': 'Chat 4',
      });
      expect(feed.asked, unorderedEquals(['chats', 'byId 3', 'filters']));
      expect(engine.value, SyncPhase.idle);
    });

    test('are the page alone when it is the last: one request', () async {
      feed.chatsNow = [_chat(0, 'zero')];
      await comeBack();

      expect(await listed(), {'chat.0': 'zero'});
      expect(feed.asked, unorderedEquals(['chats', 'filters']));
    });

    test('keep what was told while they were read', () async {
      feed.chatsNow = [_chat(0), _chat(1), _chat(3, 'read'), _chat(4)];
      final answer = feed.hold = Completer<void>();
      await comeBack();
      feed.tell(SyncUpdate.chatSummary(_chat(3, 'told')));
      await pumpEventQueue();
      answer.complete();
      await pumpEventQueue();

      expect((await listed())['chat.3'], 'told');
      expect(engine.value, SyncPhase.idle);
    });

    test('are read again when the server did not answer for them', () async {
      feed
        ..chatsNow = [_chat(0), _chat(1)]
        ..chatsNow.add(_chat(2))
        ..failure = const SyncUnreachable();
      await comeBack();
      expect(await listed(), hasLength(5));

      feed.failure = null;
      await comeBack();
      expect((await listed()).keys, ['chat.0', 'chat.1', 'chat.2']);
      expect(engine.value, SyncPhase.idle);
    });
  });
}

CachedChatId _id(int n) => CachedChatId('chat.$n');

ChatSummary _chat(int n, [String? title]) =>
    ChatSummary(chat: _id(n), title: title ?? 'Chat $n');

SyncUpdate _read(int n) => SyncUpdate.readOutbox(_id(n), maxId: 7);

/// A server's feed told what to say, by hand.
final class _Feed implements AccountFeed {
  _Feed(this.chatsNow);

  List<ChatSummary> chatsNow;

  /// The requests, in order.
  final List<String> asked = [];

  /// The chats are answered once it is done.
  Completer<void>? hold;

  /// What the chats asked by id fail with.
  Exception? failure;

  int follows = 0;
  void Function(SyncUpdate event)? _$onEvent;
  void Function({required bool up})? _$onLink;

  bool get isFollowed => _$onEvent != null;

  Iterable<CachedChatId> get ids => chatsNow.map((chat) => chat.chat);

  void tell(SyncUpdate event) => _$onEvent?.call(event);

  void link({required bool up}) => _$onLink?.call(up: up);

  @override
  void Function() follow({
    required void Function(SyncUpdate event) onEvent,
    required void Function({required bool up}) onLink,
  }) {
    follows++;
    _$onEvent = onEvent;
    _$onLink = onLink;
    return () => _$onEvent = _$onLink = null;
  }

  @override
  Future<ChatListPage> chats({required int limit, PageToken? after}) async {
    asked.add('chats');
    await hold?.future;
    return ChatListPage(
      chatsNow.take(limit).toList(),
      next: chatsNow.length > limit ? const PageToken('more') : null,
    );
  }

  @override
  Future<List<ChatSummary>> chatsById(Iterable<CachedChatId> ids) async {
    asked.add('byId ${ids.length}');
    if (failure case final failure?) throw failure;
    return [
      for (final chat in chatsNow)
        if (ids.contains(chat.chat)) chat,
    ];
  }

  @override
  Future<ChatFilters> filters() async {
    asked.add('filters');
    return ChatFilters.empty;
  }
}
