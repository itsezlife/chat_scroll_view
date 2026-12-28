import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';
import 'package:message_media/src/policy/row/media_round_ring_look.dart';

/// What moves on a round video's row at one moment: its ring between its
/// forms, and the mark beside its time.
///
/// A value: [advance] gives the next one from the time that went by and what
/// the item does, so a widget keeps the last and draws
/// `MediaRoundRingLook.frameOf` it. Every part ends exactly at its end however
/// late a frame comes.
@immutable
final class MediaRoundMotion {
  const MediaRoundMotion._({
    required this.pause,
    required this.isPaused,
    required this.held,
    required this.opacity,
    required this.progress,
    required this.leaving,
    required this.leavingOpacity,
    required this.crossed,
    required this.bars,
    required this.playedFor,
    this.barsHome = 0,
  });

  /// A round nothing plays.
  static const MediaRoundMotion rest = MediaRoundMotion._(
    pause: 0,
    isPaused: false,
    held: 0,
    opacity: 0,
    progress: 0,
    leaving: 0,
    leavingOpacity: 0,
    crossed: false,
    bars: 0,
    playedFor: Duration.zero,
  );

  // The longest step the bars take: they stand still while no frame comes.
  static const Duration _longestStep = Duration(milliseconds: 50);

  // An item that left this near its end is drawn whole on its way out.
  static const double _nearEnd = .9;

  /// How far the ring is on its way to its paused form, 0 to 1, before a
  /// curve.
  final double pause;

  /// Whether it is on its way there, or back.
  final bool isPaused;

  /// How far the knob has grown under the user's hold, 0 to 1.
  final double held;

  /// The whole ring's opacity.
  final double opacity;

  /// Where the item is, 0 to 1.
  final double progress;

  /// Where the arc that leaves stood before the hold crossed the seam.
  final double leaving;

  /// That arc's opacity.
  final double leavingOpacity;

  /// Whether this step crossed the seam between the end and the start.
  final bool crossed;

  /// How far the bars have taken the dot's place beside the time, 0 to 1.
  final double bars;

  /// How long the bars have moved.
  final Duration playedFor;

  /// How far the bars are from where they moved to on their way to where they
  /// stand in a row that was not played, 0 to 1.
  final double barsHome;

  /// Whether nothing of the ring is left.
  bool get isAtRest => opacity == 0;

  /// The motion [dt] later: the item is a slot's while [isActive], is
  /// [isPaused] or not, its position is held by the user while [isHeld], and
  /// it is at [progress]. Beside its time stand the bars with [showsBars] and
  /// a dot without.
  MediaRoundMotion advance(
    Duration dt, {
    required MediaRoundRingLook look,
    required bool isActive,
    required bool isPaused,
    required bool isHeld,
    required double progress,
    bool showsBars = false,
  }) {
    final motion = look.motion;
    double step(double from, Duration time, {required bool up}) {
      final by = time == Duration.zero
          ? 1.0
          : dt.inMicroseconds / time.inMicroseconds;
      return (up ? from + by : from - by).clamp(0.0, 1.0);
    }

    final bars = step(this.bars, motion.mark, up: showsBars);
    final playedFor = isActive && !isPaused
        ? this.playedFor + (dt > _longestStep ? _longestStep : dt)
        : this.playedFor;
    if (!isActive) {
      final opacity = step(this.opacity, motion.leave, up: false);
      if (opacity == 0) {
        return rest._marked(bars: bars, playedFor: playedFor);
      }
      return MediaRoundMotion._(
        pause: step(pause, motion.goOn, up: false),
        isPaused: false,
        held: step(held, motion.hold, up: false),
        opacity: opacity,
        progress: this.progress > _nearEnd ? 1 : this.progress,
        leaving: leaving,
        leavingOpacity: step(leavingOpacity, motion.seam, up: false),
        crossed: false,
        bars: bars,
        playedFor: playedFor,
      );
    }
    final crossed =
        isHeld && !isAtRest && look.crosses(this.progress, progress);
    return MediaRoundMotion._(
      pause: isPaused
          ? step(pause, motion.pause, up: true)
          : step(pause, motion.goOn, up: false),
      isPaused: isPaused,
      held: step(held, motion.hold, up: isHeld),
      opacity: 1,
      progress: progress,
      leaving: crossed ? this.progress : leaving,
      leavingOpacity: crossed
          ? 1
          : step(leavingOpacity, motion.seam, up: false),
      crossed: crossed,
      bars: bars,
      playedFor: playedFor,
    );
  }

  /// This motion with its bars [share] of the way to where they stand in a row
  /// that was not played.
  MediaRoundMotion barsHomeward(double share) => MediaRoundMotion._(
    pause: pause,
    isPaused: isPaused,
    held: held,
    opacity: opacity,
    progress: progress,
    leaving: leaving,
    leavingOpacity: leavingOpacity,
    crossed: crossed,
    bars: bars,
    playedFor: playedFor,
    barsHome: share,
  );

  MediaRoundMotion _marked({
    required double bars,
    required Duration playedFor,
  }) => MediaRoundMotion._(
    pause: pause,
    isPaused: isPaused,
    held: held,
    opacity: opacity,
    progress: progress,
    leaving: leaving,
    leavingOpacity: leavingOpacity,
    crossed: crossed,
    bars: bars,
    playedFor: playedFor,
  );

  /// Whether a further step under the same conditions would change nothing,
  /// so no frame need be asked for: also not where the item, moved while it
  /// stands, is at another [progress] than drawn. The bars of an item that
  /// plays never settle where [movesBars].
  bool isSettled(
    MediaRoundRingLook look, {
    required bool isActive,
    required bool isPaused,
    required double progress,
    bool isHeld = false,
    bool showsBars = false,
    bool movesBars = false,
  }) {
    if (bars != (showsBars ? 1 : 0)) return false;
    if (!isActive) return isAtRest;
    if (movesBars && !isPaused) return false;
    return opacity == 1 &&
        this.progress == progress &&
        this.isPaused == isPaused &&
        pause == (isPaused ? 1 : 0) &&
        held == (isHeld ? 1 : 0) &&
        leavingOpacity == 0;
  }

  @override
  bool operator ==(Object other) =>
      other is MediaRoundMotion &&
      other.pause == pause &&
      other.isPaused == isPaused &&
      other.held == held &&
      other.opacity == opacity &&
      other.progress == progress &&
      other.leaving == leaving &&
      other.leavingOpacity == leavingOpacity &&
      other.crossed == crossed &&
      other.bars == bars &&
      other.playedFor == playedFor &&
      other.barsHome == barsHome;

  @override
  int get hashCode => Object.hash(
    pause,
    isPaused,
    held,
    opacity,
    progress,
    leaving,
    leavingOpacity,
    crossed,
    bars,
    playedFor,
    barsHome,
  );
}

/// One frame of a round video's ring: what is drawn, in logical pixels and
/// shares.
@immutable
final class MediaRoundRingFrame {
  /// A frame of the given values.
  const MediaRoundRingFrame({
    required this.inset,
    required this.stroke,
    required this.sweep,
    required this.opacity,
    required this.trackOpacity,
    required this.shadeOpacity,
    required this.knobRadius,
    required this.knobOpacity,
    required this.leavingSweep,
    required this.leavingOpacity,
  });

  /// How far the middle of the line stands in from the circle's edge.
  final double inset;

  /// The line's width.
  final double stroke;

  /// How much of the way round the arc goes, 0 to 1, clockwise from the top.
  final double sweep;

  /// The whole ring's opacity.
  final double opacity;

  /// The opacity of the line under the arc.
  final double trackOpacity;

  /// The opacity of the shade at the circle's rim.
  final double shadeOpacity;

  /// The knob's radius at the arc's end.
  final double knobRadius;

  /// The knob's opacity.
  final double knobOpacity;

  /// How far the arc goes that leaves after the hold crossed the seam.
  final double leavingSweep;

  /// Its opacity; the arc itself has what is left to one.
  final double leavingOpacity;

  /// Where the knob stands in a circle of [diameter], from its top left.
  Offset knobIn(double diameter) {
    final angle = 2 * math.pi * sweep;
    final radius = diameter / 2 - inset;
    return Offset(
      diameter / 2 + math.sin(angle) * radius,
      diameter / 2 - math.cos(angle) * radius,
    );
  }
}

/// The bars that move beside the time of a round video that plays.
@immutable
final class MediaRoundBars {
  /// Bars that start at [from] and go up or down in [times].
  const MediaRoundBars({
    required this.from,
    required this.times,
    this.width = 2,
    this.gap = 1,
    this.top = 2,
    this.bottom = 10,
    this.travel = 7,
    this.left = 2,
  });

  /// Three thin bars, each at its own pace.
  static const MediaRoundBars android = MediaRoundBars(
    from: [.47, 0, .32],
    times: [
      Duration(milliseconds: 300),
      Duration(milliseconds: 310),
      Duration(milliseconds: 320),
    ],
  );

  /// How far down each bar's top starts, 0 to 1.
  final List<double> from;

  /// How long each takes one way.
  final List<Duration> times;

  /// A bar's width.
  final double width;

  /// What stays free between two.
  final double gap;

  /// The highest a bar's top gets, from the top of the bars' box.
  final double top;

  /// Where the bars stand, from the top of the box.
  final double bottom;

  /// How far a bar's top moves.
  final double travel;

  /// Where the first one is, from the left of the box.
  final double left;

  /// How far down the top of each bar is, 0 to 1, after they have moved for
  /// [time].
  List<double> levelsAt(Duration time) => [
    for (final (index, from) in from.indexed)
      () {
        final way =
            (from + time.inMicroseconds / times[index].inMicroseconds) % 2;
        return way > 1 ? 2 - way : way;
      }(),
  ];

  /// The bars after [time], from the top left of their box, [home] of the
  /// way from there to where they start.
  List<Rect> rectsAt(Duration time, {double home = 0}) => [
    for (final (index, moved) in levelsAt(time).indexed)
      if (moved + (from[index] - moved) * home case final level)
        Rect.fromLTRB(
          left + index * (width + gap),
          top + travel * level,
          left + index * (width + gap) + width,
          bottom,
        ),
  ];
}
