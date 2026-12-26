import 'package:chrome_foundation/chrome_foundation.dart' show OvershootCurve;
import 'package:flutter/animation.dart' show Curve, Curves;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color, Offset;
import 'package:message_media/src/motion/media_round_motion.dart';

/// How long the ring of a round video takes between its forms.
@immutable
final class MediaRoundRingMotion {
  /// Times of the given values.
  const MediaRoundRingMotion({
    this.pause = const Duration(milliseconds: 220),
    this.pauseCurve = const OvershootCurve(),
    this.goOn = const Duration(milliseconds: 150),
    this.goOnCurve = Curves.linear,
    this.hold = const Duration(milliseconds: 150),
    this.leave = const Duration(milliseconds: 150),
    this.seam = const Duration(milliseconds: 150),
    this.mark = const Duration(milliseconds: 150),
  });

  /// Into the paused form.
  final Duration pause;

  /// How it gets there.
  final Curve pauseCurve;

  /// Out of the paused form.
  final Duration goOn;

  /// How it goes back.
  final Curve goOnCurve;

  /// The knob to the size it has while held, and back.
  final Duration hold;

  /// The ring away after the item left its slot.
  final Duration leave;

  /// The old arc away after a hold crossed the seam, the new one in.
  final Duration seam;

  /// The dot beside the time into the moving bars, and back.
  final Duration mark;

  /// These times with some replaced.
  MediaRoundRingMotion copyWith({
    Duration? pause,
    Curve? pauseCurve,
    Duration? goOn,
    Curve? goOnCurve,
    Duration? hold,
    Duration? leave,
    Duration? seam,
    Duration? mark,
  }) => MediaRoundRingMotion(
    pause: pause ?? this.pause,
    pauseCurve: pauseCurve ?? this.pauseCurve,
    goOn: goOn ?? this.goOn,
    goOnCurve: goOnCurve ?? this.goOnCurve,
    hold: hold ?? this.hold,
    leave: leave ?? this.leave,
    seam: seam ?? this.seam,
    mark: mark ?? this.mark,
  );
}

/// The three radii of the knob at the end of a ring's arc.
@immutable
final class MediaRoundKnob {
  /// A knob that grows from [playing] to [paused], and to [held] under the
  /// user's hold.
  const MediaRoundKnob({
    required this.playing,
    required this.paused,
    required this.held,
  });

  /// No knob.
  static const MediaRoundKnob none = MediaRoundKnob(
    playing: 0,
    paused: 0,
    held: 0,
  );

  /// Its radius as it comes.
  final double playing;

  /// Its radius while the item is paused.
  final double paused;

  /// Its radius while the user holds it.
  final double held;
}

/// The progress ring of a round video.
///
/// | Ring | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | Line in from the edge, playing | 5.5 | 6 | 4.5 | 3.75 |
/// | Line in from the edge, paused | 21.5 | 24 | 18 | 3.75 |
/// | Line, playing / paused | 3 / 4.5 | 4 / 5 | 3 / 5 | 3.5 |
/// | Under the arc, playing / paused | none / 30 % | none / 20 % | none / 20 % | 30 % |
/// | Knob, paused / held | 8 / 11 | 8 / 8 | 8 / 11 | none |
/// | Held at | the knob ± 20, or 32 in from the edge | all but the middle | 40 in from the edge | — |
@immutable
final class MediaRoundRingLook {
  /// A ring of the given parts.
  const MediaRoundRingLook({
    required this.inset,
    required this.stroke,
    this.color = const Color(0x9FFFFFFF),
    this.pausedInset = 0,
    this.pausedStroke = 0,
    this.track = 0,
    this.pausedTrack = 0,
    this.shade = const Color(0x28000000),
    this.shadeFrom = .7,
    this.shadesPause = true,
    this.knob = MediaRoundKnob.none,
    this.knobColor = const Color(0xFFFFFFFF),
    this.knobReach = 0,
    this.band = 0,
    this.bandShare = 0,
    this.seamFrom = .9,
    this.motion = const MediaRoundRingMotion(),
  });

  /// See the table.
  static const MediaRoundRingLook android = MediaRoundRingLook(
    inset: 5.5,
    stroke: 3,
    pausedInset: 16,
    pausedStroke: 1.5,
    pausedTrack: .3,
    knob: MediaRoundKnob(playing: 3, paused: 8, held: 11),
    knobReach: 20,
    band: 32,
  );

  /// See the table.
  static const MediaRoundRingLook ios = MediaRoundRingLook(
    inset: 6,
    stroke: 4,
    color: Color(0x99FFFFFF),
    pausedInset: 18,
    pausedStroke: 1,
    pausedTrack: .2,
    shade: Color(0x59000000),
    shadeFrom: .8,
    knob: MediaRoundKnob(playing: 0, paused: 8, held: 8),
    bandShare: .3,
    seamFrom: .93,
    motion: MediaRoundRingMotion(
      pause: Duration(milliseconds: 300),
      pauseCurve: OvershootCurve(1.3),
      goOn: Duration(milliseconds: 300),
      goOnCurve: OvershootCurve(1.3),
      leave: Duration(milliseconds: 200),
      seam: Duration(milliseconds: 500),
    ),
  );

  /// See the table.
  static const MediaRoundRingLook desktop = MediaRoundRingLook(
    inset: 4.5,
    stroke: 3,
    color: Color(0xB8FFFFFF),
    pausedInset: 13.5,
    pausedStroke: 2,
    pausedTrack: .2,
    shade: Color(0x29000000),
    knob: MediaRoundKnob(playing: 3, paused: 8, held: 11),
    band: 40,
    motion: MediaRoundRingMotion(pauseCurve: OvershootCurve(1.70158)),
  );

  /// See the table.
  static const MediaRoundRingLook web = MediaRoundRingLook(
    inset: 3.75,
    stroke: 3.5,
    color: Color(0xFFFFFFFF),
    track: .3,
    pausedTrack: .3,
    shadesPause: false,
    motion: MediaRoundRingMotion(leave: Duration.zero),
  );

  /// How far the middle of the line stands in from the circle's edge while
  /// the item plays.
  final double inset;

  /// The line's width while it plays.
  final double stroke;

  /// The arc's colour.
  final Color color;

  /// How much further in it stands while paused.
  final double pausedInset;

  /// How much wider it is while paused.
  final double pausedStroke;

  /// The opacity of the line under the arc while it plays, of [color]'s own.
  final double track;

  /// The same while paused.
  final double pausedTrack;

  /// The shade at the circle's rim that sets the paused ring off.
  final Color shade;

  /// Where the shade begins, as a share of the radius.
  final double shadeFrom;

  /// Whether there is a shade.
  final bool shadesPause;

  /// The knob at the arc's end while paused.
  final MediaRoundKnob knob;

  /// The knob's colour.
  final Color knobColor;

  /// How far from the knob's middle a touch still takes the ring.
  final double knobReach;

  /// How far in from the circle's edge a touch takes the ring.
  final double band;

  /// The same as a share of the circle's diameter; the larger of the two
  /// counts.
  final double bandShare;

  /// How far a hold jumps, of the whole length, where it crossed the seam
  /// between the end and the start rather than ran round.
  final double seamFrom;

  /// How it moves between its forms.
  final MediaRoundRingMotion motion;

  /// Whether a hold that went from [from] to [to] crossed the seam.
  bool crosses(double from, double to) => (from - to).abs() > seamFrom;

  /// Whether a press at [at], from the top left of a circle of [diameter],
  /// takes the ring of an item at [progress].
  bool takes(Offset at, {required double diameter, required double progress}) {
    final radius = diameter / 2;
    final away = (at - Offset(radius, radius)).distance;
    if (away > radius) return false;
    final deep = band > diameter * bandShare ? band : diameter * bandShare;
    if (away >= radius - deep) return true;
    if (knobReach == 0) return false;
    final knob = MediaRoundRingFrame(
      inset: inset + pausedInset,
      stroke: 0,
      sweep: progress,
      opacity: 1,
      trackOpacity: 0,
      shadeOpacity: 0,
      knobRadius: 0,
      knobOpacity: 0,
      leavingSweep: 0,
      leavingOpacity: 0,
    ).knobIn(diameter);
    return (at - knob).distance <= knobReach;
  }

  /// How much of its paused form it has at [at], by its curves; it may go
  /// past 1 on the way.
  double pausedShareOf(MediaRoundMotion at) => at.isPaused
      ? motion.pauseCurve.transform(at.pause)
      : 1 - motion.goOnCurve.transform(1 - at.pause);

  /// The ring as [at] has it.
  MediaRoundRingFrame frameOf(MediaRoundMotion at) {
    final paused = pausedShareOf(at);
    return MediaRoundRingFrame(
      inset: inset + pausedInset * paused,
      stroke: stroke + pausedStroke * at.pause,
      sweep: at.progress,
      opacity: at.opacity,
      trackOpacity: track + (pausedTrack - track) * at.pause,
      shadeOpacity: shadesPause ? shade.a * at.pause : 0,
      knobRadius: at.pause == 0 && !at.isPaused
          ? knob.playing
          : knob.playing +
                (knob.paused - knob.playing) * paused +
                (knob.held - knob.paused) * at.held,
      knobOpacity: knob == MediaRoundKnob.none ? 0 : paused.clamp(0.0, 1.0),
      leavingSweep: at.leaving,
      leavingOpacity: at.leavingOpacity,
    );
  }

  /// This ring with some parts replaced.
  MediaRoundRingLook copyWith({
    double? inset,
    double? stroke,
    Color? color,
    double? pausedInset,
    double? pausedStroke,
    double? track,
    double? pausedTrack,
    Color? shade,
    double? shadeFrom,
    bool? shadesPause,
    MediaRoundKnob? knob,
    Color? knobColor,
    double? knobReach,
    double? band,
    double? bandShare,
    double? seamFrom,
    MediaRoundRingMotion? motion,
  }) => MediaRoundRingLook(
    inset: inset ?? this.inset,
    stroke: stroke ?? this.stroke,
    color: color ?? this.color,
    pausedInset: pausedInset ?? this.pausedInset,
    pausedStroke: pausedStroke ?? this.pausedStroke,
    track: track ?? this.track,
    pausedTrack: pausedTrack ?? this.pausedTrack,
    shade: shade ?? this.shade,
    shadeFrom: shadeFrom ?? this.shadeFrom,
    shadesPause: shadesPause ?? this.shadesPause,
    knob: knob ?? this.knob,
    knobColor: knobColor ?? this.knobColor,
    knobReach: knobReach ?? this.knobReach,
    band: band ?? this.band,
    bandShare: bandShare ?? this.bandShare,
    seamFrom: seamFrom ?? this.seamFrom,
    motion: motion ?? this.motion,
  );
}
