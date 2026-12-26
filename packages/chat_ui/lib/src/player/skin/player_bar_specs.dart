import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart' show MediaPlayMorph;
import 'package:mpx_core/mpx_core.dart' show SoundKind;

/// The parts of the player bar's row beside its text and its line.
enum PlayerBarPart {
  /// To the previous item.
  previous,

  /// Play and pause.
  toggle,

  /// To the next item.
  next,

  /// The time that stands on its own.
  time,

  /// The volume.
  volume,

  /// The button of the order.
  order,

  /// The repeat button.
  repeat,

  /// The speed button.
  speed,

  /// The close.
  close,
}

/// How the speed menu tells the step that plays.
enum PlayerBarMenuMark {
  /// In the accent colour.
  accent,

  /// With a check mark.
  check,
}

/// One part of the row beside the text: a control, or the time.
@immutable
final class PlayerBarPartSpec extends Equatable {
  /// A [part] of [width] by [height].
  const PlayerBarPartSpec({
    required this.part,
    required this.width,
    required this.height,
    this.gap = 0,
    this.drop = 0,
    this.textGap = 0,
    this.glyph = 24,
    this.ink = 14,
    this.hasPlate = false,
  });

  /// Which one.
  final PlayerBarPart part;

  /// How wide its box is.
  final double width;

  /// How tall its box is.
  final double height;

  /// From the part before it, or from the row's edge, to its box; less than zero
  /// lets the boxes overlap.
  final double gap;

  /// How far its middle is under the middle of the row.
  final double drop;

  /// From its box to the text, when the text is next to it.
  final double textGap;

  /// The size of its glyph.
  final double glyph;

  /// The radius of the press on it.
  final double ink;

  /// Whether a plate stands behind it while it is on.
  final bool hasPlate;

  /// A copy with the given parts replaced.
  PlayerBarPartSpec copyWith({
    PlayerBarPart? part,
    double? width,
    double? height,
    double? gap,
    double? drop,
    double? textGap,
    double? glyph,
    double? ink,
    bool? hasPlate,
  }) => PlayerBarPartSpec(
    part: part ?? this.part,
    width: width ?? this.width,
    height: height ?? this.height,
    gap: gap ?? this.gap,
    drop: drop ?? this.drop,
    textGap: textGap ?? this.textGap,
    glyph: glyph ?? this.glyph,
    ink: ink ?? this.ink,
    hasPlate: hasPlate ?? this.hasPlate,
  );

  @override
  List<Object?> get props => [
    part,
    width,
    height,
    gap,
    drop,
    textGap,
    glyph,
    ink,
    hasPlate,
  ];
}

/// The lines of text.
@immutable
final class PlayerBarTextSpec extends Equatable {
  /// The spec.
  const PlayerBarTextSpec({
    this.titleSize = 15,
    this.titleWeight = FontWeight.w400,
    this.strongWeight = FontWeight.w500,
    this.secondSize = 13,
    this.secondWeight = FontWeight.w400,
    this.timeSize = 13,
    this.lineGap = 2,
    this.drop = 0,
    this.isCentred = false,
    this.edgeFade = 0,
    this.plate = EdgeInsets.zero,
    this.plateRadius = 0,
    this.isStrong = false,
    this.fillsRow = true,
    this.maxScale = 1.3,
  });

  /// The size of the first line.
  final double titleSize;

  /// Its weight.
  final FontWeight titleWeight;

  /// The weight of the name that stands out in a line.
  final FontWeight strongWeight;

  /// The size of a second line.
  final double secondSize;

  /// Its weight.
  final FontWeight secondWeight;

  /// The size of the time that stands on its own.
  final double timeSize;

  /// Between the two lines.
  final double lineGap;

  /// How far their middle is under the middle of the row.
  final double drop;

  /// Whether the lines stand in the middle of the row, not at its start.
  final bool isCentred;

  /// How wide the text fades at each edge while it is swiped.
  final double edgeFade;

  /// Around the lines, inside what a pointer or a press lights up.
  final EdgeInsetsGeometry plate;

  /// The corners of that.
  final double plateRadius;

  /// Whether all of the first line has the colour of its strong words.
  final bool isStrong;

  /// Whether a press anywhere beside the controls opens the item, not only one on
  /// the lines.
  final bool fillsRow;

  /// The largest text scale the row grows its letters by; its height stays.
  final double maxScale;

  /// A copy with the given parts replaced.
  PlayerBarTextSpec copyWith({
    double? titleSize,
    FontWeight? titleWeight,
    FontWeight? strongWeight,
    double? secondSize,
    FontWeight? secondWeight,
    double? timeSize,
    double? lineGap,
    double? drop,
    bool? isCentred,
    double? edgeFade,
    EdgeInsetsGeometry? plate,
    double? plateRadius,
    bool? isStrong,
    bool? fillsRow,
    double? maxScale,
  }) => PlayerBarTextSpec(
    titleSize: titleSize ?? this.titleSize,
    titleWeight: titleWeight ?? this.titleWeight,
    strongWeight: strongWeight ?? this.strongWeight,
    secondSize: secondSize ?? this.secondSize,
    secondWeight: secondWeight ?? this.secondWeight,
    timeSize: timeSize ?? this.timeSize,
    lineGap: lineGap ?? this.lineGap,
    drop: drop ?? this.drop,
    isCentred: isCentred ?? this.isCentred,
    edgeFade: edgeFade ?? this.edgeFade,
    plate: plate ?? this.plate,
    plateRadius: plateRadius ?? this.plateRadius,
    isStrong: isStrong ?? this.isStrong,
    fillsRow: fillsRow ?? this.fillsRow,
    maxScale: maxScale ?? this.maxScale,
  );

  @override
  List<Object?> get props => [
    titleSize,
    titleWeight,
    strongWeight,
    secondSize,
    secondWeight,
    timeSize,
    lineGap,
    drop,
    isCentred,
    edgeFade,
    plate,
    plateRadius,
    isStrong,
    fillsRow,
    maxScale,
  ];
}

/// A stretch of a longer motion.
@immutable
final class PlayerBarStretch extends Equatable {
  /// From [delay] on, for [duration].
  const PlayerBarStretch({
    required this.delay,
    required this.duration,
    this.curve = AccelerateDecelerateCurve.instance,
  });

  /// When it starts.
  final Duration delay;

  /// How long it takes.
  final Duration duration;

  /// How it is eased.
  final Curve curve;

  /// How far it is at [elapsed], 0 to 1.
  double at(Duration elapsed) {
    final run = (elapsed - delay).inMicroseconds;
    if (run <= 0) return 0;
    if (run >= duration.inMicroseconds) return 1;
    return curve.transform(run / duration.inMicroseconds);
  }

  /// A copy with the given parts replaced.
  PlayerBarStretch copyWith({
    Duration? delay,
    Duration? duration,
    Curve? curve,
  }) => PlayerBarStretch(
    delay: delay ?? this.delay,
    duration: duration ?? this.duration,
    curve: curve ?? this.curve,
  );

  @override
  List<Object?> get props => [delay, duration, curve];
}

/// How one title gives way to the next: the old one is wiped off from its end as
/// it fades, the new one is uncovered as it comes. A beginning both have stays.
@immutable
final class PlayerBarTextSwitch extends Equatable {
  /// The spec.
  const PlayerBarTextSwitch({
    this.kinds = const {SoundKind.music},
    this.wiped = 0.75,
    this.edge = 24,
    this.keptFrom = 4,
    this.cover = const PlayerBarStretch(
      delay: Duration.zero,
      duration: Duration(milliseconds: 200),
    ),
    this.uncover = const PlayerBarStretch(
      delay: Duration(milliseconds: 100),
      duration: Duration(milliseconds: 200),
    ),
    this.fadeOut = const PlayerBarStretch(
      delay: Duration(milliseconds: 75),
      duration: Duration(milliseconds: 150),
    ),
    this.fadeIn = const PlayerBarStretch(
      delay: Duration(milliseconds: 75),
      duration: Duration(milliseconds: 150),
    ),
  });

  /// The items whose text changes with the motion; the others change at once.
  final Set<SoundKind> kinds;

  /// How much of a line is wiped off at most.
  final double wiped;

  /// How wide the edge of the wipe is.
  final double edge;

  /// The shortest common beginning that stays, in characters.
  final int keptFrom;

  /// The old one is wiped off.
  final PlayerBarStretch cover;

  /// The new one is uncovered.
  final PlayerBarStretch uncover;

  /// The old one fades.
  final PlayerBarStretch fadeOut;

  /// The new one comes.
  final PlayerBarStretch fadeIn;

  /// How long all of it takes.
  Duration get duration => [
    cover,
    uncover,
    fadeOut,
    fadeIn,
  ].map((part) => part.delay + part.duration).reduce((a, b) => a > b ? a : b);

  /// A copy with the given parts replaced.
  PlayerBarTextSwitch copyWith({
    Set<SoundKind>? kinds,
    double? wiped,
    double? edge,
    int? keptFrom,
    PlayerBarStretch? cover,
    PlayerBarStretch? uncover,
    PlayerBarStretch? fadeOut,
    PlayerBarStretch? fadeIn,
  }) => PlayerBarTextSwitch(
    kinds: kinds ?? this.kinds,
    wiped: wiped ?? this.wiped,
    edge: edge ?? this.edge,
    keptFrom: keptFrom ?? this.keptFrom,
    cover: cover ?? this.cover,
    uncover: uncover ?? this.uncover,
    fadeOut: fadeOut ?? this.fadeOut,
    fadeIn: fadeIn ?? this.fadeIn,
  );

  @override
  List<Object?> get props => [
    kinds,
    wiped,
    edge,
    keptFrom,
    cover,
    uncover,
    fadeOut,
    fadeIn,
  ];
}

/// The glyph of play and pause.
@immutable
final class PlayerBarToggleSpec extends Equatable {
  /// The spec.
  const PlayerBarToggleSpec({
    this.morph = const MediaPlayMorph(),
    this.size = const Size(44, 44),
    this.ring = 22,
    this.ringStroke = 1.5,
  });

  /// How the one turns into the other.
  final MediaPlayMorph morph;

  /// How large it is drawn: the morph's own square stretched to this.
  final Size size;

  /// The ring around it while the item loads.
  final double ring;

  /// How thick that is.
  final double ringStroke;

  /// A copy with the given parts replaced.
  PlayerBarToggleSpec copyWith({
    MediaPlayMorph? morph,
    Size? size,
    double? ring,
    double? ringStroke,
  }) => PlayerBarToggleSpec(
    morph: morph ?? this.morph,
    size: size ?? this.size,
    ring: ring ?? this.ring,
    ringStroke: ringStroke ?? this.ringStroke,
  );

  @override
  List<Object?> get props => [morph, size, ring, ringStroke];
}

/// The speed on its button: digits in a rounded frame that is as wide as they are.
@immutable
final class PlayerBarSpeedSpec extends Equatable {
  /// The spec.
  const PlayerBarSpeedSpec({
    this.fontSize = 10,
    this.fontWeight = FontWeight.w600,
    this.suffix = 'X',
    this.padding = 3,
    this.height = 13.5,
    this.radius = 3,
    this.stroke = 1.6,
    this.roll = ChromeRollingMotion.quick,
  });

  /// The size of the digits.
  final double fontSize;

  /// Their weight.
  final FontWeight fontWeight;

  /// What stands after them.
  final String suffix;

  /// From the digits to the frame on each side.
  final double padding;

  /// How tall the frame is.
  final double height;

  /// Its corners.
  final double radius;

  /// How thick its line is; 0 for no frame.
  final double stroke;

  /// How the digits roll to another speed; null for at once.
  final ChromeRollingMotion? roll;

  /// A copy with the given parts replaced.
  PlayerBarSpeedSpec copyWith({
    double? fontSize,
    FontWeight? fontWeight,
    String? suffix,
    double? padding,
    double? height,
    double? radius,
    double? stroke,
    ChromeRollingMotion? Function()? roll,
  }) => PlayerBarSpeedSpec(
    fontSize: fontSize ?? this.fontSize,
    fontWeight: fontWeight ?? this.fontWeight,
    suffix: suffix ?? this.suffix,
    padding: padding ?? this.padding,
    height: height ?? this.height,
    radius: radius ?? this.radius,
    stroke: stroke ?? this.stroke,
    roll: roll == null ? this.roll : roll(),
  );

  @override
  List<Object?> get props => [
    fontSize,
    fontWeight,
    suffix,
    padding,
    height,
    radius,
    stroke,
    roll,
  ];
}

/// The line that tells how far the item is, at the foot of the row.
@immutable
final class PlayerBarLineSpec extends Equatable {
  /// The spec.
  const PlayerBarLineSpec({
    this.height = 2,
    this.radius = 1,
    this.overhang = 1,
    this.heightOver = 4,
    this.hitHeight = 12,
    this.hasTrack = false,
    this.grow = const MotionSpec(Duration(milliseconds: 150), Curves.linear),
  });

  /// How thick it is.
  final double height;

  /// How round its end is.
  final double radius;

  /// How far it starts and ends outside of the row.
  final double overhang;

  /// How thick it is under a pointer, where it seeks.
  final double heightOver;

  /// How tall the room is that takes hold of it, where it seeks.
  final double hitHeight;

  /// Whether what is still to come is drawn too.
  final bool hasTrack;

  /// How it grows under the pointer.
  final MotionSpec grow;

  /// A copy with the given parts replaced.
  PlayerBarLineSpec copyWith({
    double? height,
    double? radius,
    double? overhang,
    double? heightOver,
    double? hitHeight,
    bool? hasTrack,
    MotionSpec? grow,
  }) => PlayerBarLineSpec(
    height: height ?? this.height,
    radius: radius ?? this.radius,
    overhang: overhang ?? this.overhang,
    heightOver: heightOver ?? this.heightOver,
    hitHeight: hitHeight ?? this.hitHeight,
    hasTrack: hasTrack ?? this.hasTrack,
    grow: grow ?? this.grow,
  );

  @override
  List<Object?> get props => [
    height,
    radius,
    overhang,
    heightOver,
    hitHeight,
    hasTrack,
    grow,
  ];
}

/// The swipe over the text to a neighbour.
@immutable
final class PlayerBarSwipeSpec extends Equatable {
  /// The spec.
  const PlayerBarSwipeSpec({
    this.share = 0.5,
    this.velocity = 300,
    this.resistance = 0.35,
    this.settle = const MotionSpec(
      Duration(milliseconds: 250),
      Curves.easeOutCubic,
    ),
    this.fade = const MotionSpec(Duration(milliseconds: 200), Curves.linear),
  });

  /// How much of the width it has to pass.
  final double share;

  /// How fast a shorter one has to be, in pixels a second.
  final double velocity;

  /// How much of the finger's way the text goes where there is no neighbour.
  final double resistance;

  /// How it goes on once it is let go.
  final MotionSpec settle;

  /// How the speed button goes out of its way, and comes back.
  final MotionSpec fade;

  /// A copy with the given parts replaced.
  PlayerBarSwipeSpec copyWith({
    double? share,
    double? velocity,
    double? resistance,
    MotionSpec? settle,
    MotionSpec? fade,
  }) => PlayerBarSwipeSpec(
    share: share ?? this.share,
    velocity: velocity ?? this.velocity,
    resistance: resistance ?? this.resistance,
    settle: settle ?? this.settle,
    fade: fade ?? this.fade,
  );

  @override
  List<Object?> get props => [share, velocity, resistance, settle, fade];
}

/// The speed menu.
@immutable
final class PlayerBarMenuSpec extends Equatable {
  /// A menu in [look].
  const PlayerBarMenuSpec({
    required this.look,
    this.placement,
    this.hasNames = true,
    this.hasIcons = true,
    this.stepIcon = PlayerBarStepIcon.digits,
    this.hasSliderLabel = true,
    this.mark = PlayerBarMenuMark.accent,
    this.stops = ChromeMenuSpeed.stops,
    this.suffix = 'x',
    this.leaveAfter = const Duration(milliseconds: 300),
  });

  /// How it looks and moves.
  final ChromeMenuLook look;

  /// Where it stands at the button; null for the look's place.
  final ChromeMenuPlacement? placement;

  /// Whether a step goes by its name; else by its digits.
  final bool hasNames;

  /// Whether its rows have icons.
  final bool hasIcons;

  /// The icon of a step of the speed.
  final PlayerBarStepIcon stepIcon;

  /// Whether the slider has its name written on it.
  final bool hasSliderLabel;

  /// How the step that plays is told from the others.
  final PlayerBarMenuMark mark;

  /// The stops of the slider that the policy gives no other.
  final List<double> stops;

  /// What stands after the digits of a step without a name.
  final String suffix;

  /// How long a menu that hovering opened stays once the pointer has left it.
  final Duration leaveAfter;

  /// A copy with the given parts replaced.
  PlayerBarMenuSpec copyWith({
    ChromeMenuLook? look,
    ChromeMenuPlacement? Function()? placement,
    bool? hasNames,
    bool? hasIcons,
    PlayerBarStepIcon? stepIcon,
    bool? hasSliderLabel,
    PlayerBarMenuMark? mark,
    List<double>? stops,
    String? suffix,
    Duration? leaveAfter,
  }) => PlayerBarMenuSpec(
    look: look ?? this.look,
    placement: placement == null ? this.placement : placement(),
    hasNames: hasNames ?? this.hasNames,
    hasIcons: hasIcons ?? this.hasIcons,
    stepIcon: stepIcon ?? this.stepIcon,
    hasSliderLabel: hasSliderLabel ?? this.hasSliderLabel,
    mark: mark ?? this.mark,
    stops: stops ?? this.stops,
    suffix: suffix ?? this.suffix,
    leaveAfter: leaveAfter ?? this.leaveAfter,
  );

  @override
  List<Object?> get props => [
    look,
    placement,
    hasNames,
    hasIcons,
    stepIcon,
    hasSliderLabel,
    mark,
    stops,
    suffix,
    leaveAfter,
  ];
}

/// The icon of a step in the speed menu.
enum PlayerBarStepIcon {
  /// Its digits.
  digits,

  /// A dial whose hand stands further round the faster it is.
  dial,
}

/// The hint under the speed button.
@immutable
final class PlayerBarHintSpec extends Equatable {
  /// The spec.
  const PlayerBarHintSpec({
    this.box = ChromeTooltipMetrics.hint,
    this.arrow = const ChromeTooltipArrow(fromEnd: 0, pointsUp: true),
    this.gap = 0,
    this.side = 8,
    this.stays = const Duration(milliseconds: 2300),
    this.enter = const MotionSpec(Duration(milliseconds: 200), Curves.easeOut),
  });

  /// Its box.
  final ChromeTooltipMetrics box;

  /// Its arrow; where it points follows the button.
  final ChromeTooltipArrow arrow;

  /// From the button to the arrow's tip; less than zero goes into the button.
  final double gap;

  /// From the sides of the screen.
  final double side;

  /// How long it stays.
  final Duration stays;

  /// How it comes and goes.
  final MotionSpec enter;

  /// A copy with the given parts replaced.
  PlayerBarHintSpec copyWith({
    ChromeTooltipMetrics? box,
    ChromeTooltipArrow? arrow,
    double? gap,
    double? side,
    Duration? stays,
    MotionSpec? enter,
  }) => PlayerBarHintSpec(
    box: box ?? this.box,
    arrow: arrow ?? this.arrow,
    gap: gap ?? this.gap,
    side: side ?? this.side,
    stays: stays ?? this.stays,
    enter: enter ?? this.enter,
  );

  @override
  List<Object?> get props => [box, arrow, gap, side, stays, enter];
}

/// The volume button and what it opens under a pointer.
@immutable
final class PlayerBarVolumeSpec extends Equatable {
  /// The spec.
  const PlayerBarVolumeSpec({
    this.box = const Size(33, 112),
    this.radius = 8,
    this.track = 4,
    this.length = 84,
    this.knob = 10,
    this.lowUnder = 0.66,
    this.leaveAfter = const Duration(milliseconds: 300),
    this.fade = const MotionSpec(Duration(milliseconds: 150), Curves.linear),
  });

  /// The panel with the slider.
  final Size box;

  /// Its corners.
  final double radius;

  /// How wide the slider's line is.
  final double track;

  /// How long it is.
  final double length;

  /// How large its knob is.
  final double knob;

  /// Under which level the glyph has one wave only.
  final double lowUnder;

  /// How long it stays once the pointer has left.
  final Duration leaveAfter;

  /// How it comes and goes.
  final MotionSpec fade;

  /// A copy with the given parts replaced.
  PlayerBarVolumeSpec copyWith({
    Size? box,
    double? radius,
    double? track,
    double? length,
    double? knob,
    double? lowUnder,
    Duration? leaveAfter,
    MotionSpec? fade,
  }) => PlayerBarVolumeSpec(
    box: box ?? this.box,
    radius: radius ?? this.radius,
    track: track ?? this.track,
    length: length ?? this.length,
    knob: knob ?? this.knob,
    lowUnder: lowUnder ?? this.lowUnder,
    leaveAfter: leaveAfter ?? this.leaveAfter,
    fade: fade ?? this.fade,
  );

  @override
  List<Object?> get props => [
    box,
    radius,
    track,
    length,
    knob,
    lowUnder,
    leaveAfter,
    fade,
  ];
}

/// A row too narrow for its controls shows them only under a pointer.
@immutable
final class PlayerBarCollapse extends Equatable {
  /// Hides [parts] in a row narrower than [below].
  const PlayerBarCollapse({
    required this.below,
    required this.parts,
    this.fade = const MotionSpec(Duration(milliseconds: 200), Curves.linear),
  });

  /// The width it begins under.
  final double below;

  /// What goes then.
  final Set<PlayerBarPart> parts;

  /// How they come and go.
  final MotionSpec fade;

  /// A copy with the given parts replaced.
  PlayerBarCollapse copyWith({
    double? below,
    Set<PlayerBarPart>? parts,
    MotionSpec? fade,
  }) => PlayerBarCollapse(
    below: below ?? this.below,
    parts: parts ?? this.parts,
    fade: fade ?? this.fade,
  );

  @override
  List<Object?> get props => [below, parts, fade];
}
