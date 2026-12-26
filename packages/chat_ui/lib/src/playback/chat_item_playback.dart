import 'dart:async';

import 'package:chat_ui/src/playback/chat_playback_entry.dart';
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart'
    show BoxFit, BuildContext, Widget, WidgetBuilder;
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart' show SoundKind;
import 'package:mpx_player/mpx_player.dart';

/// What a row's item is, or null for one the rows do not have.
typedef ChatPlaybackEntryOf = ChatPlaybackEntry? Function(MediaItemId id);

/// Makes the queue a tap on the row of [entry] starts, or null for that item
/// alone.
typedef ChatPlaybackQueueOf = PlaybackQueue? Function(ChatPlaybackEntry entry);

/// Where [entry] would start, when it was left part way; null for its start.
typedef ChatPlaybackStartOf = Duration? Function(ChatPlaybackEntry entry);

/// How loud an item is while it plays.
typedef ChatPlaybackLevelOf =
    ValueListenable<MediaPlaybackLevel?> Function(MediaItemId id);

/// The rows' playback over the app's shared player: it reads each item's state
/// by its media item id and passes the user's intents on.
///
/// One per set of rows whose items have one [owner]: a chat, a list of shared
/// media. It goes with its screen; what it started plays on, from a queue that
/// knows nothing of the screen.
///
/// | The player has | The row reads |
/// | --- | --- |
/// | nothing of the item | idle, where a start would begin, and why the last one was refused |
/// | the item loading, playing or paused | active, in the phase; paused also while a scrub holds the sound |
/// | the item, failed | idle where it was, with the reason |
final class ChatItemPlayback implements MediaItemPlayback {
  /// The playback of the items of [owner] by [player].
  ///
  /// [queueOf] gives a tapped item its queue, [startOf] the place it was left
  /// at (the player's store has it), [level] its loudness where the player
  /// tells it, and [onTranscript] hears that a transcript was asked for.
  ChatItemPlayback({
    required this.player,
    required this.owner,
    required this.entryOf,
    this.queueOf,
    this.startOf,
    this.level,
    this.onTranscript,
    this.playsPictures = true,
    this.interval = const Duration(milliseconds: 50),
  }) {
    player.refusal.addListener(_onRefusal);
  }

  /// The app's player.
  final SharedPlayer player;

  /// Whose the items are ([ChatPlaybackEntry.owner]).
  final String owner;

  /// Finds an item by its id.
  final ChatPlaybackEntryOf entryOf;

  /// Makes the queue of a tapped item; null for that item alone.
  final ChatPlaybackQueueOf? queueOf;

  /// Finds where an item was left; null when that is not remembered.
  final ChatPlaybackStartOf? startOf;

  /// Tells an item's loudness; null when nothing does.
  final ChatPlaybackLevelOf? level;

  /// Hears that the transcript of an item was asked for.
  final ValueChanged<MediaItemId>? onTranscript;

  /// How often the position of a playing item is told while a row looks at it.
  final Duration interval;

  @override
  final bool playsPictures;

  final Map<MediaItemId, _Derived<MediaPlaybackState>> _states = {};
  final Map<MediaItemId, _Derived<WidgetBuilder?>> _pictures = {};
  final Map<MediaItemId, Duration> _starts = {};
  final Map<MediaItemId, MediaPlaybackRefusal> _refusals = {};

  /// The item whose failure is not told for a moment, as it is tried again.
  MediaItemId? _retried;

  /// The item a scrub holds silent.
  MediaItemId? _silent;
  bool _isDisposed = false;

  PlaybackItemKey _keyOf(MediaItemId id) => PlaybackItemKey(owner, '$id');

  PlaybackSlot? _slotOf(MediaItemId id) {
    final key = _keyOf(id);
    for (final slot in [player.voice, player.music]) {
      if (slot.state.value.item?.key == key) return slot;
    }
    return null;
  }

  // --- What rows read ---

  @override
  ValueListenable<MediaPlaybackState> stateOf(MediaItemId id) =>
      _states[id] ??= _Derived(
        [player.watch(_keyOf(id)), player.foremost],
        () => _read(id),
        onUnheard: () => _states.remove(id),
        tick: (state) =>
            state is MediaPlaybackState$Active &&
                state.phase == MediaPlaybackPhase.playing
            ? interval
            : null,
      );

  MediaPlaybackState _read(MediaItemId id) {
    final slot = _slotOf(id);
    final phase = switch (slot?.state.value) {
      PlaybackSlotState$Loading() => MediaPlaybackPhase.loading,
      PlaybackSlotState$Playing() => MediaPlaybackPhase.playing,
      PlaybackSlotState$Paused() => MediaPlaybackPhase.paused,
      PlaybackSlotState$Failed(:final problem) => problem,
      PlaybackSlotState$Empty() || null => null,
    };
    switch (phase) {
      case final MediaPlaybackPhase phase:
        final state = slot!.state.value as PlaybackSlotState$Holding;
        final position = slot.position;
        return MediaPlaybackState.active(
          _silent == id ? MediaPlaybackPhase.paused : phase,
          position: position,
          duration: state.duration,
          buffered: state.buffered
              .where((range) => range.contains(position))
              .map((range) => MediaTimeRange(range.start, range.end))
              .firstOrNull,
          speed: state.speed,
          inOtherSlot: player.foremost.value != slot,
        );
      case final PlaybackProblem problem:
        return MediaPlaybackState.idle(
          start: slot!.position,
          refusal: _retried == id ? null : _refusalOf(problem),
        );
      case _:
        return MediaPlaybackState.idle(
          start: _starts[id] ?? _leftAt(id) ?? Duration.zero,
          refusal: _refusals[id],
        );
    }
  }

  Duration? _leftAt(MediaItemId id) => switch ((startOf, entryOf(id))) {
    (final startOf?, final entry?) => startOf(entry),
    _ => null,
  };

  static MediaPlaybackRefusal _refusalOf(PlaybackProblem problem) =>
      switch (problem) {
        PlaybackProblem.callInProgress => MediaPlaybackRefusal.callActive,
        PlaybackProblem.microphoneTaken => MediaPlaybackRefusal.microphoneTaken,
        PlaybackProblem.activationFailed =>
          MediaPlaybackRefusal.activationFailed,
        PlaybackProblem.unplayable => MediaPlaybackRefusal.unplayable,
        PlaybackProblem.missing => MediaPlaybackRefusal.missing,
      };

  // What plays by itself stands still for a round video of any chat.
  @override
  late final ValueListenable<MediaItemId?> playingRound = _Derived(
    [player.voice.state],
    () => switch (player.voice.state.value.item) {
      final item? when item.kind == SoundKind.roundMessage =>
        MediaItemId.tryParse(item.key.id),
      _ => null,
    },
  );

  @override
  ValueListenable<WidgetBuilder?> pictureOf(MediaItemId id) => !playsPictures
      ? const _Still(null)
      : _pictures[id] ??= _Derived(
          [player.voice.state, player.voice.picture],
          () => switch (player.voice.picture.value) {
            PlayerState(textureId: _?, firstFrameRendered: true)
                when player.voice.state.value.item?.key == _keyOf(id) =>
              _picture,
            _ => null,
          },
          onUnheard: () => _pictures.remove(id),
        );

  // One for all, so a row is told of a picture once.
  Widget _picture(BuildContext context) =>
      PlayerPicture(state: player.voice.picture, fit: BoxFit.cover);

  @override
  ValueListenable<MediaPlaybackLevel?> levelOf(MediaItemId id) =>
      level?.call(id) ?? const _Still(null);

  // --- What the user asks ---

  @override
  void toggle(MediaItemId id) {
    if (_isDisposed) return;
    final slot = _slotOf(id);
    switch (slot?.state.value) {
      case PlaybackSlotState$Loading() || PlaybackSlotState$Playing():
        slot!.pause();
      case PlaybackSlotState$Failed():
        _retried = id;
        _states[id]?.look();
        _retried = null;
        slot!.play();
        _states[id]?.look();
      case PlaybackSlotState$Paused():
        slot!.play();
      case PlaybackSlotState$Empty() || null:
        _start(id);
    }
  }

  void _start(MediaItemId id) {
    final entry = entryOf(id);
    final item = entry?.toItem();
    if (entry == null || item == null) return;
    // A second refusal is told as the first was.
    if (_refusals.remove(id) != null) _states[id]?.look();
    player.play(item, queue: queueOf?.call(entry), startAt: _starts[id]);
    if (_slotOf(id) != null) _starts.remove(id);
  }

  void _onRefusal() {
    final refusal = player.refusal.value;
    if (refusal == null || refusal.item.key.owner != owner) return;
    final id = MediaItemId.tryParse(refusal.item.key.id);
    if (id == null) return;
    _refusals[id] = _refusalOf(refusal.problem);
    _states[id]?.look();
  }

  @override
  void seek(MediaItemId id, double fraction) {
    if (_isDisposed) return;
    final slot = _slotOf(id);
    final length = switch (slot?.state.value) {
      PlaybackSlotState$Holding(:final duration?) => duration,
      _ => entryOf(id)?.item.descriptor.duration,
    };
    if (length == null) return;
    final to = length * fraction.clamp(0.0, 1.0);
    slot == null ? _starts[id] = to : slot.seekTo(to);
    _states[id]?.look();
  }

  @override
  void beginScrub(MediaItemId id, {bool pauses = false}) {
    if (_isDisposed) return;
    final slot = _slotOf(id);
    if (slot == null) return;
    if (pauses) _silent = id;
    slot.holdPosition(pauses: pauses);
    _states[id]?.look();
  }

  @override
  void endScrub(MediaItemId id, {bool plays = false}) {
    if (_isDisposed) return;
    if (_silent == id) _silent = null;
    _slotOf(id)?.releasePosition(plays: plays);
    _states[id]?.look();
  }

  @override
  void setSpeed(MediaItemId id, double speed) {
    if (!_isDisposed) _slotOf(id)?.setSpeed(speed);
  }

  @override
  void scan(MediaItemId id, double? rate) {
    if (!_isDisposed) _slotOf(id)?.scan(rate);
  }

  @override
  void openTranscript(MediaItemId id) {
    if (!_isDisposed) onTranscript?.call(id);
  }

  /// The rows are gone: nothing is told or asked any more. What plays goes on.
  void dispose() {
    if (_isDisposed) return;
    // A hold would outlive the finger.
    if (_silent case final id?) endScrub(id);
    _isDisposed = true;
    player.refusal.removeListener(_onRefusal);
    for (final derived in [
      ..._states.values,
      ..._pictures.values,
      playingRound as _Derived<MediaItemId?>,
    ]) {
      derived.dispose();
    }
    _states.clear();
    _pictures.clear();
  }
}

/// A value read from others, told when it is another one. It hears them only
/// while someone hears it.
final class _Derived<T> extends ChangeNotifier implements ValueListenable<T> {
  _Derived(List<Listenable> sources, this._read, {this.onUnheard, this.tick})
    : _sources = Listenable.merge(sources);

  final Listenable _sources;
  final T Function() _read;

  /// The last listener left.
  final VoidCallback? onUnheard;

  /// How soon a value is another one without a source saying so; null for
  /// never.
  final Duration? Function(T value)? tick;

  late T _value;
  Timer? _timer;
  Duration? _interval;
  bool _isGone = false;

  @override
  T get value => hasListeners ? _value : _read();

  @override
  void addListener(VoidCallback listener) {
    if (_isGone) return;
    if (!hasListeners) {
      _value = _read();
      _sources.addListener(look);
      _setTimer();
    }
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    final wasHeard = hasListeners;
    super.removeListener(listener);
    if (!wasHeard || hasListeners) return;
    _leave();
    onUnheard?.call();
  }

  /// Reads the value again and tells when it changed.
  void look() {
    if (!hasListeners) return;
    final value = _read();
    if (value == _value) return;
    _value = value;
    _setTimer();
    notifyListeners();
  }

  void _setTimer() {
    final interval = tick?.call(_value);
    if (interval == _interval) return;
    _timer?.cancel();
    _interval = interval;
    _timer = interval == null ? null : Timer.periodic(interval, (_) => look());
  }

  void _leave() {
    _timer?.cancel();
    _timer = null;
    _interval = null;
    _sources.removeListener(look);
  }

  @override
  void dispose() {
    if (_isGone) return;
    _isGone = true;
    _leave();
    super.dispose();
  }
}

/// A value that never changes.
final class _Still<T> implements ValueListenable<T> {
  const _Still(this.value);

  @override
  final T value;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
