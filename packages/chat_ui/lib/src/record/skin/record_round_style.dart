import 'package:chat_ui/src/record/skin/record_light.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart' show MediaSendFlightPolicy;

/// When each part of a round video's picture moves, and on what curve.
@immutable
final class RecordRoundMotion extends Equatable {
  /// Creates a motion; the defaults are Android's.
  const RecordRoundMotion({
    this.enter = const MotionSpec(
      Duration(milliseconds: 180),
      Curves.decelerate,
    ),
    this.enterScale = 0.1,
    this.enterShift = 0.5,
    this.enterFades = true,
    this.leave = const MotionSpec(
      Duration(milliseconds: 180),
      Curves.decelerate,
    ),
    this.leaveScale = 0.1,
    this.leaveShift = 0.5,
    this.leaveAside = 24,
    this.asideAfter = const Duration(milliseconds: 300),
    this.veil = const MotionSpec(
      Duration(milliseconds: 520),
      Cubic(0.23, 1, 0.32, 1),
    ),
    this.unveil = const MotionSpec(
      Duration(milliseconds: 520),
      Cubic(0.23, 1, 0.32, 1),
    ),
    this.uncover = const MotionSpec(
      Duration(milliseconds: 120),
      Curves.decelerate,
    ),
    this.sheen = const Duration(milliseconds: 1200),
    this.sheenRest = const Duration(milliseconds: 240),
    this.flip = const MotionSpec(
      Duration(milliseconds: 580),
      Cubic(0.23, 1, 0.32, 1),
    ),
    this.flight = const MediaSendFlightPolicy(
      duration: Duration(milliseconds: 300),
      horizontalCurve: Cubic(0.25, 0.1, 0.25, 1),
      verticalCurve: Cubic(0.23, 1, 0.32, 1),
    ),
    this.arrival = const Duration(milliseconds: 250),
    this.landed = const MotionSpec(
      Duration(milliseconds: 100),
      Curves.decelerate,
    ),
    this.rowWait = const Duration(seconds: 3),
    this.giveUp = const MotionSpec(
      Duration(milliseconds: 300),
      RecordRoundMotion.slowEnds,
    ),
    this.giveUpScale = 0.5,
    this.lightOn = const MotionSpec(Duration(milliseconds: 320), Curves.easeIn),
    this.lightOff = const MotionSpec(
      Duration(milliseconds: 240),
      Curves.easeIn,
    ),
  });

  /// Slow at both ends.
  static const Curve slowEnds = Curves.easeInOut;

  /// The picture comes in, and its buttons with it.
  final MotionSpec enter;

  /// The scale it comes in from.
  final double enterScale;

  /// How far below its place it comes in from, as a share of the height.
  final double enterShift;

  /// Whether it is seen through on its way in.
  final bool enterFades;

  /// The picture goes as it is cancelled, or sent where nothing flies.
  final MotionSpec leave;

  /// The scale it goes to.
  final double leaveScale;

  /// How far down it goes, as a share of the height.
  final double leaveShift;

  /// How far from the start of the row its middle goes as it is cancelled:
  /// into the bin. Null leaves it over its place.
  final double? leaveAside;

  /// The picture of a recording no longer than this goes straight down.
  final Duration asideAfter;

  /// The chat goes dark.
  final MotionSpec veil;

  /// The chat comes back.
  final MotionSpec unveil;

  /// The cover fades once the camera is there.
  final MotionSpec uncover;

  /// One run of the light over the cover.
  final Duration sheen;

  /// How long the light rests after a run.
  final Duration sheenRest;

  /// The picture turns around as the camera changes; null for no turn.
  final MotionSpec? flip;

  /// The picture flies into its row as it is sent, its size with the way up;
  /// null for no flight.
  final MediaSendFlightPolicy? flight;

  /// The row's own picture comes over the flying one.
  final Duration arrival;

  /// The landed picture fades off its row.
  final MotionSpec landed;

  /// How long it waits for a row to fly into.
  final Duration rowWait;

  /// It goes where no row came.
  final MotionSpec giveUp;

  /// The scale it goes to then.
  final double giveUpScale;

  /// The screen becomes the light of a front camera.
  final MotionSpec lightOn;

  /// That light goes out.
  final MotionSpec lightOff;

  /// A copy with the given values replaced. [withoutLeaveAside] takes
  /// the leaveAside away. [withoutFlip] takes
  /// the flip away. [withoutFlight] takes
  /// the flight away.
  RecordRoundMotion copyWith({
    MotionSpec? enter,
    double? enterScale,
    double? enterShift,
    bool? enterFades,
    MotionSpec? leave,
    double? leaveScale,
    double? leaveShift,
    double? leaveAside,
    bool withoutLeaveAside = false,
    Duration? asideAfter,
    MotionSpec? veil,
    MotionSpec? unveil,
    MotionSpec? uncover,
    Duration? sheen,
    Duration? sheenRest,
    MotionSpec? flip,
    bool withoutFlip = false,
    MediaSendFlightPolicy? flight,
    bool withoutFlight = false,
    Duration? arrival,
    MotionSpec? landed,
    Duration? rowWait,
    MotionSpec? giveUp,
    double? giveUpScale,
    MotionSpec? lightOn,
    MotionSpec? lightOff,
  }) => RecordRoundMotion(
    enter: enter ?? this.enter,
    enterScale: enterScale ?? this.enterScale,
    enterShift: enterShift ?? this.enterShift,
    enterFades: enterFades ?? this.enterFades,
    leave: leave ?? this.leave,
    leaveScale: leaveScale ?? this.leaveScale,
    leaveShift: leaveShift ?? this.leaveShift,
    leaveAside: withoutLeaveAside ? null : leaveAside ?? this.leaveAside,
    asideAfter: asideAfter ?? this.asideAfter,
    veil: veil ?? this.veil,
    unveil: unveil ?? this.unveil,
    uncover: uncover ?? this.uncover,
    sheen: sheen ?? this.sheen,
    sheenRest: sheenRest ?? this.sheenRest,
    flip: withoutFlip ? null : flip ?? this.flip,
    flight: withoutFlight ? null : flight ?? this.flight,
    arrival: arrival ?? this.arrival,
    landed: landed ?? this.landed,
    rowWait: rowWait ?? this.rowWait,
    giveUp: giveUp ?? this.giveUp,
    giveUpScale: giveUpScale ?? this.giveUpScale,
    lightOn: lightOn ?? this.lightOn,
    lightOff: lightOff ?? this.lightOff,
  );

  @override
  List<Object?> get props => [
    enter,
    enterScale,
    enterShift,
    enterFades,
    leave,
    leaveScale,
    leaveShift,
    leaveAside,
    asideAfter,
    veil,
    unveil,
    uncover,
    sheen,
    sheenRest,
    flip,
    flight,
    arrival,
    landed,
    rowWait,
    giveUp,
    giveUpScale,
    lightOn,
    lightOff,
  ];
}

/// The buttons of the camera beside the picture.
@immutable
final class RecordCameraSpec extends Equatable {
  /// Creates a spec; the defaults are Android's.
  const RecordCameraSpec({
    this.size = 44,
    this.iconSize = 24,
    this.gap = 0,
    this.start = 7,
    this.bottom = 9,
    this.isJoined = true,
    this.inset = 0,
    this.rim = 0.5,
    this.switchIcon = ChromeIconId.switchCamera,
    this.flashOnIcon = ChromeIconId.flash,
    this.flashOffIcon = ChromeIconId.flashOff,
  });

  /// The side of a button.
  final double size;

  /// The side of its glyph.
  final double iconSize;

  /// The space between two buttons.
  final double gap;

  /// From the start of the screen.
  final double start;

  /// Over the composer.
  final double bottom;

  /// Whether one pill is behind all of them, or a circle behind each.
  final bool isJoined;

  /// How much smaller what is behind a button is than the button.
  final double inset;

  /// The hairline around it.
  final double rim;

  /// The glyph that changes the camera.
  final ChromeIconId switchIcon;

  /// The glyph of a light that is on.
  final ChromeIconId flashOnIcon;

  /// The glyph of a light that is off.
  final ChromeIconId flashOffIcon;

  /// A copy with the given values replaced.
  RecordCameraSpec copyWith({
    double? size,
    double? iconSize,
    double? gap,
    double? start,
    double? bottom,
    bool? isJoined,
    double? inset,
    double? rim,
    ChromeIconId? switchIcon,
    ChromeIconId? flashOnIcon,
    ChromeIconId? flashOffIcon,
  }) => RecordCameraSpec(
    size: size ?? this.size,
    iconSize: iconSize ?? this.iconSize,
    gap: gap ?? this.gap,
    start: start ?? this.start,
    bottom: bottom ?? this.bottom,
    isJoined: isJoined ?? this.isJoined,
    inset: inset ?? this.inset,
    rim: rim ?? this.rim,
    switchIcon: switchIcon ?? this.switchIcon,
    flashOnIcon: flashOnIcon ?? this.flashOnIcon,
    flashOffIcon: flashOffIcon ?? this.flashOffIcon,
  );

  @override
  List<Object?> get props => [
    size,
    iconSize,
    gap,
    start,
    bottom,
    isJoined,
    inset,
    rim,
    switchIcon,
    flashOnIcon,
    flashOffIcon,
  ];
}

/// The trim line of a recorded round video.
@immutable
final class RecordTrimSpec extends Equatable {
  /// Creates a spec; the defaults are Android's.
  const RecordTrimSpec({
    this.height = 32,
    this.radius = 7,
    this.inset = 12,
    this.handleShift = 4,
    this.handleInset = 10,
    this.handleWidth = 2,
    this.grab = 24,
    this.frameWidth = 28,
    this.grabsHandle = false,
    this.followsWidth = false,
    this.centre = 0,
    this.step = const Duration(seconds: 1),
    this.start = 56,
    this.end = 8,
    this.buttonSize = 44,
    this.iconSize = 24,
    this.deleteIcon = ChromeIconId.delete,
    this.enter = const MotionSpec(
      Duration(milliseconds: 150),
      RecordRoundMotion.slowEnds,
    ),
    this.enterDelay = const Duration(milliseconds: 430),
    this.time = trimTime,
    this.timeFade = const Duration(milliseconds: 130),
  });

  /// The box with the time over a dragged handle.
  static const ChromeTooltipMetrics trimTime = ChromeTooltipMetrics(
    padding: EdgeInsets.fromLTRB(8, 1, 8, 3),
    radius: 5,
    fontSize: 14,
    maxWidth: 120,
    edge: 0,
  );

  /// The height of the line.
  final double height;

  /// The rounding of its corners.
  final double radius;

  /// Between its ends and where a handle can be.
  final double inset;

  /// How far outside the kept part a handle is drawn.
  final double handleShift;

  /// Above and below a handle.
  final double handleInset;

  /// The width of a handle.
  final double handleWidth;

  /// How far from its handle a finger still takes it.
  final double grab;

  /// The width of one picture of the video on the line.
  final double frameWidth;

  /// Whether a finger takes a handle where it is drawn; otherwise where the
  /// kept part ends.
  final bool grabsHandle;

  /// Whether the least width of the session's `RecordTrimRules` holds between
  /// the handles, or only the least time.
  final bool followsWidth;

  /// The width of what stands between the handles, which they do not cover
  /// where [followsWidth].
  final double centre;

  /// How far a screen reader moves a handle at once.
  final Duration step;

  /// From the start of the row to the line.
  final double start;

  /// From the line to the end of the row.
  final double end;

  /// The button that throws the take away.
  final double buttonSize;

  /// Its glyph.
  final double iconSize;

  /// The glyph of that button.
  final ChromeIconId deleteIcon;

  /// The line comes in.
  final MotionSpec enter;

  /// How long it waits for the control to go.
  final Duration enterDelay;

  /// The box with the time over a handle that is dragged.
  final ChromeTooltipMetrics time;

  /// That box comes and goes.
  final Duration timeFade;

  /// A copy with the given values replaced.
  RecordTrimSpec copyWith({
    double? height,
    double? radius,
    double? inset,
    double? handleShift,
    double? handleInset,
    double? handleWidth,
    double? grab,
    double? frameWidth,
    bool? grabsHandle,
    bool? followsWidth,
    double? centre,
    Duration? step,
    double? start,
    double? end,
    double? buttonSize,
    double? iconSize,
    ChromeIconId? deleteIcon,
    MotionSpec? enter,
    Duration? enterDelay,
    ChromeTooltipMetrics? time,
    Duration? timeFade,
  }) => RecordTrimSpec(
    height: height ?? this.height,
    radius: radius ?? this.radius,
    inset: inset ?? this.inset,
    handleShift: handleShift ?? this.handleShift,
    handleInset: handleInset ?? this.handleInset,
    handleWidth: handleWidth ?? this.handleWidth,
    grab: grab ?? this.grab,
    frameWidth: frameWidth ?? this.frameWidth,
    grabsHandle: grabsHandle ?? this.grabsHandle,
    followsWidth: followsWidth ?? this.followsWidth,
    centre: centre ?? this.centre,
    step: step ?? this.step,
    start: start ?? this.start,
    end: end ?? this.end,
    buttonSize: buttonSize ?? this.buttonSize,
    iconSize: iconSize ?? this.iconSize,
    deleteIcon: deleteIcon ?? this.deleteIcon,
    enter: enter ?? this.enter,
    enterDelay: enterDelay ?? this.enterDelay,
    time: time ?? this.time,
    timeFade: timeFade ?? this.timeFade,
  );

  @override
  List<Object?> get props => [
    height,
    radius,
    inset,
    handleShift,
    handleInset,
    handleWidth,
    grab,
    frameWidth,
    grabsHandle,
    followsWidth,
    centre,
    step,
    start,
    end,
    buttonSize,
    iconSize,
    deleteIcon,
    enter,
    enterDelay,
    time,
    timeFade,
  ];
}

/// The hint over the record button that tells what holding and tapping it
/// does.
@immutable
final class RecordHintSpec extends Equatable {
  /// Creates a spec; the defaults are Android's.
  const RecordHintSpec({
    this.box = boxMetrics,
    this.arrow = const Size(14, 6),
    this.side = 8,
    this.gap = 4,
    this.shows = ChromeHintTiming.controlHint,
    this.enter = const MotionSpec(
      Duration(milliseconds: 350),
      Cubic(0.23, 1, 0.32, 1),
    ),
    this.enterScale = 0.75,
  });

  /// The box of the hint.
  static const ChromeTooltipMetrics boxMetrics = ChromeTooltipMetrics(
    padding: EdgeInsets.fromLTRB(11, 6, 11, 7),
    radius: 10,
    fontSize: 14,
    maxWidth: 332,
    edge: 0.5,
  );

  /// The box and its text.
  final ChromeTooltipMetrics box;

  /// The arrow at the button.
  final Size arrow;

  /// The least space between the box and the sides of the screen.
  final double side;

  /// Between the arrow and the button.
  final double gap;

  /// How long it stays.
  final Duration shows;

  /// It comes in, and goes.
  final MotionSpec enter;

  /// The scale it comes in from, around the tip of its arrow.
  final double enterScale;

  /// A copy with the given values replaced.
  RecordHintSpec copyWith({
    ChromeTooltipMetrics? box,
    Size? arrow,
    double? side,
    double? gap,
    Duration? shows,
    MotionSpec? enter,
    double? enterScale,
  }) => RecordHintSpec(
    box: box ?? this.box,
    arrow: arrow ?? this.arrow,
    side: side ?? this.side,
    gap: gap ?? this.gap,
    shows: shows ?? this.shows,
    enter: enter ?? this.enter,
    enterScale: enterScale ?? this.enterScale,
  );

  @override
  List<Object?> get props => [box, arrow, side, gap, shows, enter, enterScale];
}

/// Where two fingers have to come down to bring the camera nearer.
enum RecordZoomArea {
  /// Both on the circle.
  circle,

  /// Anywhere over the composer.
  stage,
}

/// The picture a round video is recorded in: the circle, the ring around it
/// that fills with the time, what covers it until the camera is there, and the
/// buttons of the camera.
@immutable
final class RecordRoundSpec extends Equatable {
  /// Creates a spec; the defaults are Android's.
  const RecordRoundSpec({
    this.margin = 14,
    this.largest = double.infinity,
    this.lowRatio = 1.3,
    this.lowShare = 0.6,
    this.middle = 0.5,
    this.top = 0,
    this.bottom = 4,
    this.ringOffset = 7.5,
    this.ringWidth = 3,
    this.ringAlpha = 1,
    this.trackAlpha = 0.2,
    this.shadow = 0,
    this.coverBlur = 15,
    this.sheenWidth = 160,
    this.sheenEdge = 2,
    this.isVeiled = true,
    this.isModal = true,
    this.comesAtStart = true,
    this.zoomArea = RecordZoomArea.circle,
    this.light = const RecordLightSpec(),
    this.camera = const RecordCameraSpec(),
    this.trim = const RecordTrimSpec(),
    this.motion = const RecordRoundMotion(),
  });

  /// Between the circle and the sides of the screen.
  final double margin;

  /// The widest the circle is.
  final double largest;

  /// A window that is not this much higher than wide is low.
  final double lowRatio;

  /// The circle in a low window, as a share of its shorter side.
  final double lowShare;

  /// Where the middle of the circle is in the height left over the
  /// composer, as a share.
  final double middle;

  /// The least space over the circle.
  final double top;

  /// Between the composer and what the circle is centred in.
  final double bottom;

  /// From the edge of the circle out to the middle of the ring; less than 0
  /// is inside.
  final double ringOffset;

  /// The width of the ring.
  final double ringWidth;

  /// The opacity of the ring.
  final double ringAlpha;

  /// The opacity of the part of the ring still to come.
  final double trackAlpha;

  /// How far the shadow of the circle reaches; 0 for none.
  final double shadow;

  /// How much the last picture is blurred under the cover.
  final double coverBlur;

  /// The width of the light over the cover; 0 for none.
  final double sheenWidth;

  /// The width of that light on the edge of the circle.
  final double sheenEdge;

  /// Whether the chat goes dark behind it.
  final bool isVeiled;

  /// Whether the chat takes no touches meanwhile.
  final bool isModal;

  /// Whether it comes while the camera is still opening, from
  /// `ChatRecordState.showsStart` on, or with the first picture.
  final bool comesAtStart;

  /// Where a pinch brings the camera nearer, where the recorder does that;
  /// null for nowhere.
  final RecordZoomArea? zoomArea;

  /// The screen as the light of a front camera.
  final RecordLightSpec light;

  /// The buttons of the camera; null for none.
  final RecordCameraSpec? camera;

  /// The trim line of the recorded take.
  final RecordTrimSpec trim;

  /// When each part moves.
  final RecordRoundMotion motion;

  /// A copy with the given values replaced. [withoutCamera] takes
  /// the camera away, [withoutZoom] the pinch.
  RecordRoundSpec copyWith({
    double? margin,
    double? largest,
    double? lowRatio,
    double? lowShare,
    double? middle,
    double? top,
    double? bottom,
    double? ringOffset,
    double? ringWidth,
    double? ringAlpha,
    double? trackAlpha,
    double? shadow,
    double? coverBlur,
    double? sheenWidth,
    double? sheenEdge,
    bool? isVeiled,
    bool? isModal,
    bool? comesAtStart,
    RecordZoomArea? zoomArea,
    bool withoutZoom = false,
    RecordLightSpec? light,
    RecordCameraSpec? camera,
    bool withoutCamera = false,
    RecordTrimSpec? trim,
    RecordRoundMotion? motion,
  }) => RecordRoundSpec(
    margin: margin ?? this.margin,
    largest: largest ?? this.largest,
    lowRatio: lowRatio ?? this.lowRatio,
    lowShare: lowShare ?? this.lowShare,
    middle: middle ?? this.middle,
    top: top ?? this.top,
    bottom: bottom ?? this.bottom,
    ringOffset: ringOffset ?? this.ringOffset,
    ringWidth: ringWidth ?? this.ringWidth,
    ringAlpha: ringAlpha ?? this.ringAlpha,
    trackAlpha: trackAlpha ?? this.trackAlpha,
    shadow: shadow ?? this.shadow,
    coverBlur: coverBlur ?? this.coverBlur,
    sheenWidth: sheenWidth ?? this.sheenWidth,
    sheenEdge: sheenEdge ?? this.sheenEdge,
    isVeiled: isVeiled ?? this.isVeiled,
    isModal: isModal ?? this.isModal,
    comesAtStart: comesAtStart ?? this.comesAtStart,
    zoomArea: withoutZoom ? null : zoomArea ?? this.zoomArea,
    light: light ?? this.light,
    camera: withoutCamera ? null : camera ?? this.camera,
    trim: trim ?? this.trim,
    motion: motion ?? this.motion,
  );

  @override
  List<Object?> get props => [
    margin,
    largest,
    lowRatio,
    lowShare,
    middle,
    top,
    bottom,
    ringOffset,
    ringWidth,
    ringAlpha,
    trackAlpha,
    shadow,
    coverBlur,
    sheenWidth,
    sheenEdge,
    isVeiled,
    isModal,
    comesAtStart,
    zoomArea,
    light,
    camera,
    trim,
    motion,
  ];
}
