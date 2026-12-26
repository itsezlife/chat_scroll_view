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

/// Where the position goes as a drag begins.
enum MediaSeekGrip {
  /// Under the pointer.
  pointer,

  /// It stays where it is, and moves by as much as the pointer has since its
  /// press, the slop with it.
  fromPress,

  /// It stays where it is, and moves by as much as the pointer does from the
  /// slop on.
  fromTaken,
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
    this.grip = MediaSeekGrip.pointer,
    this.slop,
    this.holdsAtPress = false,
    this.holdsAtTouch = false,
    this.live = false,
    this.interval = Duration.zero,
    this.pauses = false,
    this.playsAfter = false,
    this.hoverTime = false,
    this.movesClock = false,
    this.settle = const Duration(milliseconds: 200),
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

  /// Where the position goes as a drag begins.
  final MediaSeekGrip grip;

  /// How far the pointer moves sideways before it is a drag, or null for the
  /// device's slop.
  final double? slop;

  /// Whether a mouse holds the position from its press on, before it moves;
  /// a click is then a drag that went nowhere.
  final bool holdsAtPress;

  /// The same for a finger: a part the list never scrolls from.
  final bool holdsAtTouch;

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

  /// Whether the clock tells the held position; otherwise it goes on telling
  /// the player's.
  final bool movesClock;

  /// How long at most the row stays at the place it was let go at, while the
  /// player is on its way there.
  final Duration settle;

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

  /// This seek with some parts replaced; [slop] is cleared with
  /// [replaceSlop].
  MediaRowSeek copyWith({
    MediaSeekReach? reach,
    bool? taps,
    bool? drags,
    MediaSeekGrip? grip,
    double? slop,
    bool replaceSlop = false,
    bool? holdsAtPress,
    bool? holdsAtTouch,
    bool? live,
    Duration? interval,
    bool? pauses,
    bool? playsAfter,
    bool? hoverTime,
    bool? movesClock,
    Duration? settle,
    bool? holdScans,
    double? limit,
  }) => MediaRowSeek(
    reach: reach ?? this.reach,
    taps: taps ?? this.taps,
    drags: drags ?? this.drags,
    grip: grip ?? this.grip,
    slop: replaceSlop ? slop : slop ?? this.slop,
    holdsAtPress: holdsAtPress ?? this.holdsAtPress,
    holdsAtTouch: holdsAtTouch ?? this.holdsAtTouch,
    live: live ?? this.live,
    interval: interval ?? this.interval,
    pauses: pauses ?? this.pauses,
    playsAfter: playsAfter ?? this.playsAfter,
    hoverTime: hoverTime ?? this.hoverTime,
    movesClock: movesClock ?? this.movesClock,
    settle: settle ?? this.settle,
    holdScans: holdScans ?? this.holdScans,
    limit: limit ?? this.limit,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaRowSeek &&
      other.reach == reach &&
      other.taps == taps &&
      other.drags == drags &&
      other.grip == grip &&
      other.slop == slop &&
      other.holdsAtPress == holdsAtPress &&
      other.holdsAtTouch == holdsAtTouch &&
      other.live == live &&
      other.interval == interval &&
      other.pauses == pauses &&
      other.playsAfter == playsAfter &&
      other.hoverTime == hoverTime &&
      other.movesClock == movesClock &&
      other.settle == settle &&
      other.holdScans == holdScans &&
      other.limit == limit;

  @override
  int get hashCode => Object.hash(
    MediaRowSeek,
    reach,
    taps,
    drags,
    grip,
    slop,
    holdsAtPress,
    holdsAtTouch,
    live,
    interval,
    pauses,
    playsAfter,
    hoverTime,
    movesClock,
    settle,
    holdScans,
    limit,
  );
}
