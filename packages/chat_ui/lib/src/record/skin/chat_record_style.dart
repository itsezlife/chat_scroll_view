import 'dart:math' as math;

import 'package:chat_ui/src/record/skin/record_flight.dart';
import 'package:chat_ui/src/record/skin/record_light.dart';
import 'package:chat_ui/src/record/skin/record_live_wave.dart';
import 'package:chat_ui/src/record/skin/record_preview_style.dart';
import 'package:chat_ui/src/record/skin/record_round_style.dart';
import 'package:chat_ui/src/record/skin/record_transcript_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart' show MediaSendFlightPolicy;
import 'package:mpx_core/mpx_core.dart' show RecordKind, SoundPlatform;

/// The button of a recording under way: the circle that grows out of the
/// composer's button.
@immutable
final class RecordCircleSpec extends Equatable {
  /// Creates a spec; the defaults are Android's.
  const RecordCircleSpec({
    this.radius = 41,
    this.levelGrowth = 30,
    this.levelRise = 375,
    this.enterScale = 0,
    this.bump = 0.1,
    this.slideShare = 0.35,
    this.slideLimit = 140,
    this.slideScale = 0.7,
    this.shrinksShift = false,
    this.lift = 0,
    this.leaveGrowth = 16,
    this.leaveSplit = 0.6,
    this.iconSize = 24,
    this.sendIconGrowth = 0.1,
    this.sendIconRest = 19,
    this.voiceIcon = ChromeIconId.voice,
    this.roundIcon = ChromeIconId.camera,
    this.sendIcon = ChromeIconId.send,
    this.warnsOutside = false,
  });

  /// The radius in silence.
  final double radius;

  /// How much the loudest sound adds to it.
  final double levelGrowth;

  /// How the radius follows the level: a change takes about this many
  /// milliseconds.
  final double levelRise;

  /// The scale it comes in from.
  final double enterScale;

  /// How far it dips on its way in, as a share: it is full at the middle of
  /// the way, dips by three quarters and is full again at the end.
  final double bump;

  /// How far it goes with a slide to cancel: this share of the row,
  /// [slideLimit] at most.
  final double slideShare;

  /// See [slideShare].
  final double slideLimit;

  /// Its scale where the slide cancels.
  final double slideScale;

  /// Whether the way of the slide shrinks with the circle.
  final bool shrinksShift;

  /// How far it goes up with the finger to where the lock closes.
  final double lift;

  /// How much it grows before it goes as the recording is sent.
  final double leaveGrowth;

  /// The share of the leave it grows for; it shrinks in the rest.
  final double leaveSplit;

  /// The side of the glyph.
  final double iconSize;

  /// How much larger the send glyph is on the grown circle.
  final double sendIconGrowth;

  /// The radius of the button at rest, where the send glyph has its own size.
  final double sendIconRest;

  /// The glyph of a voice recording.
  final ChromeIconId voiceIcon;

  /// The glyph of a round video.
  final ChromeIconId roundIcon;

  /// The glyph of a locked recording.
  final ChromeIconId sendIcon;

  /// Whether the circle takes `RecordTokens.buttonOutside` where letting go
  /// would cancel. Such a circle stands still, its waves with it: it is let go
  /// of by place, not slid.
  final bool warnsOutside;

  /// The glyph of [kind].
  ChromeIconId iconOf(RecordKind kind) => switch (kind) {
    RecordKind.voice => voiceIcon,
    RecordKind.round => roundIcon,
  };

  /// A copy with the given values replaced.
  RecordCircleSpec copyWith({
    double? radius,
    double? levelGrowth,
    double? levelRise,
    double? enterScale,
    double? bump,
    double? slideShare,
    double? slideLimit,
    double? slideScale,
    bool? shrinksShift,
    double? lift,
    double? leaveGrowth,
    double? leaveSplit,
    double? iconSize,
    double? sendIconGrowth,
    double? sendIconRest,
    ChromeIconId? voiceIcon,
    ChromeIconId? roundIcon,
    ChromeIconId? sendIcon,
    bool? warnsOutside,
  }) => RecordCircleSpec(
    radius: radius ?? this.radius,
    levelGrowth: levelGrowth ?? this.levelGrowth,
    levelRise: levelRise ?? this.levelRise,
    enterScale: enterScale ?? this.enterScale,
    bump: bump ?? this.bump,
    slideShare: slideShare ?? this.slideShare,
    slideLimit: slideLimit ?? this.slideLimit,
    slideScale: slideScale ?? this.slideScale,
    shrinksShift: shrinksShift ?? this.shrinksShift,
    lift: lift ?? this.lift,
    leaveGrowth: leaveGrowth ?? this.leaveGrowth,
    leaveSplit: leaveSplit ?? this.leaveSplit,
    iconSize: iconSize ?? this.iconSize,
    sendIconGrowth: sendIconGrowth ?? this.sendIconGrowth,
    sendIconRest: sendIconRest ?? this.sendIconRest,
    voiceIcon: voiceIcon ?? this.voiceIcon,
    roundIcon: roundIcon ?? this.roundIcon,
    sendIcon: sendIcon ?? this.sendIcon,
    warnsOutside: warnsOutside ?? this.warnsOutside,
  );

  @override
  List<Object?> get props => [
    radius,
    levelGrowth,
    levelRise,
    enterScale,
    bump,
    slideShare,
    slideLimit,
    slideScale,
    shrinksShift,
    lift,
    leaveGrowth,
    leaveSplit,
    iconSize,
    sendIconGrowth,
    sendIconRest,
    voiceIcon,
    roundIcon,
    sendIcon,
    warnsOutside,
  ];
}

/// One wave of a level blob: a closed soft line around the button whose
/// points wander between two radii, faster and wider the louder it is.
///
/// Any number of them make a blob; see `RecordWave` for what moves one.
@immutable
final class RecordWaveSpec extends Equatable {
  /// Creates a spec with every value given.
  const RecordWaveSpec({
    required this.points,
    required this.minRadius,
    required this.maxRadius,
    required this.alpha,
    required this.restScale,
    required this.levelScale,
    required this.idleSpeed,
    required this.levelSpeed,
    required this.rise,
    required this.fall,
    this.speedSpread = 0.18,
    this.wobble = 0.05,
  });

  /// How many points it has.
  final int points;

  /// The least a point is from the centre.
  final double minRadius;

  /// The most a point is from the centre.
  final double maxRadius;

  /// Its opacity in the button's colour.
  final double alpha;

  /// Its scale in silence.
  final double restScale;

  /// What the loudest sound adds to the scale.
  final double levelScale;

  /// How many times a second a point finds a new place in silence.
  final double idleSpeed;

  /// What the loudest sound adds to [idleSpeed].
  final double levelSpeed;

  /// A louder level is reached in this many milliseconds.
  final double rise;

  /// A quieter level is reached in this many milliseconds.
  final double fall;

  /// How much faster the fastest point is than the slowest, as a share.
  final double speedSpread;

  /// How far a point strays along the line, as a share of the way to the next
  /// one.
  final double wobble;

  @override
  List<Object?> get props => [
    points,
    minRadius,
    maxRadius,
    alpha,
    restScale,
    levelScale,
    idleSpeed,
    levelSpeed,
    rise,
    fall,
    speedSpread,
    wobble,
  ];
}

/// The lock over the button: a pill that rises with the finger and shortens,
/// and stays as the pause once the recording is locked.
///
/// Every height is measured up from the button's centre.
@immutable
final class RecordLockSpec extends Equatable {
  /// Creates a spec; the defaults are Android's.
  const RecordLockSpec({
    this.width = 36,
    this.heldTop = 124,
    this.heldLength = 64,
    this.liftedTop = 167,
    this.lockedTop = 96,
    this.lockedLength = 36,
    this.travel = 57,
    this.slack = 5,
    this.floor = 24,
    this.drop = 72,
    this.enterDrop = 30,
    this.leaveDrop = 24,
    this.tilt = 9,
    this.snapTilt = 15,
    this.glyphScale = 1,
    this.glyphDrop = 6,
    this.heldGlyphRise = 8,
    this.chevron = const Size(10, 4),
    this.chevronStroke = 1.6,
    this.chevronInset = 17,
    this.chevronSway = 2.5,
    this.shackleSway = 1.75,
    this.rim = 0.5,
    this.shadowBlur = 8,
    this.shadowDrop = 2,
    this.hideBelow = 0.65,
    this.showAbove = 0.75,
    this.breathLift = 0,
    this.breath = const Duration(milliseconds: 10472),
  });

  /// How wide the pill is.
  final double width;

  /// The top of the pill before the finger moves.
  final double heldTop;

  /// How long it is then.
  final double heldLength;

  /// Its top where the lock closes.
  final double liftedTop;

  /// Its top once it has settled.
  final double lockedTop;

  /// How long it is from where the lock closes.
  final double lockedLength;

  /// How far up the finger closes the lock, for a gesture that goes by place.
  final double travel;

  /// How much of [travel] the finger goes before the lock moves, and the shut
  /// lock before it rests.
  final double slack;

  /// Nothing of the lock is drawn below this height: it goes behind the
  /// composer.
  final double floor;

  /// How far down it goes as it hides.
  final double drop;

  /// How far below its place it comes in from.
  final double enterDrop;

  /// How far down it goes as the button grows before a send.
  final double leaveDrop;

  /// How far the lock leans as the finger closes it, in degrees.
  final double tilt;

  /// How far it leans the other way as it snaps, in degrees.
  final double snapTilt;

  /// The size of the lock glyph, 1 for a body of 16.
  final double glyphScale;

  /// How far above the middle of the pill the body starts.
  final double glyphDrop;

  /// How much higher the glyph stands in the long pill.
  final double heldGlyphRise;

  /// The arrow under the lock; an empty one is not drawn.
  final Size chevron;

  /// The stroke of the arrow.
  final double chevronStroke;

  /// How far above the pill's bottom the arrow is.
  final double chevronInset;

  /// How far up and down the arrow sways.
  final double chevronSway;

  /// How far the shackle rises with the arrow.
  final double shackleSway;

  /// The width of the hairline around the pill.
  final double rim;

  /// The blur of the pill's shadow.
  final double shadowBlur;

  /// How far down the shadow falls.
  final double shadowDrop;

  /// The lock hides where a slide to cancel leaves less than this of the way.
  final double hideBelow;

  /// It comes back where the slide leaves more than this.
  final double showAbove;

  /// How far up the held lock breathes by itself, 0 to 1, until the pointer
  /// takes it further; 0 for a lock that waits.
  final double breathLift;

  /// How long one breath takes, there and back.
  final Duration breath;

  /// How far up the lock is with the finger at [lift] of [travel], 0 to 1.
  double liftAt(double lift) => travel <= slack
      ? lift.clamp(0.0, 1.0)
      : ((lift * travel - slack) / (travel - slack)).clamp(0.0, 1.0);

  /// Where the lock is that has breathed for [breathing] with the pointer at
  /// [lift].
  double breathAt(double lift, Duration breathing) {
    if (breathLift <= 0 || breath <= Duration.zero) return lift;
    final t = breathing.inMicroseconds / breath.inMicroseconds;
    return lift + (breathLift - lift) * (1 - math.cos(2 * math.pi * t)) / 2;
  }

  /// A copy with the given values replaced.
  RecordLockSpec copyWith({
    double? width,
    double? heldTop,
    double? heldLength,
    double? liftedTop,
    double? lockedTop,
    double? lockedLength,
    double? travel,
    double? slack,
    double? floor,
    double? drop,
    double? enterDrop,
    double? leaveDrop,
    double? tilt,
    double? snapTilt,
    double? glyphScale,
    double? glyphDrop,
    double? heldGlyphRise,
    Size? chevron,
    double? chevronStroke,
    double? chevronInset,
    double? chevronSway,
    double? shackleSway,
    double? rim,
    double? shadowBlur,
    double? shadowDrop,
    double? hideBelow,
    double? showAbove,
    double? breathLift,
    Duration? breath,
  }) => RecordLockSpec(
    width: width ?? this.width,
    heldTop: heldTop ?? this.heldTop,
    heldLength: heldLength ?? this.heldLength,
    liftedTop: liftedTop ?? this.liftedTop,
    lockedTop: lockedTop ?? this.lockedTop,
    lockedLength: lockedLength ?? this.lockedLength,
    travel: travel ?? this.travel,
    slack: slack ?? this.slack,
    floor: floor ?? this.floor,
    drop: drop ?? this.drop,
    enterDrop: enterDrop ?? this.enterDrop,
    leaveDrop: leaveDrop ?? this.leaveDrop,
    tilt: tilt ?? this.tilt,
    snapTilt: snapTilt ?? this.snapTilt,
    glyphScale: glyphScale ?? this.glyphScale,
    glyphDrop: glyphDrop ?? this.glyphDrop,
    heldGlyphRise: heldGlyphRise ?? this.heldGlyphRise,
    chevron: chevron ?? this.chevron,
    chevronStroke: chevronStroke ?? this.chevronStroke,
    chevronInset: chevronInset ?? this.chevronInset,
    chevronSway: chevronSway ?? this.chevronSway,
    shackleSway: shackleSway ?? this.shackleSway,
    rim: rim ?? this.rim,
    shadowBlur: shadowBlur ?? this.shadowBlur,
    shadowDrop: shadowDrop ?? this.shadowDrop,
    hideBelow: hideBelow ?? this.hideBelow,
    showAbove: showAbove ?? this.showAbove,
    breathLift: breathLift ?? this.breathLift,
    breath: breath ?? this.breath,
  );

  @override
  List<Object?> get props => [
    width,
    heldTop,
    heldLength,
    liftedTop,
    lockedTop,
    lockedLength,
    travel,
    slack,
    floor,
    drop,
    enterDrop,
    leaveDrop,
    tilt,
    snapTilt,
    glyphScale,
    glyphDrop,
    heldGlyphRise,
    chevron,
    chevronStroke,
    chevronInset,
    chevronSway,
    shackleSway,
    rim,
    shadowBlur,
    shadowDrop,
    hideBelow,
    showAbove,
    breathLift,
    breath,
  ];
}

/// What a locked recording has in the row, and where.
enum RecordRowForm {
  /// The dot, the time, and in the middle the words that tell to slide, which
  /// become the cancel action.
  slide,

  /// The words tell where to let go; the cancel action takes their place once
  /// the recording is locked.
  release,

  /// No words: a bin first, then a pill with the dot, the bars of the voice
  /// and the time, and the pause last.
  bar,
}

/// The time of a recording as text.
@immutable
final class RecordTimeFormat extends Equatable {
  /// A time with [fractionDigits] of a second after [separator].
  const RecordTimeFormat({this.fractionDigits = 1, this.separator = ','})
    : assert(
        fractionDigits >= 0 && fractionDigits <= 2,
        'a time has at most hundredths',
      );

  /// How many digits of the second's fraction are shown, 0 to 2.
  final int fractionDigits;

  /// What stands before them.
  final String separator;

  /// [time] as `m:ss`, or `h:mm:ss` from an hour on, and the fraction.
  String format(Duration time) {
    String two(int n) => n.toString().padLeft(2, '0');
    final hours = time.inHours;
    final minutes = time.inMinutes % 60;
    final seconds = two(time.inSeconds % 60);
    final whole = hours > 0
        ? '$hours:${two(minutes)}:$seconds'
        : '$minutes:$seconds';
    if (fractionDigits == 0) return whole;
    final hundredths = two(time.inMilliseconds % 1000 ~/ 10);
    return '$whole$separator${hundredths.substring(0, fractionDigits)}';
  }

  @override
  List<Object?> get props => [fractionDigits, separator];
}

/// The parts of [RecordRowForm.bar]: a button at each end and between them a
/// tinted pill with the dot, the bars of the voice and the time.
@immutable
final class RecordBarSpec extends Equatable {
  /// Creates a spec; the defaults are the web's.
  const RecordBarSpec({
    this.buttonSize = 40,
    this.iconSize = 24,
    this.binIcon = ChromeIconId.delete,
    this.pauseIcon = ChromeIconId.pause,
    this.gap = 4,
    this.pillHeight = 40,
    this.pillRadius = 24,
    this.pillStart = 8,
    this.pillEnd = 12,
    this.pillGap = 10,
    this.dotRoom = 24,
    this.timeWidth = 48,
    this.wave = const RecordLiveWaveSpec(),
  });

  /// The side of the bin and of the pause.
  final double buttonSize;

  /// The side of their glyphs.
  final double iconSize;

  /// The glyph of the bin.
  final ChromeIconId binIcon;

  /// The glyph of the pause.
  final ChromeIconId pauseIcon;

  /// How far the pill is from both.
  final double gap;

  /// How high the pill is.
  final double pillHeight;

  /// The radius of its corners.
  final double pillRadius;

  /// How far the dot's room is from the start of the pill.
  final double pillStart;

  /// How far the time is from the end of the pill.
  final double pillEnd;

  /// How far the parts in the pill are from each other.
  final double pillGap;

  /// How wide the room of the dot is.
  final double dotRoom;

  /// The least room of the time, which ends with it.
  final double timeWidth;

  /// The bars of the voice; null for none.
  final RecordLiveWaveSpec? wave;

  /// A copy with the given values replaced. [withoutWave] takes the bars away.
  RecordBarSpec copyWith({
    double? buttonSize,
    double? iconSize,
    ChromeIconId? binIcon,
    ChromeIconId? pauseIcon,
    double? gap,
    double? pillHeight,
    double? pillRadius,
    double? pillStart,
    double? pillEnd,
    double? pillGap,
    double? dotRoom,
    double? timeWidth,
    RecordLiveWaveSpec? wave,
    bool withoutWave = false,
  }) => RecordBarSpec(
    buttonSize: buttonSize ?? this.buttonSize,
    iconSize: iconSize ?? this.iconSize,
    binIcon: binIcon ?? this.binIcon,
    pauseIcon: pauseIcon ?? this.pauseIcon,
    gap: gap ?? this.gap,
    pillHeight: pillHeight ?? this.pillHeight,
    pillRadius: pillRadius ?? this.pillRadius,
    pillStart: pillStart ?? this.pillStart,
    pillEnd: pillEnd ?? this.pillEnd,
    pillGap: pillGap ?? this.pillGap,
    dotRoom: dotRoom ?? this.dotRoom,
    timeWidth: timeWidth ?? this.timeWidth,
    wave: withoutWave ? null : wave ?? this.wave,
  );

  @override
  List<Object?> get props => [
    buttonSize,
    iconSize,
    binIcon,
    pauseIcon,
    gap,
    pillHeight,
    pillRadius,
    pillStart,
    pillEnd,
    pillGap,
    dotRoom,
    timeWidth,
    wave,
  ];
}

/// The row the composer shows while a recording runs.
@immutable
final class RecordRowSpec extends Equatable {
  /// Creates a spec; the defaults are Android's.
  const RecordRowSpec({
    this.form = RecordRowForm.slide,
    this.height = 44,
    this.dotCentre = 27,
    this.dotRadius = 5,
    this.dotLowScale = 0.85,
    this.dotLowAlpha = 0.6,
    this.dotGlow = 0.16,
    this.dotPeriod = const Duration(milliseconds: 1300),
    this.timeStart = 47,
    this.timeSize = 14,
    this.timeWeight = FontWeight.w700,
    this.timeFormat = const RecordTimeFormat(),
    this.timeRoll = 15,
    this.hintStart = 45,
    this.hintSize = 15,
    this.hintGap = 21,
    this.hintClearance = 4,
    this.hintSway = 6,
    this.hintSlideShare = 0.25,
    this.hintKeepsWord = true,
    this.arrow = const Size(4, 10),
    this.arrowStroke = 1.6,
    this.arrowGap = 10,
    this.compactWidth = 320,
    this.compactHintSize = 13,
    this.cancelSize = 15,
    this.cancelWeight = FontWeight.w700,
    this.cancelPadding = 16,
    this.cancelInkRadius = 60,
    this.cancelInk = 0.1,
    this.swapShift = 12,
    this.swapScale = 1,
    this.bar = const RecordBarSpec(),
  });

  /// What it consists of.
  final RecordRowForm form;

  /// How tall it is.
  final double height;

  /// Where the dot's centre is from the start; of a bar it is where the dot of
  /// a sent recording goes, over the one in the pill.
  final double dotCentre;

  /// The dot's radius.
  final double dotRadius;

  /// The dot's scale at the low of its breath.
  final double dotLowScale;

  /// The dot's opacity at the low of its breath.
  final double dotLowAlpha;

  /// The opacity of the glow around the dot at the high of its breath.
  final double dotGlow;

  /// How long a breath takes.
  final Duration dotPeriod;

  /// Where the time starts.
  final double timeStart;

  /// The size of the time.
  final double timeSize;

  /// The weight of the time.
  final FontWeight timeWeight;

  /// How the time is written.
  final RecordTimeFormat timeFormat;

  /// How far a changed digit rolls; 0 for none.
  final double timeRoll;

  /// Where the room of the words starts; they are centred from here to the
  /// row's end.
  final double hintStart;

  /// The size of the words.
  final double hintSize;

  /// How far right of the middle the words stand, for the arrow.
  final double hintGap;

  /// How close to the time the words may come before they are cut.
  final double hintClearance;

  /// How far the words sway.
  final double hintSway;

  /// How far a slide to cancel takes them, as a share of their room.
  final double hintSlideShare;

  /// Whether the cancel action starts from its own word in the words that
  /// tell to slide, where they contain it.
  final bool hintKeepsWord;

  /// The arrow before the words; an empty one is not drawn.
  final Size arrow;

  /// The stroke of the arrow.
  final double arrowStroke;

  /// How far before the words the arrow is.
  final double arrowGap;

  /// The words take [compactHintSize] and stand still in a window this wide
  /// or narrower.
  final double compactWidth;

  /// See [compactWidth].
  final double compactHintSize;

  /// The size of the cancel action.
  final double cancelSize;

  /// The weight of the cancel action.
  final FontWeight cancelWeight;

  /// How far around the cancel action a tap still counts.
  final double cancelPadding;

  /// The radius of its press feedback.
  final double cancelInkRadius;

  /// The opacity of its press feedback, in its own colour.
  final double cancelInk;

  /// How far the words and the action pass each other where the action has no
  /// word to start from.
  final double swapShift;

  /// The scale they come from and go to there.
  final double swapScale;

  /// The parts of [RecordRowForm.bar]; the other forms have none.
  final RecordBarSpec bar;

  /// The size of the words in a window [width] wide.
  double hintSizeIn(double width) =>
      width <= compactWidth ? compactHintSize : hintSize;

  /// A copy with the given values replaced.
  RecordRowSpec copyWith({
    RecordRowForm? form,
    double? height,
    double? dotCentre,
    double? dotRadius,
    double? dotLowScale,
    double? dotLowAlpha,
    double? dotGlow,
    Duration? dotPeriod,
    double? timeStart,
    double? timeSize,
    FontWeight? timeWeight,
    RecordTimeFormat? timeFormat,
    double? timeRoll,
    double? hintStart,
    double? hintSize,
    double? hintGap,
    double? hintClearance,
    double? hintSway,
    double? hintSlideShare,
    bool? hintKeepsWord,
    Size? arrow,
    double? arrowStroke,
    double? arrowGap,
    double? compactWidth,
    double? compactHintSize,
    double? cancelSize,
    FontWeight? cancelWeight,
    double? cancelPadding,
    double? cancelInkRadius,
    double? cancelInk,
    double? swapShift,
    double? swapScale,
    RecordBarSpec? bar,
  }) => RecordRowSpec(
    form: form ?? this.form,
    height: height ?? this.height,
    dotCentre: dotCentre ?? this.dotCentre,
    dotRadius: dotRadius ?? this.dotRadius,
    dotLowScale: dotLowScale ?? this.dotLowScale,
    dotLowAlpha: dotLowAlpha ?? this.dotLowAlpha,
    dotGlow: dotGlow ?? this.dotGlow,
    dotPeriod: dotPeriod ?? this.dotPeriod,
    timeStart: timeStart ?? this.timeStart,
    timeSize: timeSize ?? this.timeSize,
    timeWeight: timeWeight ?? this.timeWeight,
    timeFormat: timeFormat ?? this.timeFormat,
    timeRoll: timeRoll ?? this.timeRoll,
    hintStart: hintStart ?? this.hintStart,
    hintSize: hintSize ?? this.hintSize,
    hintGap: hintGap ?? this.hintGap,
    hintClearance: hintClearance ?? this.hintClearance,
    hintSway: hintSway ?? this.hintSway,
    hintSlideShare: hintSlideShare ?? this.hintSlideShare,
    hintKeepsWord: hintKeepsWord ?? this.hintKeepsWord,
    arrow: arrow ?? this.arrow,
    arrowStroke: arrowStroke ?? this.arrowStroke,
    arrowGap: arrowGap ?? this.arrowGap,
    compactWidth: compactWidth ?? this.compactWidth,
    compactHintSize: compactHintSize ?? this.compactHintSize,
    cancelSize: cancelSize ?? this.cancelSize,
    cancelWeight: cancelWeight ?? this.cancelWeight,
    cancelPadding: cancelPadding ?? this.cancelPadding,
    cancelInkRadius: cancelInkRadius ?? this.cancelInkRadius,
    cancelInk: cancelInk ?? this.cancelInk,
    swapShift: swapShift ?? this.swapShift,
    swapScale: swapScale ?? this.swapScale,
    bar: bar ?? this.bar,
  );

  @override
  List<Object?> get props => [
    form,
    height,
    dotCentre,
    dotRadius,
    dotLowScale,
    dotLowAlpha,
    dotGlow,
    dotPeriod,
    timeStart,
    timeSize,
    timeWeight,
    timeFormat,
    timeRoll,
    hintStart,
    hintSize,
    hintGap,
    hintClearance,
    hintSway,
    hintSlideShare,
    hintKeepsWord,
    arrow,
    arrowStroke,
    arrowGap,
    compactWidth,
    compactHintSize,
    cancelSize,
    cancelWeight,
    cancelPadding,
    cancelInkRadius,
    cancelInk,
    swapShift,
    swapScale,
    bar,
  ];
}

/// How a cancelled recording goes.
enum RecordCancelForm {
  /// The button crumbles, and its grains fly into a bin the dot has become.
  dust,

  /// The dot becomes a bin that shuts, and the button shrinks away.
  bin,

  /// The button shrinks away and the row fades.
  shrink,
}

/// When each part of the control moves, and on what curve.
@immutable
final class RecordMotion extends Equatable {
  /// Creates a motion; the defaults are Android's.
  const RecordMotion({
    this.enter = const MotionSpec(Duration(milliseconds: 300), decelerate),
    this.rowEnter = const MotionSpec(Duration(milliseconds: 150), decelerate),
    this.rowEnterShift = 20,
    this.wavesEnter = const MotionSpec(
      Duration(milliseconds: 208),
      Curves.easeOut,
    ),
    this.lockHide = const Duration(milliseconds: 240),
    this.sway = const Duration(milliseconds: 2000),
    this.snap = const MotionSpec(Duration(milliseconds: 250), quint),
    this.settleDelay = const Duration(milliseconds: 100),
    this.settle = const MotionSpec(
      Duration(milliseconds: 350),
      accelerateDecelerate,
    ),
    this.slideBack = const MotionSpec(
      Duration(milliseconds: 200),
      accelerateDecelerate,
    ),
    this.toCancel = const MotionSpec(
      Duration(milliseconds: 300),
      accelerateDecelerate,
    ),
    this.iconSwap = const MotionSpec(
      Duration(milliseconds: 150),
      Curves.linear,
    ),
    this.timeRoll = const Duration(milliseconds: 116),
    this.leave = const Duration(milliseconds: 360),
    this.rowLeave = const MotionSpec(
      Duration(milliseconds: 150),
      accelerateDecelerate,
    ),
    this.rowSendShift = 40,
    this.rowCancelShift = -6,
    this.buttonBackDelay = const Duration(milliseconds: 200),
    this.buttonBack = const MotionSpec(
      Duration(milliseconds: 150),
      accelerateDecelerate,
    ),
    this.cancelBackDelay = const Duration(milliseconds: 60),
    this.cancelBack = const MotionSpec(
      Duration(milliseconds: 200),
      Curves.easeOut,
    ),
    this.buttonBackScale = 0.6,
    this.leadingBackScale = 0,
    this.fieldBackDelay = const Duration(milliseconds: 150),
    this.fieldBack = const MotionSpec(
      Duration(milliseconds: 200),
      accelerateDecelerate,
    ),
    this.fieldAfterCancel = const MotionSpec(
      Duration(milliseconds: 320),
      Curves.easeOut,
    ),
    this.cancel = RecordCancelForm.dust,
    this.cancelLeave = const MotionSpec(
      Duration(milliseconds: 160),
      Curves.easeOut,
    ),
    this.binMorph = const Duration(milliseconds: 240),
    this.binTilt = 12,
    this.binTurn = 20,
    this.binSwap = const Duration(milliseconds: 260),
    this.takesBack = true,
    this.takesBackWithin = const Duration(milliseconds: 300),
    this.takeBack = const MotionSpec(
      Duration(milliseconds: 150),
      accelerateDecelerate,
    ),
  });

  /// The curve a finger's fling slows on.
  static const Curve decelerate = Curves.decelerate;

  /// Slow at both ends, as a cosine.
  static const Curve accelerateDecelerate = _AccelerateDecelerate();

  /// Fast, then a long rest.
  static const Curve quint = Cubic(0.23, 1, 0.32, 1);

  /// The circle and the lock come in.
  final MotionSpec enter;

  /// The row comes in.
  final MotionSpec rowEnter;

  /// How far the time and the words come from.
  final double rowEnterShift;

  /// The waves grow to their size.
  final MotionSpec wavesEnter;

  /// The lock hides under a slide to cancel, or comes back.
  final Duration lockHide;

  /// One sway of the arrows, there and back.
  final Duration sway;

  /// The lock snaps shut.
  final MotionSpec snap;

  /// The shut lock waits before it goes down.
  final Duration settleDelay;

  /// The shut lock goes down and becomes the pause.
  final MotionSpec settle;

  /// The circle goes back under a finger that locked off its middle.
  final MotionSpec slideBack;

  /// The words become the cancel action.
  final MotionSpec toCancel;

  /// The glyph of the circle becomes the send.
  final MotionSpec iconSwap;

  /// A digit of the time rolls.
  final Duration timeRoll;

  /// The circle goes as the recording is sent.
  final Duration leave;

  /// The row goes.
  final MotionSpec rowLeave;

  /// How far the time and the words go as the recording is sent.
  final double rowSendShift;

  /// How far the time goes as it is cancelled.
  final double rowCancelShift;

  /// When the composer's own button comes back after a send.
  final Duration buttonBackDelay;

  /// The composer's own button comes back.
  final MotionSpec buttonBack;

  /// When the composer's own button comes back after a cancel.
  final Duration cancelBackDelay;

  /// The composer's own button comes back after a cancel.
  final MotionSpec cancelBack;

  /// The scale it comes back from after a cancel.
  final double buttonBackScale;

  /// The scale the button in the dot's place comes back from after a send.
  final double leadingBackScale;

  /// When the composer's text comes back after a send.
  final Duration fieldBackDelay;

  /// The composer's text comes back after a send.
  final MotionSpec fieldBack;

  /// The composer's text comes back after a cancel, as soon as it has its row.
  final MotionSpec fieldAfterCancel;

  /// What a cancel looks like.
  final RecordCancelForm cancel;

  /// The lock, the circle and the words go as the recording is cancelled.
  final MotionSpec cancelLeave;

  /// The dot becomes the bin.
  final Duration binMorph;

  /// How far the open bin leans to what flies in, in degrees.
  final double binTilt;

  /// How far the bin turns as the composer's own button takes its place, in
  /// degrees.
  final double binTurn;

  /// The composer's own button takes the bin's place.
  final Duration binSwap;

  /// Whether a recording that was too short to keep, or was cancelled within
  /// [takesBackWithin], goes the way it came, with no [cancel].
  final bool takesBack;

  /// A recording cancelled this soon after the control came is taken back.
  final Duration takesBackWithin;

  /// All of the control goes at once, and the composer comes back.
  final MotionSpec takeBack;

  /// When a recording that is taken back gives the composer its row: half way.
  Duration get rowTakenBack => takeBack.duration ~/ 2;

  /// How far the row of one has gone, [time] after it was taken back, and how
  /// far the composer's text has come in its place.
  ({double row, double field}) takesRowBack(Duration time) {
    final half = rowTakenBack;
    double on(Duration time) => half <= Duration.zero
        ? (time < Duration.zero ? 0 : 1)
        : takeBack.curve.transform(
            (time.inMicroseconds / half.inMicroseconds).clamp(0.0, 1.0),
          );
    return (row: on(time), field: on(time - half));
  }

  /// A copy with the given values replaced.
  RecordMotion copyWith({
    MotionSpec? enter,
    MotionSpec? rowEnter,
    double? rowEnterShift,
    MotionSpec? wavesEnter,
    Duration? lockHide,
    Duration? sway,
    MotionSpec? snap,
    Duration? settleDelay,
    MotionSpec? settle,
    MotionSpec? slideBack,
    MotionSpec? toCancel,
    MotionSpec? iconSwap,
    Duration? timeRoll,
    Duration? leave,
    MotionSpec? rowLeave,
    double? rowSendShift,
    double? rowCancelShift,
    Duration? buttonBackDelay,
    MotionSpec? buttonBack,
    Duration? cancelBackDelay,
    MotionSpec? cancelBack,
    double? buttonBackScale,
    double? leadingBackScale,
    Duration? fieldBackDelay,
    MotionSpec? fieldBack,
    MotionSpec? fieldAfterCancel,
    RecordCancelForm? cancel,
    MotionSpec? cancelLeave,
    Duration? binMorph,
    double? binTilt,
    double? binTurn,
    Duration? binSwap,
    bool? takesBack,
    Duration? takesBackWithin,
    MotionSpec? takeBack,
  }) => RecordMotion(
    enter: enter ?? this.enter,
    rowEnter: rowEnter ?? this.rowEnter,
    rowEnterShift: rowEnterShift ?? this.rowEnterShift,
    wavesEnter: wavesEnter ?? this.wavesEnter,
    lockHide: lockHide ?? this.lockHide,
    sway: sway ?? this.sway,
    snap: snap ?? this.snap,
    settleDelay: settleDelay ?? this.settleDelay,
    settle: settle ?? this.settle,
    slideBack: slideBack ?? this.slideBack,
    toCancel: toCancel ?? this.toCancel,
    iconSwap: iconSwap ?? this.iconSwap,
    timeRoll: timeRoll ?? this.timeRoll,
    leave: leave ?? this.leave,
    rowLeave: rowLeave ?? this.rowLeave,
    rowSendShift: rowSendShift ?? this.rowSendShift,
    rowCancelShift: rowCancelShift ?? this.rowCancelShift,
    buttonBackDelay: buttonBackDelay ?? this.buttonBackDelay,
    buttonBack: buttonBack ?? this.buttonBack,
    cancelBackDelay: cancelBackDelay ?? this.cancelBackDelay,
    cancelBack: cancelBack ?? this.cancelBack,
    buttonBackScale: buttonBackScale ?? this.buttonBackScale,
    leadingBackScale: leadingBackScale ?? this.leadingBackScale,
    fieldBackDelay: fieldBackDelay ?? this.fieldBackDelay,
    fieldBack: fieldBack ?? this.fieldBack,
    fieldAfterCancel: fieldAfterCancel ?? this.fieldAfterCancel,
    cancel: cancel ?? this.cancel,
    cancelLeave: cancelLeave ?? this.cancelLeave,
    binMorph: binMorph ?? this.binMorph,
    binTilt: binTilt ?? this.binTilt,
    binTurn: binTurn ?? this.binTurn,
    binSwap: binSwap ?? this.binSwap,
    takesBack: takesBack ?? this.takesBack,
    takesBackWithin: takesBackWithin ?? this.takesBackWithin,
    takeBack: takeBack ?? this.takeBack,
  );

  @override
  List<Object?> get props => [
    enter,
    rowEnter,
    rowEnterShift,
    wavesEnter,
    lockHide,
    sway,
    snap,
    settleDelay,
    settle,
    slideBack,
    toCancel,
    iconSwap,
    timeRoll,
    leave,
    rowLeave,
    rowSendShift,
    rowCancelShift,
    buttonBackDelay,
    buttonBack,
    cancelBackDelay,
    cancelBack,
    buttonBackScale,
    leadingBackScale,
    fieldBackDelay,
    fieldBack,
    fieldAfterCancel,
    cancel,
    cancelLeave,
    binMorph,
    binTilt,
    binTurn,
    binSwap,
    takesBack,
    takesBackWithin,
    takeBack,
  ];
}

final class _AccelerateDecelerate extends Curve {
  const _AccelerateDecelerate();

  @override
  double transformInternal(double t) => 0.5 - math.cos(math.pi * t) / 2;
}

/// The whole look and motion of the record control as plain values: a preset
/// per platform, each of whose parts a host replaces with [copyWith].
///
/// Colours are not here: they are `RecordTokens` of the chrome theme. Whole
/// parts are replaced by the builders of `ChatRecordRow` and
/// `ChatRecordButton`.
@immutable
final class ChatRecordStyle extends Equatable {
  /// Creates a style; the defaults are Android's, without waves.
  const ChatRecordStyle({
    this.circle = const RecordCircleSpec(),
    this.waves = const [],
    this.lock = const RecordLockSpec(),
    this.row = const RecordRowSpec(),
    this.motion = const RecordMotion(),
    this.round = const RecordRoundSpec(),
    this.hint = const RecordHintSpec(),
    this.preview = RecordPreviewSpec.android,
    this.flight = RecordFlightSpec.android,
    this.levelKinds = const {RecordKind.voice},
    this.transcript = const RecordTranscriptSpec(),
    this.comesAtStart = true,
  });

  /// The preset of [platform].
  static ChatRecordStyle of(SoundPlatform platform) => switch (platform) {
    SoundPlatform.android => android,
    SoundPlatform.ios => ios,
    SoundPlatform.desktop => desktop,
    SoundPlatform.web => web,
  };

  /// Android: a circle that grows with the voice, two waves around it, a pill
  /// with a lock over it, and a cancelled button that crumbles into a bin.
  static const ChatRecordStyle android = ChatRecordStyle(
    waves: [
      RecordWaveSpec(
        points: 12,
        minRadius: 50,
        maxRadius: 57.2,
        alpha: 0.3,
        restScale: 0.878,
        levelScale: 1.4,
        idleSpeed: 0.816,
        levelSpeed: 8.45,
        rise: 205,
        fall: 275,
      ),
      RecordWaveSpec(
        points: 11,
        minRadius: 47,
        maxRadius: 56,
        alpha: 0.15,
        restScale: 0.926,
        levelScale: 1.4,
        idleSpeed: 0.816,
        levelSpeed: 8.53,
        rise: 320,
        fall: 375,
      ),
    ],
  );

  /// iOS: a larger circle that keeps its size and goes up with the finger, a
  /// long glass pill over it, hundredths in the time.
  static const ChatRecordStyle ios = ChatRecordStyle(
    circle: RecordCircleSpec(
      radius: 49.5,
      levelGrowth: 0,
      enterScale: 0.2,
      bump: 0,
      slideShare: 1,
      slideLimit: 150,
      slideScale: 0.5,
      shrinksShift: true,
      lift: 105,
      leaveGrowth: 0,
      leaveSplit: 0,
      sendIconGrowth: 0,
    ),
    waves: [
      RecordWaveSpec(
        points: 8,
        minRadius: 52,
        maxRadius: 57.2,
        alpha: 0.3,
        restScale: 1,
        levelScale: 0.673,
        idleSpeed: 0.9,
        levelSpeed: 3.1,
        rise: 158,
        fall: 158,
        speedSpread: 0,
      ),
      RecordWaveSpec(
        points: 8,
        minRadius: 57,
        maxRadius: 62.7,
        alpha: 0.15,
        restScale: 1,
        levelScale: 0.754,
        idleSpeed: 0.9,
        levelSpeed: 3.1,
        rise: 158,
        fall: 158,
        speedSpread: 0,
      ),
    ],
    lock: RecordLockSpec(
      width: 40,
      heldTop: 158,
      heldLength: 72,
      liftedTop: 223,
      lockedTop: 122,
      lockedLength: 40,
      travel: 105,
      slack: 0,
      drop: 100,
      enterDrop: 0,
      leaveDrop: 100,
      tilt: 0,
      snapTilt: 0,
    ),
    row: RecordRowSpec(
      dotCentre: 21,
      dotLowScale: 1,
      dotLowAlpha: 0,
      dotGlow: 0,
      dotPeriod: Duration(milliseconds: 1000),
      timeStart: 34,
      timeSize: 15,
      timeWeight: FontWeight.w400,
      timeFormat: RecordTimeFormat(fractionDigits: 2),
      timeRoll: 0,
      hintStart: 0,
      hintSize: 14,
      hintGap: 6,
      hintSlideShare: 0.5,
      hintKeepsWord: false,
      cancelSize: 17,
      cancelWeight: FontWeight.w400,
      swapShift: -22,
      swapScale: 0.25,
    ),
    comesAtStart: false,
    motion: RecordMotion(
      takesBack: false,
      enter: MotionSpec(Duration(milliseconds: 500), _springOut),
      rowEnter: MotionSpec(Duration(milliseconds: 400), RecordMotion.quint),
      rowEnterShift: 40,
      wavesEnter: MotionSpec(Duration(milliseconds: 350), Curves.easeOut),
      settle: MotionSpec(Duration(milliseconds: 200), Curves.easeInOut),
      settleDelay: Duration(milliseconds: 450),
      snap: MotionSpec(Duration(milliseconds: 200), Curves.easeInOut),
      toCancel: MotionSpec(Duration(milliseconds: 250), Curves.easeInOut),
      iconSwap: MotionSpec(Duration(milliseconds: 300), Curves.easeInOut),
      leave: Duration(milliseconds: 180),
      rowLeave: MotionSpec(Duration(milliseconds: 150), Curves.easeInOut),
      rowSendShift: 0,
      rowCancelShift: 0,
      buttonBackDelay: Duration.zero,
      fieldBackDelay: Duration.zero,
      fieldBack: MotionSpec(Duration(milliseconds: 150), Curves.easeInOut),
      fieldAfterCancel: MotionSpec(
        Duration(milliseconds: 150),
        Curves.easeInOut,
      ),
      buttonBack: MotionSpec(Duration(milliseconds: 150), Curves.easeInOut),
      buttonBackScale: 0.3,
      cancel: RecordCancelForm.bin,
      cancelLeave: MotionSpec(Duration(milliseconds: 180), Curves.easeInOut),
      binTurn: 0,
      binSwap: Duration(milliseconds: 200),
    ),
    round: RecordRoundSpec(
      margin: 12,
      largest: 369,
      lowRatio: 0,
      middle: 0.4,
      top: 24,
      bottom: 0,
      ringOffset: -4,
      ringWidth: 4,
      ringAlpha: 0.6,
      trackAlpha: 0,
      sheenWidth: 200,
      sheenEdge: 3,
      zoomArea: RecordZoomArea.stage,
      light: RecordLightSpec.ios,
      camera: RecordCameraSpec(
        size: 40,
        iconSize: 30,
        gap: 11,
        start: 8,
        bottom: 8,
        isJoined: false,
      ),
      motion: RecordRoundMotion(
        enter: MotionSpec(Duration(milliseconds: 500), _springSoft),
        enterScale: 1,
        enterShift: 1,
        enterFades: false,
        leave: MotionSpec(Duration(milliseconds: 250), Curves.easeInOut),
        leaveScale: 1,
        leaveShift: 0,
        leaveAside: null,
        veil: MotionSpec(Duration(milliseconds: 400), Curves.easeInOut),
        unveil: MotionSpec(Duration(milliseconds: 250), Curves.easeInOut),
        uncover: MotionSpec(Duration(milliseconds: 200), Curves.easeInOut),
        sheen: Duration(milliseconds: 1000),
        sheenRest: Duration.zero,
        flip: null,
        lightOn: MotionSpec(Duration(milliseconds: 200), Curves.easeInOut),
        lightOff: MotionSpec(Duration(milliseconds: 200), Curves.easeInOut),
        flight: MediaSendFlightPolicy(
          duration: Duration(milliseconds: 300),
          horizontalCurve: Cubic(0.199, 0.011, 0.279, 0.91),
          verticalCurve: Cubic(0.23, 1, 0.32, 1),
        ),
      ),
    ),
    preview: RecordPreviewSpec.ios,
    flight: RecordFlightSpec.ios,
  );

  /// The desktop: a small circle that turns red outside the bar, a round lock
  /// that stays in place, and words that tell where to let go.
  static const ChatRecordStyle desktop = ChatRecordStyle(
    levelKinds: {RecordKind.voice, RecordKind.round},
    circle: RecordCircleSpec(
      radius: 23,
      levelGrowth: 14,
      levelRise: 265,
      bump: 0,
      slideShare: 0,
      slideLimit: 0,
      slideScale: 1,
      leaveGrowth: 0,
      leaveSplit: 0,
      sendIconGrowth: 0,
      warnsOutside: true,
    ),
    waves: [
      RecordWaveSpec(
        points: 9,
        minRadius: 40,
        maxRadius: 47,
        alpha: 0.298,
        restScale: 0.605,
        levelScale: 0.395,
        idleSpeed: 0.816,
        levelSpeed: 5.1,
        rise: 265,
        fall: 265,
      ),
      RecordWaveSpec(
        points: 12,
        minRadius: 43,
        maxRadius: 50,
        alpha: 0.298,
        restScale: 0.554,
        levelScale: 0.446,
        idleSpeed: 0.816,
        levelSpeed: 5.1,
        rise: 265,
        fall: 265,
      ),
    ],
    lock: RecordLockSpec(
      width: 40,
      heldTop: 141,
      heldLength: 92,
      liftedTop: 174,
      lockedTop: 89,
      lockedLength: 40,
      travel: 133,
      slack: 0,
      heldGlyphRise: 22,
      chevronInset: 20,
      chevronSway: 0,
      shackleSway: 0,
      tilt: 15,
      snapTilt: 0,
      drop: 133,
      enterDrop: 0,
      leaveDrop: 0,
      hideBelow: -1,
      breathLift: 0.35,
    ),
    row: RecordRowSpec(
      form: RecordRowForm.release,
      height: 46,
      dotCentre: 23,
      dotLowScale: 1,
      dotLowAlpha: 0,
      dotGlow: 0,
      dotPeriod: Duration(milliseconds: 1257),
      timeStart: 40,
      timeSize: 13,
      timeWeight: FontWeight.w400,
      timeRoll: 0,
      hintSize: 13,
      compactHintSize: 13,
      hintGap: 0,
      hintSway: 0,
      hintSlideShare: 0,
      hintKeepsWord: false,
      arrow: Size.zero,
      cancelSize: 13,
      cancelWeight: FontWeight.w600,
      cancelInkRadius: 50,
      swapShift: 0,
    ),
    comesAtStart: false,
    motion: RecordMotion(
      takesBack: false,
      enter: MotionSpec(Duration(milliseconds: 120), Curves.linear),
      rowEnter: MotionSpec(Duration(milliseconds: 120), Curves.linear),
      rowEnterShift: 0,
      wavesEnter: MotionSpec(Duration(milliseconds: 120), Curves.linear),
      lockHide: Duration(milliseconds: 150),
      snap: MotionSpec(Duration(milliseconds: 120), Curves.linear),
      settleDelay: Duration.zero,
      settle: MotionSpec(Duration(milliseconds: 120), Curves.linear),
      toCancel: MotionSpec(Duration(milliseconds: 120), Curves.linear),
      iconSwap: MotionSpec(Duration(milliseconds: 240), Curves.linear),
      leave: Duration(milliseconds: 120),
      rowLeave: MotionSpec(Duration(milliseconds: 120), Curves.linear),
      rowSendShift: 0,
      rowCancelShift: 0,
      buttonBackDelay: Duration.zero,
      fieldBackDelay: Duration.zero,
      fieldBack: MotionSpec(Duration(milliseconds: 150), Curves.easeInOut),
      fieldAfterCancel: MotionSpec(
        Duration(milliseconds: 150),
        Curves.easeInOut,
      ),
      buttonBack: MotionSpec(Duration(milliseconds: 120), Curves.linear),
      buttonBackScale: 1,
      leadingBackScale: 1,
      cancel: RecordCancelForm.shrink,
      cancelLeave: MotionSpec(Duration(milliseconds: 120), Curves.linear),
    ),
    round: RecordRoundSpec(
      largest: 300,
      bottom: 0,
      ringOffset: 4.5,
      trackAlpha: 0,
      shadow: 24,
      sheenWidth: 232,
      sheenEdge: 1,
      isVeiled: false,
      isModal: false,
      zoomArea: null,
      camera: null,
      motion: RecordRoundMotion(
        enter: MotionSpec(Duration(milliseconds: 150), Curves.linear),
        enterScale: 0.7,
        enterShift: 0,
        leave: MotionSpec(Duration(milliseconds: 150), Curves.linear),
        leaveScale: 0.7,
        leaveShift: 0,
        leaveAside: null,
        uncover: MotionSpec(Duration(milliseconds: 150), Curves.linear),
        sheen: Duration(milliseconds: 1000),
        sheenRest: Duration.zero,
        flip: null,
        flight: null,
      ),
    ),
    preview: RecordPreviewSpec.desktop,
    flight: null,
  );

  /// The web: no circle and no lock; a bar with a bin, the voice and the time
  /// in a pill, and a pause.
  static const ChatRecordStyle web = ChatRecordStyle(
    circle: RecordCircleSpec(
      radius: 0,
      levelGrowth: 0,
      bump: 0,
      slideShare: 0,
      slideLimit: 0,
      slideScale: 1,
      leaveGrowth: 0,
      leaveSplit: 0,
      sendIconGrowth: 0,
    ),
    lock: null,
    row: RecordRowSpec(
      form: RecordRowForm.bar,
      dotCentre: 64,
      dotLowScale: 1,
      dotLowAlpha: 0.2,
      dotGlow: 0,
      dotPeriod: Duration(milliseconds: 1250),
      timeWeight: FontWeight.w400,
      timeFormat: RecordTimeFormat(fractionDigits: 2),
      timeRoll: 0,
      arrow: Size.zero,
      hintSway: 0,
    ),
    comesAtStart: false,
    motion: RecordMotion(
      takesBack: false,
      enter: MotionSpec(Duration(milliseconds: 150), Curves.ease),
      rowEnter: MotionSpec(Duration(milliseconds: 150), Curves.ease),
      rowEnterShift: 0,
      leave: Duration(milliseconds: 150),
      rowLeave: MotionSpec(Duration(milliseconds: 150), Curves.ease),
      rowSendShift: 0,
      rowCancelShift: 0,
      buttonBackDelay: Duration.zero,
      fieldBackDelay: Duration.zero,
      fieldBack: MotionSpec(Duration(milliseconds: 150), Curves.easeInOut),
      fieldAfterCancel: MotionSpec(
        Duration(milliseconds: 150),
        Curves.easeInOut,
      ),
      buttonBackScale: 1,
      leadingBackScale: 1,
      cancel: RecordCancelForm.shrink,
      cancelLeave: MotionSpec(Duration(milliseconds: 150), Curves.ease),
    ),
    round: RecordRoundSpec(
      largest: 360,
      lowShare: 0.7,
      bottom: 0,
      ringOffset: -7,
      ringWidth: 3.5,
      ringAlpha: 0.9,
      trackAlpha: 0,
      shadow: 40,
      sheenWidth: 0,
      isVeiled: false,
      isModal: false,
      comesAtStart: false,
      zoomArea: null,
      camera: null,
      motion: RecordRoundMotion(
        enter: MotionSpec(Duration(milliseconds: 200), Curves.ease),
        enterScale: 1,
        enterShift: 0,
        leave: MotionSpec(Duration(milliseconds: 200), Curves.ease),
        leaveScale: 1,
        leaveShift: 0,
        leaveAside: null,
        uncover: MotionSpec(Duration.zero, Curves.linear),
        flip: null,
        flight: MediaSendFlightPolicy(
          duration: Duration(milliseconds: 300),
          horizontalCurve: Cubic(0.23, 1, 0.32, 1),
          verticalCurve: Cubic(0.199, 0.011, 0.279, 0.91),
        ),
      ),
    ),
    preview: RecordPreviewSpec.web,
    flight: null,
  );

  /// A spring that passes its rest once and comes back.
  static const Curve _springOut = Cubic(0.34, 1.36, 0.64, 1);

  /// A spring that hardly passes its rest.
  static const Curve _springSoft = Cubic(0.3, 1.15, 0.5, 1);

  /// The circle that grows out of the button; one of no radius and no growth
  /// is not there, and the composer's own button stays.
  final RecordCircleSpec circle;

  /// The waves around it, back to front.
  final List<RecordWaveSpec> waves;

  /// Of which recordings the sound moves the circle and its waves; of another
  /// kind they stay as in silence.
  final Set<RecordKind> levelKinds;

  /// The lock over it; null for none.
  final RecordLockSpec? lock;

  /// The row in the composer.
  final RecordRowSpec row;

  /// When each part moves.
  final RecordMotion motion;

  /// The picture of a round video.
  final RecordRoundSpec round;

  /// The hint over the button.
  final RecordHintSpec hint;

  /// A recorded voice message that waits to be sent.
  final RecordPreviewSpec preview;

  /// The circle of a sent voice message flies into its row; null for one that
  /// grows and fades where it is. A round video's is `RecordRoundMotion.flight`.
  final RecordFlightSpec? flight;

  /// The words over the row, where the session writes down what is said.
  final RecordTranscriptSpec transcript;

  /// Whether the control comes as soon as a recording starts, before the
  /// microphone or the camera answers; otherwise once it records. Not before
  /// `ChatRecordState.showsStart`: never under the system's question. A round
  /// video's picture has its own: [RecordRoundSpec.comesAtStart].
  final bool comesAtStart;

  /// Whether a circle grows out of the composer's button.
  bool get hasCircle => circle.radius > 0 || circle.levelGrowth > 0;

  /// A copy with the given parts replaced. [withoutLock] takes the lock away.
  ChatRecordStyle copyWith({
    RecordCircleSpec? circle,
    List<RecordWaveSpec>? waves,
    Set<RecordKind>? levelKinds,
    RecordLockSpec? lock,
    bool withoutLock = false,
    RecordRowSpec? row,
    RecordMotion? motion,
    RecordRoundSpec? round,
    RecordHintSpec? hint,
    RecordPreviewSpec? preview,
    RecordFlightSpec? flight,
    bool withoutFlight = false,
    RecordTranscriptSpec? transcript,
    bool? comesAtStart,
  }) => ChatRecordStyle(
    circle: circle ?? this.circle,
    waves: waves ?? this.waves,
    levelKinds: levelKinds ?? this.levelKinds,
    lock: withoutLock ? null : lock ?? this.lock,
    row: row ?? this.row,
    motion: motion ?? this.motion,
    round: round ?? this.round,
    hint: hint ?? this.hint,
    preview: preview ?? this.preview,
    flight: withoutFlight ? null : flight ?? this.flight,
    transcript: transcript ?? this.transcript,
    comesAtStart: comesAtStart ?? this.comesAtStart,
  );

  @override
  List<Object?> get props => [
    circle,
    waves,
    levelKinds,
    lock,
    row,
    motion,
    round,
    hint,
    preview,
    flight,
    transcript,
    comesAtStart,
  ];
}
