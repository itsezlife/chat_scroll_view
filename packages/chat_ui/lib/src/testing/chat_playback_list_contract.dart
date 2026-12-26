import 'dart:async';

import 'package:chat_ui/src/playback/chat_playback_entry.dart';
import 'package:chat_ui/src/playback/chat_playback_list.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackEnd;

/// What a [ChatPlaybackListContract] run needs: a list with one page loaded and
/// one more past each of its ends.
final class ChatPlaybackListHarness {
  /// A harness over [list]. [all] is every entry there is, oldest first.
  const ChatPlaybackListHarness({
    required this.list,
    required this.all,
    required this.failNext,
    this.close,
  });

  /// The list under test.
  final ChatPlaybackList list;

  /// Every entry there is once all of it is loaded, oldest first.
  final List<ChatPlaybackEntry> all;

  /// Makes the next load fail.
  final void Function() failNext;

  /// Releases the list after the test.
  final FutureOr<void> Function()? close;
}

/// The behaviour every [ChatPlaybackList] must have, as a test suite to run
/// against an implementation.
abstract final class ChatPlaybackListContract {
  /// Runs the [ChatPlaybackList] contract against the harnesses [create]
  /// returns; [create] is called once per test.
  static void run(FutureOr<ChatPlaybackListHarness> Function() create) {
    group('ChatPlaybackList contract', () {
      late ChatPlaybackListHarness h;
      setUp(() async => h = await create());
      tearDown(() async => h.close?.call());

      List<int> ids(Iterable<ChatPlaybackEntry> entries) => [
        for (final entry in entries) entry.messageId,
      ];

      test('has part of the entries, oldest first, each once', () {
        final loaded = ids(h.list.entries);
        expect(loaded, isNotEmpty);
        expect(loaded.toSet(), hasLength(loaded.length));
        expect(ids(h.all).where(loaded.contains), loaded);
        expect(h.list.hasMore(PlaybackEnd.oldest), isTrue);
        expect(h.list.hasMore(PlaybackEnd.newest), isTrue);
      });

      for (final end in PlaybackEnd.values) {
        test('a load past its ${end.name} end adds there, and tells once the '
            'entries have it', () async {
          final before = ids(h.list.entries);
          var told = 0;
          void listen() {
            told++;
            expect(h.list.entries.length, greaterThan(before.length));
          }

          h.list.addListener(listen);
          await h.list.loadMore(end);
          h.list.removeListener(listen);
          expect(told, greaterThan(0));
          final after = ids(h.list.entries);
          expect(switch (end) {
            PlaybackEnd.oldest => after.sublist(after.length - before.length),
            PlaybackEnd.newest => after.sublist(0, before.length),
          }, before);
        });
      }

      test('loaded to both ends it has every entry and no more', () async {
        for (final end in PlaybackEnd.values) {
          for (var i = 0; i < 100 && h.list.hasMore(end); i++) {
            await h.list.loadMore(end);
          }
          expect(h.list.hasMore(end), isFalse);
        }
        expect(ids(h.list.entries), ids(h.all));
        await h.list.loadMore(PlaybackEnd.newest);
        expect(ids(h.list.entries), ids(h.all));
      });

      test('a load that fails says so, changes nothing, and can be asked '
          'again', () async {
        final before = ids(h.list.entries);
        h.failNext();
        await expectLater(
          h.list.loadMore(PlaybackEnd.newest),
          throwsA(anything),
        );
        expect(ids(h.list.entries), before);
        expect(h.list.hasMore(PlaybackEnd.newest), isTrue);
        await h.list.loadMore(PlaybackEnd.newest);
        expect(h.list.entries.length, greaterThan(before.length));
      });

      test('the entries once given do not change', () async {
        final given = h.list.entries;
        final before = ids(given);
        await h.list.loadMore(PlaybackEnd.newest);
        expect(ids(given), before);
      });
    });
  }
}
