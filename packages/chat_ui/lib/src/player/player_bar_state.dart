import 'package:chat_ui/src/player/player_bar_policy.dart';
import 'package:chat_ui/src/player/player_bar_text.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_player/mpx_player.dart';

/// How the shown item goes.
enum PlayerBarPhase {
  /// It sounds, or it loads and the bar does not say so.
  playing,

  /// It loads.
  loading,

  /// It is paused.
  paused,

  /// It cannot play; the toggle tries again.
  failed,
}

/// A control the player bar has now.
enum PlayerBarControl {
  /// To the previous item.
  previous,

  /// To the next item.
  next,

  /// The speed button.
  speed,

  /// The button of the order the queue is played in.
  order,

  /// The repeat button.
  repeat,

  /// The app's own volume.
  volume,
}

/// What a player's shared parts read of the item it shows: the glyph of play,
/// the line, the times and the speed button.
abstract interface class PlayerReading {
  /// How it goes.
  PlayerBarPhase get phase;

  /// How long the item is, or null while it is not known.
  Duration? get duration;

  /// The speed it plays at.
  double get speed;

  /// The speed its menu shows: the slider's, until that is set.
  double get menuSpeed;

  /// Whether the line takes hold of the position now.
  bool get canSeek;
}

/// What the player bar shows, whatever draws it. The play button and the
/// close are always there while it shows.
@immutable
sealed class PlayerBarState {
  const PlayerBarState();

  /// There is no bar.
  const factory PlayerBarState.hidden() = PlayerBarState$Hidden;

  /// The bar shows [item].
  const factory PlayerBarState.shown({
    required PlaybackSlotKind slot,
    required PlaybackItem item,
    required PlayerBarPhase phase,
    required PlayerBarText text,
    PlaybackProblem? problem,
    Set<PlayerBarControl> controls,
    bool canSwipe,
    bool hasPrevious,
    bool hasNext,
    PlayerBarProgress progress,
    Duration? duration,
    Duration? seekPosition,
    double speed,
    double? menuSpeed,
    PlaybackOrder order,
    PlaybackRepeat repeat,
    PlayerBarOpens opens,
  }) = PlayerBarState$Shown;
}

/// See [PlayerBarState.hidden].
final class PlayerBarState$Hidden extends PlayerBarState {
  /// There is no bar.
  const PlayerBarState$Hidden();
}

/// See [PlayerBarState.shown].
final class PlayerBarState$Shown extends PlayerBarState
    implements PlayerReading {
  /// The bar shows [item] of [slot].
  const PlayerBarState$Shown({
    required this.slot,
    required this.item,
    required this.phase,
    required this.text,
    this.problem,
    this.controls = const {},
    this.canSwipe = false,
    this.hasPrevious = false,
    this.hasNext = false,
    this.progress = PlayerBarProgress.none,
    this.duration,
    this.seekPosition,
    this.speed = 1,
    double? menuSpeed,
    this.order = PlaybackOrder.normal,
    this.repeat = PlaybackRepeat.off,
    this.opens = PlayerBarOpens.nothing,
  }) : menuSpeed = menuSpeed ?? speed;

  /// Which slot it is of.
  final PlaybackSlotKind slot;

  /// What plays.
  final PlaybackItem item;

  /// How it goes.
  @override
  final PlayerBarPhase phase;

  /// What it is called.
  final PlayerBarText text;

  /// Why it cannot play, while [phase] is [PlayerBarPhase.failed].
  final PlaybackProblem? problem;

  /// The controls beside play and close.
  final Set<PlayerBarControl> controls;

  /// Whether a swipe over the text goes to the neighbours.
  final bool canSwipe;

  /// Whether there is a previous item; its button is greyed without one.
  final bool hasPrevious;

  /// Whether there is a next item; its button is greyed without one.
  final bool hasNext;

  /// The line that tells how far the item is.
  final PlayerBarProgress progress;

  /// How long the item is, or null while it is not known.
  @override
  final Duration? duration;

  /// Where the user holds the line, or null.
  final Duration? seekPosition;

  /// The speed it plays at.
  @override
  final double speed;

  /// The speed its menu shows: the slider's, until that is set.
  @override
  final double menuSpeed;

  /// The order its queue is played in.
  final PlaybackOrder order;

  /// What it repeats.
  final PlaybackRepeat repeat;

  /// Where a press on the text goes.
  final PlayerBarOpens opens;

  @override
  bool get canSeek => progress == PlayerBarProgress.seeks && duration != null;

  List<Object?> get _parts => [
    slot,
    item,
    phase,
    text,
    problem,
    canSwipe,
    hasPrevious,
    hasNext,
    progress,
    duration,
    seekPosition,
    speed,
    menuSpeed,
    order,
    repeat,
    opens,
  ];

  @override
  bool operator ==(Object other) =>
      other is PlayerBarState$Shown &&
      setEquals(other.controls, controls) &&
      listEquals(other._parts, _parts);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(_parts), Object.hashAllUnordered(controls));

  @override
  String toString() =>
      'PlayerBarState.shown(${slot.name}, $item, '
      '${phase.name}, $text)';
}
