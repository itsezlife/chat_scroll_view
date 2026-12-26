import 'package:flutter/foundation.dart';

/// Why a media item did not start to play. The host words it on its denial
/// feedback; the row stays idle.
enum MediaPlaybackRefusal {
  /// A call is on.
  callActive,

  /// A recording holds the microphone.
  microphoneTaken,

  /// The system did not hand over the sound.
  activationFailed,

  /// The content is of a format nothing here plays.
  unplayable,

  /// The content is not here and could not be fetched.
  missing,

  /// It is played on another device only (a view-once item).
  elsewhereOnly,
}

/// The stage an item in a playback slot is at.
enum MediaPlaybackPhase {
  /// Waiting for bytes, at its start or in the middle.
  loading,

  /// Moving.
  playing,

  /// Held by the user or by the system.
  paused,
}

/// A stretch of an item's time, from [start] to [end].
@immutable
final class MediaTimeRange {
  /// The stretch from [start] to [end].
  const MediaTimeRange(this.start, this.end);

  /// Where it begins.
  final Duration start;

  /// Where it ends.
  final Duration end;

  @override
  bool operator ==(Object other) =>
      other is MediaTimeRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'MediaTimeRange($start to $end)';
}

/// How one media item plays now, as its row reads it from
/// `MediaItemPlayback`.
///
/// | State | Means |
/// | --- | --- |
/// | [MediaPlaybackState.idle] | nothing plays it; it may start part way, and it may say why the last start was refused |
/// | [MediaPlaybackState.queued] | it plays after others |
/// | [MediaPlaybackState.active] | it is a slot's item: loading, playing or paused, at a position |
@immutable
sealed class MediaPlaybackState {
  /// Nothing plays the item. It would start at [start], its remembered
  /// position; [refusal] is why the last start did not happen.
  const factory MediaPlaybackState.idle({
    Duration start,
    MediaPlaybackRefusal? refusal,
  }) = MediaPlaybackState$Idle;

  /// The item waits for its turn.
  const factory MediaPlaybackState.queued() = MediaPlaybackState$Queued;

  /// The item is in a playback slot, at [phase] and [position].
  const factory MediaPlaybackState.active(
    MediaPlaybackPhase phase, {
    Duration position,
    Duration? duration,
    MediaTimeRange? buffered,
    double speed,
    bool inOtherSlot,
  }) = MediaPlaybackState$Active;

  const MediaPlaybackState._();

  /// The share played, 0 to 1, of an item [total] long: from where it is, or
  /// from where it would start. 0 without a length.
  double fractionOf(Duration? total);

  /// This state at [share] of an item [total] long, or as it is without a
  /// length.
  MediaPlaybackState at(double share, Duration? total) => switch (this) {
    final MediaPlaybackState$Active state => switch (state.duration ?? total) {
      final length? => state.copyWith(position: length * share),
      null => state,
    },
    MediaPlaybackState$Idle() || MediaPlaybackState$Queued()
        when total != null =>
      MediaPlaybackState.idle(start: total * share),
    _ => this,
  };

  /// This state in [phase], where it has one.
  MediaPlaybackState during(MediaPlaybackPhase phase) => switch (this) {
    final MediaPlaybackState$Active state => state.copyWith(phase: phase),
    _ => this,
  };

  static double _share(Duration position, Duration? total) =>
      total == null || total <= Duration.zero
      ? 0
      : (position.inMicroseconds / total.inMicroseconds).clamp(0.0, 1.0);
}

/// [MediaPlaybackState.idle].
final class MediaPlaybackState$Idle extends MediaPlaybackState {
  /// See [MediaPlaybackState.idle].
  const MediaPlaybackState$Idle({this.start = Duration.zero, this.refusal})
    : super._();

  /// Where it would start.
  final Duration start;

  /// Why the last start did not happen; null after one that did.
  final MediaPlaybackRefusal? refusal;

  @override
  double fractionOf(Duration? total) => MediaPlaybackState._share(start, total);

  @override
  bool operator ==(Object other) =>
      other is MediaPlaybackState$Idle &&
      other.start == start &&
      other.refusal == refusal;

  @override
  int get hashCode => Object.hash(MediaPlaybackState$Idle, start, refusal);

  @override
  String toString() => 'MediaPlaybackState.idle(from $start, $refusal)';
}

/// [MediaPlaybackState.queued].
final class MediaPlaybackState$Queued extends MediaPlaybackState {
  /// See [MediaPlaybackState.queued].
  const MediaPlaybackState$Queued() : super._();

  @override
  double fractionOf(Duration? total) => 0;

  @override
  bool operator ==(Object other) => other is MediaPlaybackState$Queued;

  @override
  int get hashCode => (MediaPlaybackState$Queued).hashCode;

  @override
  String toString() => 'MediaPlaybackState.queued';
}

/// [MediaPlaybackState.active].
final class MediaPlaybackState$Active extends MediaPlaybackState {
  /// See [MediaPlaybackState.active].
  const MediaPlaybackState$Active(
    this.phase, {
    this.position = Duration.zero,
    this.duration,
    this.buffered,
    this.speed = 1,
    this.inOtherSlot = false,
  }) : super._();

  /// The stage it is at.
  final MediaPlaybackPhase phase;

  /// Where it is.
  final Duration position;

  /// Its length as the player measured it, or null until it knows; the
  /// descriptor's stands in.
  final Duration? duration;

  /// What can play without waiting, or null when that is not known.
  final MediaTimeRange? buffered;

  /// How fast it plays, 1 being as recorded.
  final double speed;

  /// Whether it is held by the slot that does not sound now (music under a
  /// voice message).
  final bool inOtherSlot;

  @override
  double fractionOf(Duration? total) =>
      MediaPlaybackState._share(position, duration ?? total);

  /// This state with some parts replaced.
  MediaPlaybackState$Active copyWith({
    MediaPlaybackPhase? phase,
    Duration? position,
    double? speed,
  }) => MediaPlaybackState$Active(
    phase ?? this.phase,
    position: position ?? this.position,
    duration: duration,
    buffered: buffered,
    speed: speed ?? this.speed,
    inOtherSlot: inOtherSlot,
  );

  /// The share that can play without waiting, 0 to 1, of an item [total]
  /// long.
  double bufferedFractionOf(Duration? total) => switch (buffered) {
    null => 0,
    MediaTimeRange(:final end) => MediaPlaybackState._share(
      end,
      duration ?? total,
    ),
  };

  @override
  bool operator ==(Object other) =>
      other is MediaPlaybackState$Active &&
      other.phase == phase &&
      other.position == position &&
      other.duration == duration &&
      other.buffered == buffered &&
      other.speed == speed &&
      other.inOtherSlot == inOtherSlot;

  @override
  int get hashCode => Object.hash(
    MediaPlaybackState$Active,
    phase,
    position,
    duration,
    buffered,
    speed,
    inOtherSlot,
  );

  @override
  String toString() =>
      'MediaPlaybackState.${phase.name}($position of $duration, x$speed'
      '${inOtherSlot ? ', in the other slot' : ''})';
}
