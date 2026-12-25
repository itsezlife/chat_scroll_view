import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

/// What an [UnreadReactionsSourceContract] run needs to know about the
/// server behind an [UnreadReactionsSource].
final class UnreadReactionsSourceHarness {
  /// A harness over [source], where [oldest] is the oldest of several
  /// messages of [chat] with an unread reaction and [readChat] has none.
  /// [close], when given, releases the source after the test.
  const UnreadReactionsSourceHarness({
    required this.source,
    required this.chat,
    required this.oldest,
    required this.readChat,
    this.close,
  });

  /// The source under test.
  final UnreadReactionsSource source;

  /// A chat with unread reactions.
  final CachedChatId chat;

  /// The oldest message of [chat] with one.
  final int oldest;

  /// A chat whose every reaction is read.
  final CachedChatId readChat;

  /// Releases the source after the test.
  final FutureOr<void> Function()? close;
}

/// The behaviour every [UnreadReactionsSource] must have, as a test suite
/// to run against an implementation.
abstract final class UnreadReactionsSourceContract {
  /// Runs the [UnreadReactionsSource] contract against the harnesses
  /// [create] returns; [create] is called once per test.
  static void run(FutureOr<UnreadReactionsSourceHarness> Function() create) {
    group('UnreadReactionsSource contract', () {
      late UnreadReactionsSourceHarness harness;

      setUp(() async => harness = await create());
      tearDown(() async => harness.close?.call());

      test('answers the oldest message, and the same one again', () async {
        expect(await harness.source.oldest(harness.chat), harness.oldest);
        expect(await harness.source.oldest(harness.chat), harness.oldest);
      });

      test('answers none for a chat with every reaction read', () async {
        expect(await harness.source.oldest(harness.readChat), isNull);
      });
    });
  }
}
