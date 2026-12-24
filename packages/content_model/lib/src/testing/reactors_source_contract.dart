import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

/// What a [ReactorsSourceContract] run needs to know about the server
/// behind a [ReactorsSource].
final class ReactorsSourceHarness {
  /// A harness over [source], where [message] of [chat] has [reactors] (the
  /// newest first; at least 3, of two reactions or more) and the user may
  /// not read those of [unreadable]. [close], when given, releases the
  /// source after the test.
  const ReactorsSourceHarness({
    required this.source,
    required this.chat,
    required this.message,
    required this.reactors,
    required this.unreadable,
    this.close,
  });

  /// The source under test.
  final ReactorsSource source;

  /// The chat of both messages.
  final CachedChatId chat;

  /// A message whose reactors the user may read.
  final int message;

  /// The reactors of [message], the newest first.
  final List<Reactor> reactors;

  /// A message whose reactors the user may not read.
  final int unreadable;

  /// Releases the source after the test.
  final FutureOr<void> Function()? close;
}

/// The behaviour every [ReactorsSource] must have, as a test suite to run
/// against an implementation.
abstract final class ReactorsSourceContract {
  /// Runs the [ReactorsSource] contract against the harnesses [create]
  /// returns; [create] is called once per test.
  static void run(FutureOr<ReactorsSourceHarness> Function() create) {
    group('ReactorsSource contract', () {
      late ReactorsSourceHarness harness;

      setUp(() async => harness = await create());
      tearDown(() async => harness.close?.call());

      Future<ReactorsPage> page({
        required int limit,
        Reaction? only,
        String? cursor,
      }) => harness.source.page(
        harness.chat,
        harness.message,
        limit: limit,
        only: only,
        cursor: cursor,
      );

      // Every page of the list, [limit] at a time.
      Future<List<Reactor>> readAll({
        required int limit,
        required int total,
        Reaction? only,
      }) async {
        final read = <Reactor>[];
        String? cursor;
        do {
          final next = await page(limit: limit, only: only, cursor: cursor);
          expect(next.total, total);
          expect(next.reactors, isNotEmpty);
          expect(next.reactors.length, lessThanOrEqualTo(limit));
          read.addAll(next.reactors);
          cursor = next.nextCursor;
        } while (cursor != null && read.length <= total);
        return read;
      }

      test('one page large enough holds everyone, and is the last', () async {
        final all = harness.reactors;
        final answer = await page(limit: all.length);

        expect(answer.reactors, all);
        expect(answer.total, all.length);
        expect(answer.nextCursor, isNull);
      });

      test('the pages follow each other without a gap or a repeat', () async {
        final all = harness.reactors;

        expect(await readAll(limit: 2, total: all.length), all);
      });

      test('a filter pages through that reaction alone', () async {
        final reaction = harness.reactors.first.reaction;
        final chosen = [
          for (final reactor in harness.reactors)
            if (reactor.reaction == reaction) reactor,
        ];

        expect(
          await readAll(limit: 1, total: chosen.length, only: reaction),
          chosen,
        );
      });

      test('a reaction nobody chose answers an empty page', () async {
        final answer = await page(
          limit: 10,
          only: const Reaction.custom(ContentKey.document('nobody-chose-it')),
        );

        expect(answer, const ReactorsPage([], total: 0));
      });

      test('a message without readable reactors answers an empty '
          'page', () async {
        final answer = await harness.source.page(
          harness.chat,
          harness.unreadable,
          limit: 10,
        );

        expect(answer, const ReactorsPage([], total: 0));
      });
    });
  }
}
