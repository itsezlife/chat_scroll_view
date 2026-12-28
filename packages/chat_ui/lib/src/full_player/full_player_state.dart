import 'package:chat_ui/src/full_player/full_player_seams.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/player_bar_text.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_player/mpx_player.dart';

/// A control the full player has now, beside play.
enum FullPlayerControl {
  /// To the previous track.
  previous,

  /// To the next track.
  next,

  /// The order of the queue.
  order,

  /// What repeats.
  repeat,

  /// The speed button.
  speed,

  /// The line that moves the position.
  seek,
}

/// The full player's list as it is shown.
@immutable
final class FullPlayerList {
  /// A list of [rows].
  const FullPlayerList(
    this.rows, {
    this.above = PlaybackSide.end,
    this.below = PlaybackSide.end,
    this.query = '',
  });

  /// The tracks from the top, those a search found while there is a [query].
  final List<PlaybackItem> rows;

  /// What lies past the first row.
  final PlaybackSide above;

  /// What lies past the last row.
  final PlaybackSide below;

  /// What the [rows] were searched for; empty for the whole list.
  final String query;

  @override
  bool operator ==(Object other) =>
      other is FullPlayerList &&
      identical(other.rows, rows) &&
      other.above == above &&
      other.below == below &&
      other.query == query;

  @override
  int get hashCode => Object.hash(identityHashCode(rows), above, below, query);

  @override
  String toString() =>
      'FullPlayerList(${rows.length}, ${above.name}, ${below.name}, "$query")';
}

/// What the full player shows, whatever draws it.
@immutable
sealed class FullPlayerState {
  const FullPlayerState();

  /// There is nothing to show: a surface that is up goes away.
  const factory FullPlayerState.closed() = FullPlayerState$Closed;

  /// It shows [item].
  const factory FullPlayerState.open({
    required PlaybackItem item,
    required PlayerBarPhase phase,
    required PlayerBarText text,
    PlaybackProblem? problem,
    Set<FullPlayerControl> controls,
    bool hasPrevious,
    bool hasNext,
    Duration? duration,
    Duration? seekPosition,
    List<PlayerTimeRange> buffered,
    double speed,
    double? menuSpeed,
    PlaybackOrder order,
    PlaybackRepeat repeat,
    Set<FullPlayerAction> actions,
    FullPlayerList? list,
    PlayerCastState cast,
  }) = FullPlayerState$Open;
}

/// See [FullPlayerState.closed].
final class FullPlayerState$Closed extends FullPlayerState {
  /// There is nothing to show.
  const FullPlayerState$Closed();
}

/// See [FullPlayerState.open].
final class FullPlayerState$Open extends FullPlayerState
    implements PlayerReading {
  /// It shows [item].
  const FullPlayerState$Open({
    required this.item,
    required this.phase,
    required this.text,
    this.problem,
    this.controls = const {},
    this.hasPrevious = false,
    this.hasNext = false,
    this.duration,
    this.seekPosition,
    this.buffered = const [],
    this.speed = 1,
    double? menuSpeed,
    this.order = PlaybackOrder.normal,
    this.repeat = PlaybackRepeat.off,
    this.actions = const {},
    this.list,
    this.cast = const PlayerCastState.unavailable(),
  }) : menuSpeed = menuSpeed ?? speed;

  /// What plays.
  final PlaybackItem item;

  /// How it goes.
  @override
  final PlayerBarPhase phase;

  /// What it is called.
  final PlayerBarText text;

  /// Why it cannot play, while [phase] is [PlayerBarPhase.failed].
  final PlaybackProblem? problem;

  /// The controls beside play.
  final Set<FullPlayerControl> controls;

  /// Whether there is a previous track; its button is greyed without one.
  final bool hasPrevious;

  /// Whether there is a next track; its button is greyed without one.
  final bool hasNext;

  /// How long the track is, or null while it is not known.
  @override
  final Duration? duration;

  /// Where the user holds the line, or null.
  final Duration? seekPosition;

  /// What of the track can play without waiting.
  final List<PlayerTimeRange> buffered;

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

  /// What can be done with it now.
  final Set<FullPlayerAction> actions;

  /// The tracks of its queue; null for no list.
  final FullPlayerList? list;

  /// Whether it can sound on another device.
  final PlayerCastState cast;

  @override
  bool get canSeek => controls.contains(FullPlayerControl.seek);

  List<Object?> get _parts => [
    item,
    phase,
    text,
    problem,
    hasPrevious,
    hasNext,
    duration,
    seekPosition,
    speed,
    menuSpeed,
    order,
    repeat,
    list,
    cast,
  ];

  @override
  bool operator ==(Object other) =>
      other is FullPlayerState$Open &&
      listEquals(other._parts, _parts) &&
      setEquals(other.controls, controls) &&
      setEquals(other.actions, actions) &&
      listEquals(other.buffered, buffered);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(_parts),
    Object.hashAllUnordered(controls),
    Object.hashAllUnordered(actions),
    Object.hashAll(buffered),
  );

  @override
  String toString() =>
      'FullPlayerState.open($item, ${phase.name}, $controls, $actions, $list)';
}
