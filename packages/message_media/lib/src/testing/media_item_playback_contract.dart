import 'dart:async';

import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:message_media/src/playback/media_item_playback.dart';
import 'package:message_media/src/playback/media_playback_state.dart';

/// What a [MediaItemPlaybackContract] run needs of the playback under test.
final class MediaItemPlaybackHarness {
  /// A harness over [playback], where [item] and [other] are idle, can play,
  /// and have a length.
  const MediaItemPlaybackHarness({
    required this.playback,
    required this.item,
    required this.other,
    required this.settle,
    required this.tick,
    this.refused,
  });

  /// The seam under test.
  final MediaItemPlayback playback;

  /// An item that can play.
  final MediaItemId item;

  /// Another one.
  final MediaItemId other;

  /// An item whose start is refused, or null when the host refuses none.
  final MediaItemId? refused;

  /// Waits until the last intent took effect.
  final FutureOr<void> Function() settle;

  /// Lets a second of playback pass.
  final FutureOr<void> Function() tick;
}

/// The behaviour every [MediaItemPlayback] keeps, as named cases.
///
/// A case throws a [StateError] when it is not kept, so the package needs no
/// test framework at run time; a test gives each case a test of its own:
///
/// ```dart
/// for (final MapEntry(key: name, value: run)
///     in MediaItemPlaybackContract.cases.entries) {
///   test(name, () => run(harness()));
/// }
/// ```
abstract final class MediaItemPlaybackContract {
  /// The cases, by what they hold; each takes a fresh harness.
  static final Map<String, Future<void> Function(MediaItemPlaybackHarness)>
  cases = Map.unmodifiable({
    'an item starts idle': (MediaItemPlaybackHarness on) async {
      _holds(on.playback.stateOf(on.item).value is MediaPlaybackState$Idle);
    },
    'a toggle plays, pauses and goes on': (MediaItemPlaybackHarness on) async {
      final state = on.playback.stateOf(on.item);
      state.addListener(_ignore);
      for (final phase in [
        MediaPlaybackPhase.playing,
        MediaPlaybackPhase.paused,
        MediaPlaybackPhase.playing,
      ]) {
        on.playback.toggle(on.item);
        await on.settle();
        _holds(_phaseOf(state.value) == phase, '$phase, was ${state.value}');
      }
      state.removeListener(_ignore);
    },
    'a tick of one item notifies only its own listenable':
        (MediaItemPlaybackHarness on) async {
          var own = 0;
          var others = 0;
          void hearOwn() => own++;
          void hearOther() => others++;
          final item = on.playback.stateOf(on.item)..addListener(hearOwn);
          final other = on.playback.stateOf(on.other)..addListener(hearOther);
          on.playback.toggle(on.item);
          await on.settle();
          own = 0;
          others = 0;
          await on.tick();
          item.removeListener(hearOwn);
          other.removeListener(hearOther);
          _holds(own > 0, 'the item that plays was not told');
          _holds(others == 0, 'another item was told $others times');
        },
    'a seek of an idle item sets where it starts':
        (MediaItemPlaybackHarness on) async {
          final state = on.playback.stateOf(on.item)..addListener(_ignore);
          on.playback.seek(on.item, 0.5);
          await on.settle();
          final value = state.value;
          _holds(
            value is MediaPlaybackState$Idle && value.start > Duration.zero,
            'was $value',
          );
          state.removeListener(_ignore);
        },
    'a scrub that holds the sound goes on after':
        (MediaItemPlaybackHarness on) async {
          final state = on.playback.stateOf(on.item)..addListener(_ignore);
          on.playback.toggle(on.item);
          await on.settle();
          on.playback.beginScrub(on.item, pauses: true);
          await on.settle();
          _holds(
            _phaseOf(state.value) != MediaPlaybackPhase.playing,
            'played while held',
          );
          on.playback
            ..seek(on.item, 0.5)
            ..endScrub(on.item);
          await on.settle();
          _holds(
            _phaseOf(state.value) == MediaPlaybackPhase.playing,
            'did not go on: ${state.value}',
          );
          state.removeListener(_ignore);
        },
    'a refused start is told each time': (MediaItemPlaybackHarness on) async {
      final refused = on.refused;
      if (refused == null) return;
      final state = on.playback.stateOf(refused);
      var told = 0;
      void hear() {
        if (state.value case MediaPlaybackState$Idle(refusal: _?)) told++;
      }

      state.addListener(hear);
      for (var tap = 1; tap <= 2; tap++) {
        on.playback.toggle(refused);
        await on.settle();
        _holds(told == tap, 'told $told times after $tap taps');
      }
      state.removeListener(hear);
    },
    'a scan is no choice of a speed': (MediaItemPlaybackHarness on) async {
      final state = on.playback.stateOf(on.item)..addListener(_ignore);
      double? speed() => switch (state.value) {
        MediaPlaybackState$Active(:final speed) => speed,
        _ => null,
      };
      on.playback.toggle(on.item);
      await on.settle();
      final chosen = speed();
      for (final rate in [4.0, null]) {
        on.playback.scan(on.item, rate);
        await on.settle();
        _holds(
          chosen != null && speed() == chosen,
          'told ${speed()} for $chosen',
        );
      }
      state.removeListener(_ignore);
    },
    'a round at rest is none that plays': (MediaItemPlaybackHarness on) async {
      final round = on.playback.playingRound.value;
      _holds(round != on.item && round != on.other, 'was $round');
    },
    'an item at rest has no level': (MediaItemPlaybackHarness on) async {
      final level = on.playback.levelOf(on.other).value;
      _holds(level == null, 'was $level');
    },
    'an intent for an idle item throws nothing':
        (MediaItemPlaybackHarness on) async {
          on.playback
            ..beginScrub(on.other)
            ..endScrub(on.other)
            ..setSpeed(on.other, 2)
            ..scan(on.other, 4)
            ..scan(on.other, null)
            ..openTranscript(on.other);
          await on.settle();
        },
  });

  static MediaPlaybackPhase? _phaseOf(MediaPlaybackState state) =>
      switch (state) {
        MediaPlaybackState$Active(:final phase) => phase,
        _ => null,
      };

  static void _ignore() {}

  static void _holds(bool kept, [String? what]) {
    if (!kept) throw StateError('The contract is not kept: ${what ?? ''}');
  }
}
