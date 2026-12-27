import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/playback/media_item_playback.dart';
import 'package:message_media/src/playback/media_playback_level.dart';
import 'package:message_media/src/playback/media_playback_state.dart';

/// A [MediaItemPlayback] with no player behind it, for tests of rows and of
/// hosts that show them.
///
/// It plays one item at a time, silently: a toggle, a seek, a scrub and a
/// speed change the state as a player would, and only [tick] moves the time.
/// [put] sets any state directly. Every intent is kept in [intents].
final class FakeMediaItemPlayback implements MediaItemPlayback {
  /// A playback with every item idle, each [length] long.
  FakeMediaItemPlayback({this.length = const Duration(minutes: 1)});

  /// How long each item is.
  final Duration length;

  /// The items that are round videos, of which [playingRound] tells.
  final Set<MediaItemId> rounds = {};

  @override
  bool playsPictures = true;

  /// Every intent so far, in order: its name, the item, and the value it
  /// carried, if any.
  final List<({String name, MediaItemId id, Object? value})> intents = [];

  final Map<MediaItemId, ValueNotifier<MediaPlaybackState>> _states = {};
  final Map<MediaItemId, ValueNotifier<WidgetBuilder?>> _pictures = {};
  final Map<MediaItemId, ValueNotifier<MediaPlaybackLevel?>> _levels = {};
  final Map<MediaItemId, MediaPlaybackRefusal> _refusals = {};
  final Map<MediaItemId, MediaPlaybackPhase> _held = {};
  final ValueNotifier<MediaItemId?> _round = ValueNotifier(null);

  /// Makes every start of [id] refused with [refusal], or allowed again with
  /// null.
  void refuse(MediaItemId id, MediaPlaybackRefusal? refusal) {
    if (refusal == null) {
      _refusals.remove(id);
    } else {
      _refusals[id] = refusal;
    }
  }

  /// Puts [id] at [state].
  void put(MediaItemId id, MediaPlaybackState state) =>
      _stateOf(id).value = state;

  /// Gives [id] a picture, or takes it away.
  void putPicture(MediaItemId id, WidgetBuilder? picture) =>
      _pictureOf(id).value = picture;

  /// Makes [id] as loud as [level].
  void putLevel(MediaItemId id, MediaPlaybackLevel? level) =>
      _levelOf(id).value = level;

  /// Whether somebody listens to how loud [id] is.
  bool hearsLevel(MediaItemId id) =>
      // The fake's own notifier.
      // ignore: invalid_use_of_protected_member
      _levels[id]?.hasListeners ?? false;

  /// Moves what plays on by [time].
  void tick(Duration time) {
    for (final state in _states.values) {
      final value = state.value;
      if (value is! MediaPlaybackState$Active ||
          value.phase != MediaPlaybackPhase.playing) {
        continue;
      }
      state.value = value.copyWith(position: value.position + time);
    }
  }

  /// Releases the listenables.
  void dispose() {
    _round.dispose();
    for (final notifier in _states.values) {
      notifier.dispose();
    }
    for (final notifier in _pictures.values) {
      notifier.dispose();
    }
    for (final notifier in _levels.values) {
      notifier.dispose();
    }
  }

  @override
  ValueListenable<MediaItemId?> get playingRound => _round;

  @override
  ValueListenable<MediaPlaybackState> stateOf(MediaItemId id) => _stateOf(id);

  @override
  ValueListenable<WidgetBuilder?> pictureOf(MediaItemId id) => _pictureOf(id);

  @override
  ValueListenable<MediaPlaybackLevel?> levelOf(MediaItemId id) => _levelOf(id);

  @override
  void toggle(MediaItemId id) {
    _note('toggle', id);
    final state = _stateOf(id);
    switch (state.value) {
      case MediaPlaybackState$Active(phase: MediaPlaybackPhase.paused) &&
          final value:
        state.value = value.copyWith(phase: MediaPlaybackPhase.playing);
      case MediaPlaybackState$Active() && final value:
        state.value = value.copyWith(phase: MediaPlaybackPhase.paused);
      case final value:
        final start = switch (value) {
          MediaPlaybackState$Idle(:final start) => start,
          _ => Duration.zero,
        };
        if (_refusals[id] case final refusal?) {
          state
            ..value = MediaPlaybackState.idle(start: start)
            ..value = MediaPlaybackState.idle(start: start, refusal: refusal);
          return;
        }
        for (final other in _states.values) {
          if (other.value is MediaPlaybackState$Active) {
            other.value = const MediaPlaybackState.idle();
          }
        }
        state.value = MediaPlaybackState.active(
          MediaPlaybackPhase.playing,
          position: start,
          duration: length,
        );
    }
  }

  @override
  void seek(MediaItemId id, double fraction) {
    _note('seek', id, fraction);
    final state = _stateOf(id);
    final position = length * fraction.clamp(0.0, 1.0);
    state.value = switch (state.value) {
      final MediaPlaybackState$Active value => value.copyWith(
        position: position,
      ),
      _ => MediaPlaybackState.idle(start: position),
    };
  }

  @override
  void beginScrub(MediaItemId id, {bool pauses = false}) {
    _note('beginScrub', id, pauses);
    final state = _stateOf(id);
    if (state.value case final MediaPlaybackState$Active value) {
      _held[id] = value.phase;
      if (pauses)
        state.value = value.copyWith(phase: MediaPlaybackPhase.paused);
    }
  }

  @override
  void endScrub(MediaItemId id, {bool plays = false}) {
    _note('endScrub', id, plays);
    final state = _stateOf(id);
    final held = _held.remove(id);
    if (state.value case final MediaPlaybackState$Active value) {
      state.value = value.copyWith(
        phase: plays ? MediaPlaybackPhase.playing : held,
      );
    }
  }

  @override
  void setSpeed(MediaItemId id, double speed) {
    _note('setSpeed', id, speed);
    final state = _stateOf(id);
    if (state.value case final MediaPlaybackState$Active value) {
      state.value = value.copyWith(speed: speed);
    }
  }

  @override
  void scan(MediaItemId id, double? rate) => _note('scan', id, rate);

  @override
  void openTranscript(MediaItemId id) => _note('openTranscript', id);

  void _note(String name, MediaItemId id, [Object? value]) =>
      intents.add((name: name, id: id, value: value));

  ValueNotifier<MediaPlaybackState> _stateOf(MediaItemId id) =>
      _states.putIfAbsent(
        id,
        () =>
            ValueNotifier(const MediaPlaybackState.idle())
              ..addListener(_findRound),
      );

  void _findRound() => _round.value = [
    for (final MapEntry(key: id, value: state) in _states.entries)
      if (rounds.contains(id) && state.value is MediaPlaybackState$Active) id,
  ].firstOrNull;

  ValueNotifier<WidgetBuilder?> _pictureOf(MediaItemId id) =>
      _pictures.putIfAbsent(id, () => ValueNotifier(null));

  ValueNotifier<MediaPlaybackLevel?> _levelOf(MediaItemId id) =>
      _levels.putIfAbsent(id, () => ValueNotifier(null));
}
