import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

/// What a [SyncSourceContract] run needs to know about the server behind a
/// [SyncSource] and to do to it.
final class SyncSourceHarness {
  /// A harness over [source]. The server's user must be in at least two
  /// chats and not in [unknownChat]; [change] makes the server append at
  /// least one update to the user's log (a message sent in one of the
  /// user's chats); [openContent], when the server knows content opened,
  /// opens one message of one of the user's chats and answers it;
  /// [close], when given, releases the source after the test.
  const SyncSourceHarness({
    required this.source,
    required this.change,
    required this.unknownChat,
    this.openContent,
    this.close,
  });

  /// The source under test.
  final SyncSource source;

  /// Makes the server append at least one update to the user's log.
  final Future<void> Function() change;

  /// A chat id the user is not in.
  final CachedChatId unknownChat;

  /// Opens one message of one of the user's chats, or null when the server
  /// does not know content opened (its test is then skipped).
  final Future<({CachedChatId chat, int message})> Function()? openContent;

  /// Releases the source after the test.
  final FutureOr<void> Function()? close;
}

/// The behaviour every [SyncSource] must have, as a test suite to run
/// against an implementation.
abstract final class SyncSourceContract {
  /// Runs the [SyncSource] contract against the harnesses [create] returns.
  ///
  /// [create] is called once per test. [liveWait] bounds how long a test
  /// waits for the live feed to deliver a change.
  static void run(
    FutureOr<SyncSourceHarness> Function() create, {
    Duration liveWait = const Duration(seconds: 10),
  }) {
    group('SyncSource contract', () {
      late SyncSourceHarness harness;
      SyncSource source() => harness.source;

      setUp(() async => harness = await create());
      tearDown(() async => harness.close?.call());

      // Asks from [from] until the answer is final, slices included, and
      // answers every update and the final state.
      Future<({List<SyncUpdate> updates, Difference last})> drain(
        SyncState from,
      ) async {
        final updates = <SyncUpdate>[];
        var cursor = from;
        for (var asked = 0; asked < 1000; asked++) {
          final answer = await source().difference(cursor);
          switch (answer) {
            case Difference$Slice(updates: final part, state: final next):
              expect(
                next.pts,
                greaterThan(cursor.pts),
                reason: 'a slice moves the cursor',
              );
              updates.addAll(part);
              cursor = next;
            case Difference$Complete(updates: final part):
              updates.addAll(part);
              return (updates: updates, last: answer);
            case Difference$Empty() || Difference$TooLong():
              return (updates: updates, last: answer);
          }
        }
        fail('The difference never ended');
      }

      test('a difference from the present state is empty', () async {
        final now = await source().state();

        final answer = await source().difference(now);

        expect(answer, isA<Difference$Empty>());
        expect(answer.state.pts, now.pts);
      });

      test('a change moves the state and is in the difference', () async {
        final before = await source().state();

        await harness.change();
        final after = await source().state();
        final (:updates, :last) = await drain(before);

        expect(after.pts, greaterThan(before.pts));
        expect(last, isA<Difference$Complete>());
        expect(updates, isNotEmpty);
        expect(last.state.pts, greaterThanOrEqualTo(after.pts));
        expect(await source().difference(last.state), isA<Difference$Empty>());
      });

      test('an opened message is in the difference, by its id', () async {
        final openContent = harness.openContent;
        if (openContent == null) {
          markTestSkipped('The server does not know content opened');
          return;
        }
        final before = await source().state();
        final (:chat, :message) = await openContent();

        final (:updates, last: _) = await drain(before);

        expect([
          for (final update in updates)
            if (update case SyncUpdate$ContentOpened(
              chat: final of,
              :final ids,
            ) when of == chat)
              ...ids,
        ], contains(message));
      });

      test('a difference past its limit is too long', () async {
        final before = await source().state();

        await harness.change();
        final answer = await source().difference(before, limit: 0);

        expect(answer, isA<Difference$TooLong>());
        expect(answer.state.pts, greaterThan(before.pts));
      });

      test('a difference within its limit lists the changes', () async {
        final before = await source().state();

        await harness.change();
        final answer = await source().difference(before, limit: 1000000);

        expect(
          answer,
          anyOf(isA<Difference$Complete>(), isA<Difference$Slice>()),
        );
      });

      test('the live feed delivers a change past the old state', () async {
        final before = await source().state();
        final delivered = Completer<UpdateBatch>();
        final stop = source().listen(
          onBatch: (batch) {
            if (batch.pts > before.pts && !delivered.isCompleted) {
              delivered.complete(batch);
            }
          },
          onResubscribed: () {},
        );
        addTearDown(stop);

        await harness.change();
        final batch = await delivered.future.timeout(liveWait);

        expect(batch.updates, isNotEmpty);
        expect(batch.ptsCount, greaterThan(0));
      });

      test('a stopped feed delivers nothing, and stops once', () async {
        var batches = 0;
        final stop = source().listen(
          onBatch: (_) => batches++,
          onResubscribed: () {},
        );

        stop();
        stop();
        await harness.change();
        await Future<void>.delayed(const Duration(milliseconds: 100));

        expect(batches, 0);
      });

      test('pages the chat list without repeating a chat', () async {
        final seen = <CachedChatId>[];
        PageToken? after;
        for (var page = 0; page < 1000; page++) {
          final answer = await source().chats(after: after, limit: 1);
          expect(answer.chats.length, lessThanOrEqualTo(1));
          seen.addAll([for (final chat in answer.chats) chat.chat]);
          after = answer.next;
          if (after == null) break;
        }
        final whole = await source().chats(limit: 1000);

        expect(seen.length, greaterThanOrEqualTo(2));
        expect(seen.toSet().length, seen.length);
        expect(seen.toSet(), {for (final chat in whole.chats) chat.chat});
        expect(whole.next, isNull);
      });

      test(
        'answers summaries by id, leaving out chats the user is not in',
        () async {
          final page = await source().chats(limit: 2);
          final ids = [for (final chat in page.chats) chat.chat];

          final answer = await source().chatsById([
            ...ids,
            harness.unknownChat,
          ]);

          expect({for (final chat in answer) chat.chat}, ids.toSet());
        },
      );

      test(
        'answers the filters the same each time while nothing changes',
        () async {
          final first = await source().filters();

          expect(await source().filters(), first);
        },
      );
    });
  }
}
