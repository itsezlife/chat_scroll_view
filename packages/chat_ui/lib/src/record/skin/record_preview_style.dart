import 'package:chat_ui/src/record/skin/record_round_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// What the trim line of a voice message is made of: its bars, the grip of
/// its handles and the time in the middle.
@immutable
final class RecordTrimWaveSpec extends Equatable {
  /// Creates a spec; the defaults are Android's.
  const RecordTrimWaveSpec({
    this.barPitch = 4,
    this.barWidth = 2,
    this.fewestBars = 12,
    this.barLow = 2,
    this.barHigh = 13,
    this.pad = 4,
    this.gripWidth = 1.6,
    this.gripHeight = 10,
    this.gripGrowth = 0.2,
    this.cutsToDust = true,
    this.cutAlpha = 0,
    this.chipHeight = 22,
    this.chipSmall = 24,
    this.chipStart = 7,
    this.glyphSize = 12,
    this.chipGap = 5,
    this.chipEnd = 9,
    this.chipRoom = 8,
    this.chipLeast = 6,
    this.fontSize = 14,
    this.fontWeight = FontWeight.w700,
    this.press = 0.06,
    this.isTapTarget = true,
    this.playIcon = ChromeIconId.play,
    this.pauseIcon = ChromeIconId.pause,
    this.cut = const Duration(milliseconds: 250),
    this.uncut = const Duration(milliseconds: 300),
    this.played = const MotionSpec(
      Duration(milliseconds: 260),
      Cubic(0.23, 1, 0.32, 1),
    ),
    this.grip = const MotionSpec(
      Duration(milliseconds: 200),
      Cubic(0.23, 1, 0.32, 1),
    ),
    this.pressed = const MotionSpec(
      Duration(milliseconds: 220),
      Cubic(0.23, 1, 0.32, 1),
    ),
    this.fold = const MotionSpec(
      Duration(milliseconds: 260),
      Cubic(0.23, 1, 0.32, 1),
    ),
    this.fade = const MotionSpec(Duration(milliseconds: 160), Curves.easeOut),
    this.roll = const MotionSpec(
      Duration(milliseconds: 260),
      Cubic(0.23, 1, 0.32, 1),
    ),
  });

  /// The width of the time around words [text] wide.
  double chipWidth(double text) =>
      chipStart + glyphSize + chipGap + text + chipEnd;

  /// From one bar to the next.
  final double barPitch;

  /// The width of a bar.
  final double barWidth;

  /// No fewer bars than this, however narrow the line.
  final int fewestBars;

  /// The height of the quietest bar.
  final double barLow;

  /// The height of the loudest one.
  final double barHigh;

  /// Between the bars and a handle.
  final double pad;

  /// The width of the line in the middle of a handle.
  final double gripWidth;

  /// Its height.
  final double gripHeight;

  /// How much higher it is while the handle is dragged, as a share.
  final double gripGrowth;

  /// Whether a bar that is cut off falls into grains, which then float where it
  /// was; otherwise it only fades to [cutAlpha].
  final bool cutsToDust;

  /// The opacity a bar keeps outside the kept part.
  final double cutAlpha;

  /// The height of the time.
  final double chipHeight;

  /// Its width while only the glyph fits.
  final double chipSmall;

  /// Before the glyph.
  final double chipStart;

  /// The glyph that plays or holds the take.
  final double glyphSize;

  /// Between the glyph and the time.
  final double chipGap;

  /// After the time.
  final double chipEnd;

  /// Between the whole time and the handles; with less it shows only the glyph.
  final double chipRoom;

  /// Between that glyph and the handles; with less it goes.
  final double chipLeast;

  /// The size of the time.
  final double fontSize;

  /// Its weight.
  final FontWeight fontWeight;

  /// How much smaller it is while it is pressed.
  final double press;

  /// Whether a tap anywhere on the line plays; otherwise only one on the time.
  final bool isTapTarget;

  /// The glyph that plays.
  final ChromeIconId playIcon;

  /// The glyph that holds.
  final ChromeIconId pauseIcon;

  /// A bar goes.
  final Duration cut;

  /// It comes back.
  final Duration uncut;

  /// The bars that were heard are told from the others.
  final MotionSpec played;

  /// The grip grows.
  final MotionSpec grip;

  /// The time gives way to the finger.
  final MotionSpec pressed;

  /// The words of the time come and go.
  final MotionSpec fold;

  /// The whole of the time comes and goes.
  final MotionSpec fade;

  /// The digits roll.
  final MotionSpec roll;

  /// A copy with the given values replaced.
  RecordTrimWaveSpec copyWith({
    double? barPitch,
    double? barWidth,
    int? fewestBars,
    double? barLow,
    double? barHigh,
    double? pad,
    double? gripWidth,
    double? gripHeight,
    double? gripGrowth,
    bool? cutsToDust,
    double? cutAlpha,
    double? chipHeight,
    double? chipSmall,
    double? chipStart,
    double? glyphSize,
    double? chipGap,
    double? chipEnd,
    double? chipRoom,
    double? chipLeast,
    double? fontSize,
    FontWeight? fontWeight,
    double? press,
    bool? isTapTarget,
    ChromeIconId? playIcon,
    ChromeIconId? pauseIcon,
    Duration? cut,
    Duration? uncut,
    MotionSpec? played,
    MotionSpec? grip,
    MotionSpec? pressed,
    MotionSpec? fold,
    MotionSpec? fade,
    MotionSpec? roll,
  }) => RecordTrimWaveSpec(
    barPitch: barPitch ?? this.barPitch,
    barWidth: barWidth ?? this.barWidth,
    fewestBars: fewestBars ?? this.fewestBars,
    barLow: barLow ?? this.barLow,
    barHigh: barHigh ?? this.barHigh,
    pad: pad ?? this.pad,
    gripWidth: gripWidth ?? this.gripWidth,
    gripHeight: gripHeight ?? this.gripHeight,
    gripGrowth: gripGrowth ?? this.gripGrowth,
    cutsToDust: cutsToDust ?? this.cutsToDust,
    cutAlpha: cutAlpha ?? this.cutAlpha,
    chipHeight: chipHeight ?? this.chipHeight,
    chipSmall: chipSmall ?? this.chipSmall,
    chipStart: chipStart ?? this.chipStart,
    glyphSize: glyphSize ?? this.glyphSize,
    chipGap: chipGap ?? this.chipGap,
    chipEnd: chipEnd ?? this.chipEnd,
    chipRoom: chipRoom ?? this.chipRoom,
    chipLeast: chipLeast ?? this.chipLeast,
    fontSize: fontSize ?? this.fontSize,
    fontWeight: fontWeight ?? this.fontWeight,
    press: press ?? this.press,
    isTapTarget: isTapTarget ?? this.isTapTarget,
    playIcon: playIcon ?? this.playIcon,
    pauseIcon: pauseIcon ?? this.pauseIcon,
    cut: cut ?? this.cut,
    uncut: uncut ?? this.uncut,
    played: played ?? this.played,
    grip: grip ?? this.grip,
    pressed: pressed ?? this.pressed,
    fold: fold ?? this.fold,
    fade: fade ?? this.fade,
    roll: roll ?? this.roll,
  );

  @override
  List<Object?> get props => [
    barPitch,
    barWidth,
    fewestBars,
    barLow,
    barHigh,
    pad,
    gripWidth,
    gripHeight,
    gripGrowth,
    cutsToDust,
    cutAlpha,
    chipHeight,
    chipSmall,
    chipStart,
    glyphSize,
    chipGap,
    chipEnd,
    chipRoom,
    chipLeast,
    fontSize,
    fontWeight,
    press,
    isTapTarget,
    playIcon,
    pauseIcon,
    cut,
    uncut,
    played,
    grip,
    pressed,
    fold,
    fade,
    roll,
  ];
}

/// The bubble with both ends of the kept part, over the handle that is
/// dragged.
@immutable
final class RecordTrimBubbleSpec extends Equatable {
  /// Creates a spec; the defaults are Android's.
  const RecordTrimBubbleSpec({
    this.height = 29,
    this.padding = 11.5,
    this.fontSize = 13,
    this.tail = const Size(22, 6),
    this.tailInset = 16,
    this.gap = 4,
    this.side = 8,
    this.rim = 0.66,
    this.enterScale = 0.8,
    this.enterDrop = 6,
    this.enter = const MotionSpec(
      Duration(milliseconds: 340),
      Cubic(0.23, 1, 0.32, 1),
    ),
  });

  /// Its height.
  final double height;

  /// Before and after its words.
  final double padding;

  /// The size of the words.
  final double fontSize;

  /// The tail that points at the handle.
  final Size tail;

  /// Between the tip and an end of the bubble.
  final double tailInset;

  /// Between the tip and the line.
  final double gap;

  /// Between the bubble and a side of the screen.
  final double side;

  /// The hairline around it.
  final double rim;

  /// The size it comes from.
  final double enterScale;

  /// How far below its place it comes from.
  final double enterDrop;

  /// It comes and goes.
  final MotionSpec enter;

  /// A copy with the given values replaced.
  RecordTrimBubbleSpec copyWith({
    double? height,
    double? padding,
    double? fontSize,
    Size? tail,
    double? tailInset,
    double? gap,
    double? side,
    double? rim,
    double? enterScale,
    double? enterDrop,
    MotionSpec? enter,
  }) => RecordTrimBubbleSpec(
    height: height ?? this.height,
    padding: padding ?? this.padding,
    fontSize: fontSize ?? this.fontSize,
    tail: tail ?? this.tail,
    tailInset: tailInset ?? this.tailInset,
    gap: gap ?? this.gap,
    side: side ?? this.side,
    rim: rim ?? this.rim,
    enterScale: enterScale ?? this.enterScale,
    enterDrop: enterDrop ?? this.enterDrop,
    enter: enter ?? this.enter,
  );

  @override
  List<Object?> get props => [
    height,
    padding,
    fontSize,
    tail,
    tailInset,
    gap,
    side,
    rim,
    enterScale,
    enterDrop,
    enter,
  ];
}

/// The recording's circle as it gives up the voice message: a drop that parts
/// into the send button and the trim line.
@immutable
final class RecordDropSpec extends Equatable {
  /// Creates a spec; the defaults are Android's.
  const RecordDropSpec({
    this.duration = const Duration(milliseconds: 560),
    this.snap = 0.5,
    this.radius = 19,
    this.pull = 16,
    this.sag = 5,
    this.swell = 0.07,
    this.squash = 0.09,
    this.settle = 0.62,
  });

  /// All of it.
  final Duration duration;

  /// When the two part, as a share.
  final double snap;

  /// The radius of the send button the circle becomes.
  final double radius;

  /// How far the line is held back until they part.
  final double pull;

  /// How far the far end of the line swings after that.
  final double sag;

  /// How much the circle swings, as a share.
  final double swell;

  /// How much the line does.
  final double squash;

  /// When the circle is the button, as a share.
  final double settle;

  /// A copy with the given values replaced.
  RecordDropSpec copyWith({
    Duration? duration,
    double? snap,
    double? radius,
    double? pull,
    double? sag,
    double? swell,
    double? squash,
    double? settle,
  }) => RecordDropSpec(
    duration: duration ?? this.duration,
    snap: snap ?? this.snap,
    radius: radius ?? this.radius,
    pull: pull ?? this.pull,
    sag: sag ?? this.sag,
    swell: swell ?? this.swell,
    squash: squash ?? this.squash,
    settle: settle ?? this.settle,
  );

  @override
  List<Object?> get props => [
    duration,
    snap,
    radius,
    pull,
    sag,
    swell,
    squash,
    settle,
  ];
}

/// The button that lets the recording be opened only once, over the pause.
@immutable
final class RecordOnceSpec extends Equatable {
  /// Creates a spec; the defaults are Android's.
  const RecordOnceSpec({
    this.size = 36,
    this.gap = 12,
    this.icon = ChromeIconId.viewOnce,
    this.iconSize = 26,
    this.disc = 11.33,
    this.iconSizeOn = 0.7,
    this.morph = const Duration(milliseconds: 320),
    this.grains = const Duration(milliseconds: 380),
    this.grainCount = 12,
  });

  /// Where it stands over [pill].
  Rect rectOver(Rect pill) => Rect.fromLTWH(
    pill.center.dx - size / 2,
    pill.top - gap - size,
    size,
    size,
  );

  /// The pill it stands on.
  final double size;

  /// Between it and the pause.
  final double gap;

  /// Its glyph.
  final ChromeIconId icon;

  /// The size of the glyph.
  final double iconSize;

  /// The radius of the disc behind the glyph while it is on.
  final double disc;

  /// The size of the glyph on the disc, as a share.
  final double iconSizeOn;

  /// It is switched.
  final Duration morph;

  /// The grains fly off as it is switched on.
  final Duration grains;

  /// How many of them; 0 for none.
  final int grainCount;

  /// A copy with the given values replaced.
  RecordOnceSpec copyWith({
    double? size,
    double? gap,
    ChromeIconId? icon,
    double? iconSize,
    double? disc,
    double? iconSizeOn,
    Duration? morph,
    Duration? grains,
    int? grainCount,
  }) => RecordOnceSpec(
    size: size ?? this.size,
    gap: gap ?? this.gap,
    icon: icon ?? this.icon,
    iconSize: iconSize ?? this.iconSize,
    disc: disc ?? this.disc,
    iconSizeOn: iconSizeOn ?? this.iconSizeOn,
    morph: morph ?? this.morph,
    grains: grains ?? this.grains,
    grainCount: grainCount ?? this.grainCount,
  );

  @override
  List<Object?> get props => [
    size,
    gap,
    icon,
    iconSize,
    disc,
    iconSizeOn,
    morph,
    grains,
    grainCount,
  ];
}

/// The hints beside the buttons over the record button.
@immutable
final class RecordSideHintSpec extends Equatable {
  /// Creates a spec; the defaults are Android's.
  const RecordSideHintSpec({
    this.box = boxMetrics,
    this.arrow = const Size(7, 16),
    this.gap = 4,
    this.side = 8,
    this.shows = const Duration(milliseconds: 3500),
    this.lockDelay = const Duration(milliseconds: 200),
    this.lockLift = 0.2,
    this.enter = const MotionSpec(
      Duration(milliseconds: 350),
      Cubic(0.23, 1, 0.32, 1),
    ),
    this.enterScale = 0.75,
  });

  /// The stock box.
  static const ChromeTooltipMetrics boxMetrics = ChromeTooltipMetrics(
    padding: EdgeInsets.fromLTRB(15, 8, 8, 8),
    radius: 18,
    fontSize: 14,
    maxWidth: 236,
    maxLines: 3,
    edge: 0,
  );

  /// The box.
  final ChromeTooltipMetrics box;

  /// The arrow at its end: its length and its base.
  final Size arrow;

  /// Between the arrow and the button.
  final double gap;

  /// Between the box and the side of the screen.
  final double side;

  /// How long one stays.
  final Duration shows;

  /// How long the button is held before the hint about the lock.
  final Duration lockDelay;

  /// How far up the finger may be for that hint to stay, as a share.
  final double lockLift;

  /// One comes and goes.
  final MotionSpec enter;

  /// The size it comes from.
  final double enterScale;

  /// A copy with the given values replaced.
  RecordSideHintSpec copyWith({
    ChromeTooltipMetrics? box,
    Size? arrow,
    double? gap,
    double? side,
    Duration? shows,
    Duration? lockDelay,
    double? lockLift,
    MotionSpec? enter,
    double? enterScale,
  }) => RecordSideHintSpec(
    box: box ?? this.box,
    arrow: arrow ?? this.arrow,
    gap: gap ?? this.gap,
    side: side ?? this.side,
    shows: shows ?? this.shows,
    lockDelay: lockDelay ?? this.lockDelay,
    lockLift: lockLift ?? this.lockLift,
    enter: enter ?? this.enter,
    enterScale: enterScale ?? this.enterScale,
  );

  @override
  List<Object?> get props => [
    box,
    arrow,
    gap,
    side,
    shows,
    lockDelay,
    lockLift,
    enter,
    enterScale,
  ];
}

/// How a recorded voice message is thrown away.
enum RecordDeleteForm {
  /// Its line crumbles from the bin's side on, into the bin.
  dust,

  /// It fades.
  fade,
}

/// The look and the motion of a recorded voice message that waits to be sent.
///
/// The pause keeps its place and goes on with the recording; a round video
/// has a picture of its own, which is `RecordRoundSpec`.
@immutable
final class RecordPreviewSpec extends Equatable {
  /// Creates a spec; the defaults are Android's.
  const RecordPreviewSpec({
    this.trim = trimLine,
    this.wave = const RecordTrimWaveSpec(),
    this.bubble = const RecordTrimBubbleSpec(),
    this.drop = const RecordDropSpec(),
    this.once = const RecordOnceSpec(),
    this.sideHint = const RecordSideHintSpec(),
    this.delete = RecordDeleteForm.dust,
    this.binEnter = const MotionSpec(
      Duration(milliseconds: 120),
      Curves.easeOut,
    ),
    this.leave = const MotionSpec(Duration(milliseconds: 150), Curves.easeOut),
    this.pillLeave = const MotionSpec(
      Duration(milliseconds: 160),
      Curves.easeOut,
    ),
    this.replay,
  });

  /// Android.
  static const RecordPreviewSpec android = RecordPreviewSpec();

  /// iOS: a line inside of the field, which fades in, and the end of it
  /// played once it was cut.
  static const RecordPreviewSpec ios = RecordPreviewSpec(
    trim: RecordTrimSpec(
      height: 34,
      radius: 17,
      inset: 20,
      handleShift: 10,
      handleWidth: 16,
      grabsHandle: true,
      followsWidth: true,
      start: 47,
      end: 3,
      enter: MotionSpec(Duration(milliseconds: 300), Curves.easeInOut),
      enterDelay: Duration.zero,
    ),
    wave: RecordTrimWaveSpec(
      pad: 2,
      cutsToDust: false,
      cutAlpha: 0.4,
      chipSmall: 27,
      chipStart: 3,
      glyphSize: 21,
      chipGap: 0,
      chipEnd: 10,
      fontSize: 13,
      fontWeight: FontWeight.w600,
      isTapTarget: false,
    ),
    bubble: null,
    drop: null,
    delete: RecordDeleteForm.fade,
    replay: Duration(seconds: 1),
  );

  /// The desktop: the whole bar, cut down to the time in its middle.
  static const RecordPreviewSpec desktop = RecordPreviewSpec(
    trim: RecordTrimSpec(
      radius: 16,
      inset: 14,
      handleShift: 9,
      handleWidth: 10,
      grab: 14,
      grabsHandle: true,
      followsWidth: true,
      centre: 63,
      step: Duration(milliseconds: 200),
      start: 46,
      enter: MotionSpec(Duration(milliseconds: 120), Curves.linear),
      enterDelay: Duration.zero,
    ),
    wave: RecordTrimWaveSpec(
      cutsToDust: false,
      cutAlpha: 0.4,
      fontSize: 13,
      fontWeight: FontWeight.w600,
    ),
    bubble: null,
    drop: null,
    delete: RecordDeleteForm.fade,
  );

  /// The web: a line to seek on, with no handles where the session cuts
  /// nothing.
  static const RecordPreviewSpec web = RecordPreviewSpec(
    trim: RecordTrimSpec(
      radius: 16,
      inset: 14,
      handleShift: 9,
      handleWidth: 10,
      grab: 22,
      grabsHandle: true,
      followsWidth: true,
      start: 48,
      enter: MotionSpec(Duration(milliseconds: 150), Curves.ease),
      enterDelay: Duration.zero,
    ),
    wave: RecordTrimWaveSpec(cutsToDust: false, cutAlpha: 0.4),
    bubble: null,
    drop: null,
    once: null,
    delete: RecordDeleteForm.fade,
  );

  /// Android's line: the handles are as high as it is and stand beside the
  /// kept part.
  static const RecordTrimSpec trimLine = RecordTrimSpec(
    radius: 9,
    inset: 14,
    handleShift: 9,
    handleWidth: 10,
    grab: 22,
    grabsHandle: true,
    followsWidth: true,
    start: 45,
    end: 5,
    enter: MotionSpec(Duration(milliseconds: 200), Curves.easeOut),
    enterDelay: Duration.zero,
  );

  /// The line and the row it stands in.
  final RecordTrimSpec trim;

  /// What is on the line.
  final RecordTrimWaveSpec wave;

  /// The bubble over a dragged handle; null for the time of that handle alone.
  final RecordTrimBubbleSpec? bubble;

  /// How the circle becomes the line; null to fade the one out and the other
  /// in.
  final RecordDropSpec? drop;

  /// The button that lets it be opened only once; null for none.
  final RecordOnceSpec? once;

  /// The hints beside the lock, the pause and that button.
  final RecordSideHintSpec sideHint;

  /// How it is thrown away.
  final RecordDeleteForm delete;

  /// The bin comes in.
  final MotionSpec binEnter;

  /// The row goes as it is sent.
  final MotionSpec leave;

  /// The buttons over the record button go.
  final MotionSpec pillLeave;

  /// How long before the end it is played once the last handle is let go; null
  /// not to.
  final Duration? replay;

  /// A copy with the given values replaced. [withoutBubble] takes the bubble
  /// away. [withoutDrop] takes the drop away. [withoutOnce] takes that button
  /// away. [withoutReplay] takes the replay away.
  RecordPreviewSpec copyWith({
    RecordTrimSpec? trim,
    RecordTrimWaveSpec? wave,
    RecordTrimBubbleSpec? bubble,
    bool withoutBubble = false,
    RecordDropSpec? drop,
    bool withoutDrop = false,
    RecordOnceSpec? once,
    bool withoutOnce = false,
    RecordSideHintSpec? sideHint,
    RecordDeleteForm? delete,
    MotionSpec? binEnter,
    MotionSpec? leave,
    MotionSpec? pillLeave,
    Duration? replay,
    bool withoutReplay = false,
  }) => RecordPreviewSpec(
    trim: trim ?? this.trim,
    wave: wave ?? this.wave,
    bubble: withoutBubble ? null : bubble ?? this.bubble,
    drop: withoutDrop ? null : drop ?? this.drop,
    once: withoutOnce ? null : once ?? this.once,
    sideHint: sideHint ?? this.sideHint,
    delete: delete ?? this.delete,
    binEnter: binEnter ?? this.binEnter,
    leave: leave ?? this.leave,
    pillLeave: pillLeave ?? this.pillLeave,
    replay: withoutReplay ? null : replay ?? this.replay,
  );

  @override
  List<Object?> get props => [
    trim,
    wave,
    bubble,
    drop,
    once,
    sideHint,
    delete,
    binEnter,
    leave,
    pillLeave,
    replay,
  ];
}
