/// Which messages played once are over: their content does not come back at
/// the next launch.
///
/// **Seam:** `SpentContent` over a key-value store.
library;

import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/spent_content.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const chat = CachedChatId('ada');
  const me = AccountCacheOwner('backend:here', user: 7);
  late FakeKeyValueStore storage;
  setUp(() => storage = FakeKeyValueStore());

  SpentContent make({AccountCacheOwner account = me, int limit = 500}) {
    final spent = SpentContent(account: account, limit: limit);
    addTearDown(spent.dispose);
    return spent;
  }

  Future<SpentContent> launch({
    AccountCacheOwner account = me,
    int limit = 500,
  }) async {
    final spent = make(account: account, limit: limit);
    await spent.load(storage);
    return spent;
  }

  test('a spent message stays spent at the next launch, one spent before the '
      'storage was read with it', () async {
    final first = await launch();
    var told = 0;
    first
      ..addListener(() => told++)
      ..add(chat, 7)
      ..add(chat, 7);
    expect(told, 1);
    expect(first.has(chat, 7), isTrue);
    expect(first.has(chat, 8), isFalse);
    expect(first.has(const CachedChatId('bob'), 7), isFalse);
    await pumpEventQueue();

    final next = make()..add(chat, 9);
    expect(next.has(chat, 7), isFalse);
    await next.load(storage);
    expect(next.has(chat, 7), isTrue);
    expect(next.has(chat, 9), isTrue);
    await pumpEventQueue();

    final third = await launch();
    expect(third.has(chat, 7), isTrue);
    expect(third.has(chat, 9), isTrue);
  });

  for (final (what, other) in const [
    ('another user', AccountCacheOwner('backend:here', user: 8)),
    ('another server', AccountCacheOwner.demo),
  ]) {
    test('what $what spent says nothing of a message of the same ids, and is '
        'forgotten', () async {
      (await launch(account: other)).add(chat, 7);
      await pumpEventQueue();
      expect((await launch()).has(chat, 7), isFalse);
      expect((await launch(account: other)).has(chat, 7), isFalse);
    });
  }

  test('one spent before the user was known is the same account', () async {
    (await launch(
      account: const AccountCacheOwner('backend:here'),
    )).add(chat, 7);
    await pumpEventQueue();
    expect((await launch()).has(chat, 7), isTrue);
  });

  test("once the account says it, it is over in this run and not the device's "
      'to keep', () async {
    final first = await launch();
    first
      ..add(chat, 7)
      ..add(chat, 8)
      ..settle(chat, 7);
    expect(first.has(chat, 7), isTrue);
    await pumpEventQueue();
    final next = await launch();
    expect(next.has(chat, 7), isFalse);
    expect(next.has(chat, 8), isTrue);
  });

  test('the newest are kept, the oldest go', () async {
    final first = await launch(limit: 2);
    for (final id in [1, 2, 3]) {
      first.add(chat, id);
    }
    expect(first.has(chat, 1), isTrue, reason: 'this run knows it');
    await pumpEventQueue();
    final next = await launch(limit: 2);
    expect(
      [
        for (final id in [1, 2, 3]) next.has(chat, id),
      ],
      [false, true, true],
    );
  });

  test('one opened for some seconds keeps its end over a restart, until it is '
      'gone', () async {
    final countdown = MediaCountdown(
      endsAt: DateTime.utc(2026, 5, 4, 12, 0, 10),
      total: const Duration(seconds: 10),
    );
    final first = await launch();
    var told = 0;
    first
      ..addListener(() => told++)
      ..count(chat, 7, countdown)
      ..count(chat, 7, countdown)
      ..count(chat, 8, countdown);
    expect(told, 2);
    expect(first.has(chat, 7), isFalse);
    expect(first.countdownOf(chat, 7), countdown);
    await pumpEventQueue();

    final next = await launch();
    expect(next.countdownOf(chat, 7), countdown);
    expect(next.has(chat, 7), isFalse);
    next.add(chat, 7);
    expect(next.has(chat, 7), isTrue);
    expect(next.countdownOf(chat, 7), isNull);
    await pumpEventQueue();

    final third = await launch();
    expect(third.has(chat, 7), isTrue);
    expect(third.countdownOf(chat, 8), countdown);
  });

  test('a storage that cannot be read leaves what this run spent, and is '
      'told', () async {
    final diagnostics = RecordingDiagnostics.install();
    final spent = make()..add(chat, 7);
    final failure = Exception('no storage');
    storage.failure = failure;
    await spent.load(storage);
    expect(spent.has(chat, 7), isTrue);
    expect([for (final event in diagnostics.events) event.error], [failure]);
  });
}
