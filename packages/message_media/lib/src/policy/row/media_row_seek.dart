import 'package:content_model/content_model.dart' show MediaLifetime;
import 'package:flutter/foundation.dart';
import 'package:message_media/src/playback/media_playback_state.dart';

/// In which states of its item a row's position can be moved.
enum MediaSeekReach {
  /// In none.
  never,

  /// In every one; on an idle item it sets where a start begins.
  always,

  /// While the item loads, plays or is paused.
  active,

  /// While it plays.
  playing,

  /// While it is paused.
  paused,
}

/// How the user moves an item's position on its row: on the waveform, the
/// seek line or the ring.
@immutable
final class MediaRowSeek {
  /// A seek possible in the states of [reach].
  const MediaRowSeek({
    required this.reach,
    this.taps = false,
    this.drags = true,
    this.live = false,
    this.interval = Duration.zero,
    this.pauses = false,
    this.playsAfter = false,
    this.hoverTime = false,
    this.holdScans = false,
    this.limit = 1,
  }) : assert(limit > 0 && limit <= 1, 'A limit is a share of the length.');

  /// No seek on the row.
  static const MediaRowSeek none = MediaRowSeek(
    reach: MediaSeekReach.never,
    drags: false,
  );

  /// When it can be moved.
  final MediaSeekReach reach;

  /// Whether a tap moves it to where the tap is.
  final bool taps;

  /// Whether a drag moves it.
  final bool drags;

  /// Whether the player follows a drag as it goes; otherwise it moves once,
  /// when the drag ends, and only the row follows.
  final bool live;

  /// The least time between two moves of a [live] drag.
  final Duration interval;

  /// Whether the item is silent while its position is held, and goes on
  /// after.
  final bool pauses;

  /// Whether the item plays after it was moved, though it was paused.
  final bool playsAfter;

  /// Whether a mouse over the waveform is told the time under it.
  final bool hoverTime;

  /// Whether holding a side of a playing picture runs it back or forward.
  final bool holdScans;

  /// The furthest share it can be moved to, so a drag to the very end does
  /// not end the item.
  final double limit;

  /// Whether the position of an item in [state] can be moved. One of a
  /// limited [lifetime] never can: it is heard once, through.
  bool allows(
    MediaPlaybackState state, {
    MediaLifetime lifetime = MediaLifetime.none,
  }) {
    if (lifetime.isLimited) return false;
    final phase = switch (state) {
      MediaPlaybackState$Active(:final phase) => phase,
      _ => null,
    };
    return switch (reach) {
      MediaSeekReach.never => false,
      MediaSeekReach.always => true,
      MediaSeekReach.active => phase != null,
      MediaSeekReach.playing => phase == MediaPlaybackPhase.playing,
      MediaSeekReach.paused => phase == MediaPlaybackPhase.paused,
    };
  }

  /// [fraction] as it may be sent to the player: 0 to [limit].
  double clamp(double fraction) => fraction.clamp(0.0, limit);

  /// This seek with some parts replaced.
  MediaRowSeek copyWith({
    MediaSeekReach? reach,
    bool? taps,
    bool? drags,
    bool? live,
    Duration? interval,
    bool? pauses,
    bool? playsAfter,
    bool? hoverTime,
    bool? holdScans,
    double? limit,
  }) => MediaRowSeek(
    reach: reach ?? this.reach,
    taps: taps ?? this.taps,
    drags: drags ?? this.drags,
    live: live ?? this.live,
    interval: interval ?? this.interval,
    pauses: pauses ?? this.pauses,
    playsAfter: playsAfter ?? this.playsAfter,
    hoverTime: hoverTime ?? this.hoverTime,
    holdScans: holdScans ?? this.holdScans,
    limit: limit ?? this.limit,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaRowSeek &&
      other.reach == reach &&
      other.taps == taps &&
      other.drags == drags &&
      other.live == live &&
      other.interval == interval &&
      other.pauses == pauses &&
      other.playsAfter == playsAfter &&
      other.hoverTime == hoverTime &&
      other.holdScans == holdScans &&
      other.limit == limit;

  @override
  int get hashCode => Object.hash(
    MediaRowSeek,
    reach,
    taps,
    drags,
    live,
    interval,
    pauses,
    playsAfter,
    hoverTime,
    holdScans,
    limit,
  );
}
