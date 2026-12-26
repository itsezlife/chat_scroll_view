import 'dart:math' as math;

import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';

/// The parts of the full player's block of controls.
enum FullPlayerPart {
  /// The picture of the track.
  cover,

  /// The track's name.
  title,

  /// Who performs it.
  second,

  /// The line that tells and moves the position.
  line,

  /// The time that went by.
  elapsed,

  /// How long the track is, or how much of it is left.
  total,

  /// The speed button.
  speed,

  /// The one button of repeat and order, with a menu of both.
  modes,

  /// The button of the order.
  order,

  /// The repeat button.
  repeat,

  /// To the previous track.
  previous,

  /// Play and pause.
  toggle,

  /// To the next track.
  next,

  /// What can be done with the track.
  actions,
}

/// Which colour a drawn part has.
enum FullPlayerTone {
  /// `FullPlayerTokens.line`.
  accent,

  /// `FullPlayerTokens.title`.
  strong,
}

/// The track: its picture and its two lines of text.
@immutable
final class FullPlayerHeadSpec extends Equatable {
  /// The spec.
  const FullPlayerHeadSpec({
    this.cover = 44,
    this.coverTop = 20,
    this.coverInset = 20,
    this.coverRadius = 4,
    this.coverAtEnd = true,
    this.hasEmptyCover = false,
    this.start = 20,
    this.end = 20,
    this.endBesideCover = 64,
    this.titleTop = 22,
    this.titleHeight = 22,
    this.titleSize = 17,
    this.titleWeight = FontWeight.w600,
    this.secondTop = 49,
    this.secondHeight = 17,
    this.secondSize = 13,
    this.secondWeight = FontWeight.w400,
    this.maxScale = 1.2,
    this.textSwitch,
    this.coverSwitch = const FullPlayerCoverSwitch(),
    this.mirrors = false,
  });

  /// The side of the picture.
  final double cover;

  /// From the block's top to it.
  final double coverTop;

  /// From the block's side to it.
  final double coverInset;

  /// Its corners.
  final double coverRadius;

  /// Whether it is at the block's end, not at its start.
  final bool coverAtEnd;

  /// Whether a track without a picture has a drawn one here.
  final bool hasEmptyCover;

  /// From the block's start to the text.
  final double start;

  /// From the text to the block's end.
  final double end;

  /// The same while a picture is at the end.
  final double endBesideCover;

  /// From the block's top to the name.
  final double titleTop;

  /// How much room the name has.
  final double titleHeight;

  /// The size of the name.
  final double titleSize;

  /// Its weight.
  final FontWeight titleWeight;

  /// From the block's top to the second line.
  final double secondTop;

  /// How much room it has.
  final double secondHeight;

  /// Its size.
  final double secondSize;

  /// Its weight.
  final FontWeight secondWeight;

  /// The largest text scale the block grows its letters by; its height stays.
  final double maxScale;

  /// How the words of one track give way to the next's; null for at once.
  final PlayerBarTextSwitch? textSwitch;

  /// How its picture does; null for at once.
  final FullPlayerCoverSwitch? coverSwitch;

  /// Whether the track's side is the other one in a language written from the
  /// right.
  final bool mirrors;

  /// A copy with the given parts replaced.
  FullPlayerHeadSpec copyWith({
    double? cover,
    double? coverTop,
    double? coverInset,
    double? coverRadius,
    bool? coverAtEnd,
    bool? hasEmptyCover,
    double? start,
    double? end,
    double? endBesideCover,
    double? titleTop,
    double? titleHeight,
    double? titleSize,
    FontWeight? titleWeight,
    double? secondTop,
    double? secondHeight,
    double? secondSize,
    FontWeight? secondWeight,
    double? maxScale,
    PlayerBarTextSwitch? Function()? textSwitch,
    FullPlayerCoverSwitch? Function()? coverSwitch,
    bool? mirrors,
  }) => FullPlayerHeadSpec(
    cover: cover ?? this.cover,
    coverTop: coverTop ?? this.coverTop,
    coverInset: coverInset ?? this.coverInset,
    coverRadius: coverRadius ?? this.coverRadius,
    coverAtEnd: coverAtEnd ?? this.coverAtEnd,
    hasEmptyCover: hasEmptyCover ?? this.hasEmptyCover,
    start: start ?? this.start,
    end: end ?? this.end,
    endBesideCover: endBesideCover ?? this.endBesideCover,
    titleTop: titleTop ?? this.titleTop,
    titleHeight: titleHeight ?? this.titleHeight,
    titleSize: titleSize ?? this.titleSize,
    titleWeight: titleWeight ?? this.titleWeight,
    secondTop: secondTop ?? this.secondTop,
    secondHeight: secondHeight ?? this.secondHeight,
    secondSize: secondSize ?? this.secondSize,
    secondWeight: secondWeight ?? this.secondWeight,
    maxScale: maxScale ?? this.maxScale,
    textSwitch: textSwitch == null ? this.textSwitch : textSwitch(),
    coverSwitch: coverSwitch == null ? this.coverSwitch : coverSwitch(),
    mirrors: mirrors ?? this.mirrors,
  );

  @override
  List<Object?> get props => [
    cover,
    coverTop,
    coverInset,
    coverRadius,
    coverAtEnd,
    hasEmptyCover,
    start,
    end,
    endBesideCover,
    titleTop,
    titleHeight,
    titleSize,
    titleWeight,
    secondTop,
    secondHeight,
    secondSize,
    secondWeight,
    maxScale,
    textSwitch,
    coverSwitch,
    mirrors,
  ];
}

/// How the picture of one track gives way to the next's: the old one shrinks
/// away, then the new one grows in its place.
@immutable
final class FullPlayerCoverSwitch extends Equatable {
  /// The motion.
  const FullPlayerCoverSwitch({
    this.half = const Duration(milliseconds: 125),
    this.smallest = 0.8,
    this.fadesFrom = 0.25,
  });

  /// How long each of the two takes.
  final Duration half;

  /// How small they get.
  final double smallest;

  /// Which share of the way the old one stays opaque.
  final double fadesFrom;

  /// A copy with the given parts replaced.
  FullPlayerCoverSwitch copyWith({
    Duration? half,
    double? smallest,
    double? fadesFrom,
  }) => FullPlayerCoverSwitch(
    half: half ?? this.half,
    smallest: smallest ?? this.smallest,
    fadesFrom: fadesFrom ?? this.fadesFrom,
  );

  @override
  List<Object?> get props => [half, smallest, fadesFrom];
}

/// The line that tells and moves the position.
@immutable
final class FullPlayerLineSpec extends Equatable {
  /// The spec.
  const FullPlayerLineSpec({
    this.top = 67,
    this.room = 44,
    this.middle = 22,
    this.inset = 21,
    this.reach = 16,
    this.height = 4,
    this.radius = 2,
    this.knob = 6,
    this.knobHeld = 8,
    this.grow = const MotionSpec(Duration(milliseconds: 120), Curves.linear),
    this.halo = 16,
    this.haloAlpha = 40 / 255,
    this.bufferedAlpha = 0.4,
    this.jump = const Duration(milliseconds: 225),
    this.tone = FullPlayerTone.accent,
  });

  /// From the block's top to its room.
  final double top;

  /// How tall the room is that takes hold of it.
  final double room;

  /// From the room's top to the middle of the line.
  final double middle;

  /// From the block's sides to the line.
  final double inset;

  /// How far past the line's ends the room goes.
  final double reach;

  /// How thick it is.
  final double height;

  /// How round its ends are.
  final double radius;

  /// The radius of its knob; 0 for none.
  final double knob;

  /// The same while it is held.
  final double knobHeld;

  /// How the one becomes the other.
  final MotionSpec grow;

  /// The radius of the press around the knob; 0 for none.
  final double halo;

  /// How much of the line's colour the press has.
  final double haloAlpha;

  /// How much of the line's colour what is buffered has.
  final double bufferedAlpha;

  /// How long the knob takes to vanish where it was and to grow where the next
  /// track has it.
  final Duration jump;

  /// Its colour.
  final FullPlayerTone tone;

  /// A copy with the given parts replaced.
  FullPlayerLineSpec copyWith({
    double? top,
    double? room,
    double? middle,
    double? inset,
    double? reach,
    double? height,
    double? radius,
    double? knob,
    double? knobHeld,
    MotionSpec? grow,
    double? halo,
    double? haloAlpha,
    double? bufferedAlpha,
    Duration? jump,
    FullPlayerTone? tone,
  }) => FullPlayerLineSpec(
    top: top ?? this.top,
    room: room ?? this.room,
    middle: middle ?? this.middle,
    inset: inset ?? this.inset,
    reach: reach ?? this.reach,
    height: height ?? this.height,
    radius: radius ?? this.radius,
    knob: knob ?? this.knob,
    knobHeld: knobHeld ?? this.knobHeld,
    grow: grow ?? this.grow,
    halo: halo ?? this.halo,
    haloAlpha: haloAlpha ?? this.haloAlpha,
    bufferedAlpha: bufferedAlpha ?? this.bufferedAlpha,
    jump: jump ?? this.jump,
    tone: tone ?? this.tone,
  );

  @override
  List<Object?> get props => [
    top,
    room,
    middle,
    inset,
    reach,
    height,
    radius,
    knob,
    knobHeld,
    grow,
    halo,
    haloAlpha,
    bufferedAlpha,
    jump,
    tone,
  ];
}

/// The two times under the line, and the speed button beside the second.
@immutable
final class FullPlayerTimeSpec extends Equatable {
  /// The spec.
  const FullPlayerTimeSpec({
    this.inset = 20,
    this.elapsedTop = 96,
    this.totalTop = 96,
    this.height = 16,
    this.size = 12,
    this.weight = FontWeight.w400,
    this.countsDown = false,
    this.unknown = '-:--',
    this.speed = const PlayerBarPartSpec(
      part: PlayerBarPart.speed,
      width: 36,
      height: 36,
    ),
    this.speedTop = 86,
    this.speedGap = 4,
  });

  /// From the block's sides to them.
  final double inset;

  /// From the block's top to the time that went by.
  final double elapsedTop;

  /// From the block's top to the other.
  final double totalTop;

  /// How much room they have.
  final double height;

  /// Their size.
  final double size;

  /// Their weight.
  final FontWeight weight;

  /// Whether the second tells what is left, not how long the track is.
  final bool countsDown;

  /// The second while the track's length is not known.
  final String unknown;

  /// The room of the speed button.
  final PlayerBarPartSpec speed;

  /// From the block's top to it.
  final double speedTop;

  /// From it to the second time.
  final double speedGap;

  /// A copy with the given parts replaced.
  FullPlayerTimeSpec copyWith({
    double? inset,
    double? elapsedTop,
    double? totalTop,
    double? height,
    double? size,
    FontWeight? weight,
    bool? countsDown,
    String? unknown,
    PlayerBarPartSpec? speed,
    double? speedTop,
    double? speedGap,
  }) => FullPlayerTimeSpec(
    inset: inset ?? this.inset,
    elapsedTop: elapsedTop ?? this.elapsedTop,
    totalTop: totalTop ?? this.totalTop,
    height: height ?? this.height,
    size: size ?? this.size,
    weight: weight ?? this.weight,
    countsDown: countsDown ?? this.countsDown,
    unknown: unknown ?? this.unknown,
    speed: speed ?? this.speed,
    speedTop: speedTop ?? this.speedTop,
    speedGap: speedGap ?? this.speedGap,
  );

  @override
  List<Object?> get props => [
    inset,
    elapsedTop,
    totalTop,
    height,
    size,
    weight,
    countsDown,
    unknown,
    speed,
    speedTop,
    speedGap,
  ];
}

/// One button of the row under the line.
@immutable
final class FullPlayerButtonSpec extends Equatable {
  /// The button of [part], a square of [size].
  const FullPlayerButtonSpec(
    this.part, {
    this.size = 48,
    this.glyph = 24,
    this.ink = 22,
  });

  /// Which one.
  final FullPlayerPart part;

  /// The side of its room.
  final double size;

  /// The size of its glyph.
  final double glyph;

  /// The radius of the press on it.
  final double ink;

  /// A copy with the given parts replaced.
  FullPlayerButtonSpec copyWith({
    FullPlayerPart? part,
    double? size,
    double? glyph,
    double? ink,
  }) => FullPlayerButtonSpec(
    part ?? this.part,
    size: size ?? this.size,
    glyph: glyph ?? this.glyph,
    ink: ink ?? this.ink,
  );

  @override
  List<Object?> get props => [part, size, glyph, ink];
}

/// The row of buttons under the line. It runs from left to right in every
/// language.
@immutable
final class FullPlayerTransportSpec extends Equatable {
  /// The spec.
  const FullPlayerTransportSpec({
    required this.buttons,
    this.top = 120,
    this.inset = 4,
    this.band,
    this.hasFullSteps = true,
  });

  /// Them, from the left. One the player does not have now leaves its place
  /// empty.
  final List<FullPlayerButtonSpec> buttons;

  /// From the block's top to them.
  final double top;

  /// From the block's sides to the first and the last.
  final double inset;

  /// Where those between the first and the last stand; null spreads all of
  /// them over the row.
  final FullPlayerBand? band;

  /// Whether the glyphs of the next and the previous are full; else the
  /// outlines of the stock icons.
  final bool hasFullSteps;

  /// A copy with the given parts replaced.
  FullPlayerTransportSpec copyWith({
    List<FullPlayerButtonSpec>? buttons,
    double? top,
    double? inset,
    FullPlayerBand? Function()? band,
    bool? hasFullSteps,
  }) => FullPlayerTransportSpec(
    buttons: buttons ?? this.buttons,
    top: top ?? this.top,
    inset: inset ?? this.inset,
    band: band == null ? this.band : band(),
    hasFullSteps: hasFullSteps ?? this.hasFullSteps,
  );

  @override
  List<Object?> get props => [buttons, top, inset, band, hasFullSteps];
}

/// The middle of a row, with a widest width.
@immutable
final class FullPlayerBand extends Equatable {
  /// A band [inset] from both sides and [most] wide.
  const FullPlayerBand({required this.inset, required this.most});

  /// From the row's sides.
  final double inset;

  /// How wide it gets.
  final double most;

  /// How wide it is in a row of [width].
  double widthIn(double width) => math.min(width - inset * 2, most);

  @override
  List<Object?> get props => [inset, most];
}

/// The block of controls.
@immutable
final class FullPlayerControlsSpec extends Equatable {
  /// The spec.
  const FullPlayerControlsSpec({
    required this.transport,
    this.height = 179,
    this.head = const FullPlayerHeadSpec(),
    this.line = const FullPlayerLineSpec(),
    this.time = const FullPlayerTimeSpec(),
    this.speed = const PlayerBarSpeedSpec(),
    this.toggle = const PlayerBarToggleSpec(),
    this.action,
    this.shadow = 0,
    this.hasDivider = true,
  });

  /// How tall it is, without what the screen's edge takes.
  final double height;

  /// The track.
  final FullPlayerHeadSpec head;

  /// The line.
  final FullPlayerLineSpec line;

  /// The times and the speed button.
  final FullPlayerTimeSpec time;

  /// The speed on its button.
  final PlayerBarSpeedSpec speed;

  /// The row of buttons.
  final FullPlayerTransportSpec transport;

  /// The glyph of play and pause.
  final PlayerBarToggleSpec toggle;

  /// The button of the actions beside the track; null where it is in the row,
  /// or nowhere.
  final FullPlayerCornerSpec? action;

  /// How far its shadow goes over the list; 0 for none.
  final double shadow;

  /// Whether a hairline is between it and the list.
  final bool hasDivider;

  /// A copy with the given parts replaced.
  FullPlayerControlsSpec copyWith({
    double? height,
    FullPlayerHeadSpec? head,
    FullPlayerLineSpec? line,
    FullPlayerTimeSpec? time,
    PlayerBarSpeedSpec? speed,
    FullPlayerTransportSpec? transport,
    PlayerBarToggleSpec? toggle,
    FullPlayerCornerSpec? Function()? action,
    double? shadow,
    bool? hasDivider,
  }) => FullPlayerControlsSpec(
    height: height ?? this.height,
    head: head ?? this.head,
    line: line ?? this.line,
    time: time ?? this.time,
    speed: speed ?? this.speed,
    transport: transport ?? this.transport,
    toggle: toggle ?? this.toggle,
    action: action == null ? this.action : action(),
    shadow: shadow ?? this.shadow,
    hasDivider: hasDivider ?? this.hasDivider,
  );

  @override
  List<Object?> get props => [
    height,
    head,
    line,
    time,
    speed,
    transport,
    toggle,
    action,
    shadow,
    hasDivider,
  ];
}

/// A button at the end of the track's lines.
@immutable
final class FullPlayerCornerSpec extends Equatable {
  /// The spec.
  const FullPlayerCornerSpec({
    required this.button,
    required this.top,
    required this.end,
  });

  /// The button.
  final FullPlayerButtonSpec button;

  /// From the block's top to it.
  final double top;

  /// From it to the block's end.
  final double end;

  @override
  List<Object?> get props => [button, top, end];
}

/// How far down a sheet's list begins as it opens.
abstract interface class FullPlayerRestRule {
  /// The room over the first of [rows] rows, each of [extent], in a list of
  /// [viewport] on a page of [height] between the screen's own bars, with
  /// [controls] below.
  double of({
    required double height,
    required double viewport,
    required double controls,
    required int rows,
    required double extent,
  });
}

/// A list that fits leaves what is over above it; a longer one begins at a
/// [share] of the height, with [least] of it seen.
@immutable
final class FullPlayerRest$ByShare extends Equatable
    implements FullPlayerRestRule {
  /// The rule.
  const FullPlayerRest$ByShare({
    this.share = 0.3,
    this.least = 150,
    this.gap = 8,
    this.head = 11,
  });

  /// How much of the height is over a long list.
  final double share;

  /// How much of the list is seen at least.
  final double least;

  /// How much further down it is.
  final double gap;

  /// What a list that fits leaves for the sheet's own upper edge.
  final double head;

  @override
  double of({
    required double height,
    required double viewport,
    required double controls,
    required int rows,
    required double extent,
  }) {
    final content = controls + head + rows * extent;
    final over = content < height ? height - content : height * share;
    return math.max(0, math.min(over + gap, height - (controls + least)));
  }

  @override
  List<Object?> get props => [share, least, gap, head];
}

/// So many [rows] are seen.
@immutable
final class FullPlayerRest$ByRows extends Equatable
    implements FullPlayerRestRule {
  /// The rule.
  const FullPlayerRest$ByRows(this.rows);

  /// How many.
  final double rows;

  @override
  double of({
    required double height,
    required double viewport,
    required double controls,
    required int rows,
    required double extent,
  }) => math.max(0, viewport - (extent * this.rows).floorToDouble());

  @override
  List<Object?> get props => [rows];
}

/// The bar that a sheet pulled up to the top gets.
@immutable
final class FullPlayerHeaderSpec extends Equatable {
  /// The spec.
  const FullPlayerHeaderSpec({
    this.height = 56,
    this.shownFrom = 12,
    this.rest = 7,
    this.titleSize = 20,
    this.titleWeight = FontWeight.w600,
    this.titleInset = 72,
    this.fieldSize = 18,
    this.button = 48,
    this.glyph = 24,
    this.fade = const MotionSpec(
      Duration(milliseconds: 320),
      Cubic(0.23, 1, 0.32, 1),
    ),
  });

  /// How tall it is.
  final double height;

  /// How near the first row comes to it as it shows.
  final double shownFrom;

  /// How near it stays.
  final double rest;

  /// The size of its title.
  final double titleSize;

  /// Its weight.
  final FontWeight titleWeight;

  /// From the bar's start to it.
  final double titleInset;

  /// The size of what is typed in its search.
  final double fieldSize;

  /// The side of its buttons.
  final double button;

  /// The size of their glyphs.
  final double glyph;

  /// How it comes and goes.
  final MotionSpec fade;

  /// A copy with the given parts replaced.
  FullPlayerHeaderSpec copyWith({
    double? height,
    double? shownFrom,
    double? rest,
    double? titleSize,
    FontWeight? titleWeight,
    double? titleInset,
    double? fieldSize,
    double? button,
    double? glyph,
    MotionSpec? fade,
  }) => FullPlayerHeaderSpec(
    height: height ?? this.height,
    shownFrom: shownFrom ?? this.shownFrom,
    rest: rest ?? this.rest,
    titleSize: titleSize ?? this.titleSize,
    titleWeight: titleWeight ?? this.titleWeight,
    titleInset: titleInset ?? this.titleInset,
    fieldSize: fieldSize ?? this.fieldSize,
    button: button ?? this.button,
    glyph: glyph ?? this.glyph,
    fade: fade ?? this.fade,
  );

  @override
  List<Object?> get props => [
    height,
    shownFrom,
    rest,
    titleSize,
    titleWeight,
    titleInset,
    fieldSize,
    button,
    glyph,
    fade,
  ];
}

/// The sheet.
@immutable
final class FullPlayerSheetSpec extends Equatable {
  /// The spec.
  const FullPlayerSheetSpec({
    this.rest = const FullPlayerRest$ByShare(),
    this.header = const FullPlayerHeaderSpec(),
    this.headGap = 24,
    this.searchGap = 8,
    this.snap = const MotionSpec(Duration(milliseconds: 250), Curves.easeOut),
    this.radius = 24,
    this.float = 0,
    this.handle = const Size(36, 4),
    this.handleTop = 10,
    this.opening = const ChromeSheetOpening.slide(
      open: Duration(milliseconds: 400),
      close: Duration(milliseconds: 250),
    ),
    this.listComes = const MotionSpec(
      Duration(milliseconds: 420),
      Cubic(0.23, 1, 0.32, 1),
    ),
    this.cover = const FullPlayerCoverSpec(),
  });

  /// How far down the list begins.
  final FullPlayerRestRule rest;

  /// The bar at the top; null for none, and no search then.
  final FullPlayerHeaderSpec? header;

  /// From the sheet's top to its first row.
  final double headGap;

  /// The same from the bar at the top while there is a search.
  final double searchGap;

  /// How a list let go between its two places goes on up.
  final MotionSpec snap;

  /// Its corners.
  final double radius;

  /// How far it floats off the screen's edges until its list is scrolled.
  final double float;

  /// The bar that tells it can be pulled.
  final Size handle;

  /// From the sheet's top to it.
  final double handleTop;

  /// How it opens and closes.
  final ChromeSheetOpening opening;

  /// How the list comes when a second track does.
  final MotionSpec listComes;

  /// The large picture.
  final FullPlayerCoverSpec cover;

  /// A copy with the given parts replaced.
  FullPlayerSheetSpec copyWith({
    FullPlayerRestRule? rest,
    FullPlayerHeaderSpec? Function()? header,
    double? headGap,
    double? searchGap,
    MotionSpec? snap,
    double? radius,
    double? float,
    Size? handle,
    double? handleTop,
    ChromeSheetOpening? opening,
    MotionSpec? listComes,
    FullPlayerCoverSpec? cover,
  }) => FullPlayerSheetSpec(
    rest: rest ?? this.rest,
    header: header == null ? this.header : header(),
    headGap: headGap ?? this.headGap,
    searchGap: searchGap ?? this.searchGap,
    snap: snap ?? this.snap,
    radius: radius ?? this.radius,
    float: float ?? this.float,
    handle: handle ?? this.handle,
    handleTop: handleTop ?? this.handleTop,
    opening: opening ?? this.opening,
    listComes: listComes ?? this.listComes,
    cover: cover ?? this.cover,
  );

  @override
  List<Object?> get props => [
    rest,
    header,
    headGap,
    searchGap,
    snap,
    radius,
    float,
    handle,
    handleTop,
    opening,
    listComes,
    cover,
  ];
}

/// The track's picture shown large over the sheet.
@immutable
final class FullPlayerCoverSpec extends Equatable {
  /// The spec.
  const FullPlayerCoverSpec({
    this.inset = 30,
    this.most = double.infinity,
    this.radius = 8,
    this.from = 0.9,
    this.flies = false,
    this.blur = 20,
    this.motion = const MotionSpec(
      Duration(milliseconds: 180),
      Cubic(0.25, 0.1, 0.25, 1),
    ),
  });

  /// From the screen's sides to it.
  final double inset;

  /// How large it gets.
  final double most;

  /// Its corners.
  final double radius;

  /// How large it is as it starts to come, where it does not fly.
  final double from;

  /// Whether it comes out of the small picture.
  final bool flies;

  /// How much of a blur is behind it.
  final double blur;

  /// How it comes and goes.
  final MotionSpec motion;

  /// A copy with the given parts replaced.
  FullPlayerCoverSpec copyWith({
    double? inset,
    double? most,
    double? radius,
    double? from,
    bool? flies,
    double? blur,
    MotionSpec? motion,
  }) => FullPlayerCoverSpec(
    inset: inset ?? this.inset,
    most: most ?? this.most,
    radius: radius ?? this.radius,
    from: from ?? this.from,
    flies: flies ?? this.flies,
    blur: blur ?? this.blur,
    motion: motion ?? this.motion,
  );

  @override
  List<Object?> get props => [inset, most, radius, from, flies, blur, motion];
}

/// When a row's picture has the glyph of play over it.
enum FullPlayerRowGlyph {
  /// On every row.
  always,

  /// On the row that plays, and on one under a pointer.
  playing,
}

/// The rows of the list.
@immutable
final class FullPlayerRowSpec extends Equatable {
  /// The spec.
  const FullPlayerRowSpec({
    this.extent = 56,
    this.cover = 44,
    this.coverInset = 12,
    this.coverRadius = 22,
    this.glyph = FullPlayerRowGlyph.always,
    this.toggle = const PlayerBarToggleSpec(size: Size(44, 44), ring: 38),
    this.start = 72,
    this.titleTop = 9,
    this.titleSize = 15,
    this.titleWeight = FontWeight.w600,
    this.secondTop = 29,
    this.secondSize = 13,
    this.maxScale = 1.2,
    this.more = 42,
    this.moreEnd = 5,
    this.end = 16,
    this.dividerStart = 72,
    this.inset = 0,
    this.blockRadius = 0,
    this.endExtent = 56,
  });

  /// How tall a row is.
  final double extent;

  /// The side of its picture.
  final double cover;

  /// From the row's start to it.
  final double coverInset;

  /// Its corners.
  final double coverRadius;

  /// When the glyph of play is over it.
  final FullPlayerRowGlyph glyph;

  /// That glyph.
  final PlayerBarToggleSpec toggle;

  /// From the row's start to its words.
  final double start;

  /// From the row's top to the name.
  final double titleTop;

  /// The size of the name.
  final double titleSize;

  /// Its weight.
  final FontWeight titleWeight;

  /// From the row's top to the second line.
  final double secondTop;

  /// Its size.
  final double secondSize;

  /// The largest text scale a row grows its letters by; its height stays.
  final double maxScale;

  /// The side of the button of the row's actions; 0 for no button, and the
  /// menu then opens by a hold and a secondary click alone.
  final double more;

  /// From that button to the row's end.
  final double moreEnd;

  /// From the words to the row's end, where there is no button.
  final double end;

  /// From the row's start to the hairline under it; null for none.
  final double? dividerStart;

  /// From the list's sides to the rows.
  final double inset;

  /// The corners of the block they make; 0 for no block.
  final double blockRadius;

  /// How tall the row is that tells of more to load.
  final double endExtent;

  /// A copy with the given parts replaced.
  FullPlayerRowSpec copyWith({
    double? extent,
    double? cover,
    double? coverInset,
    double? coverRadius,
    FullPlayerRowGlyph? glyph,
    PlayerBarToggleSpec? toggle,
    double? start,
    double? titleTop,
    double? titleSize,
    FontWeight? titleWeight,
    double? secondTop,
    double? secondSize,
    double? maxScale,
    double? more,
    double? moreEnd,
    double? end,
    double? Function()? dividerStart,
    double? inset,
    double? blockRadius,
    double? endExtent,
  }) => FullPlayerRowSpec(
    extent: extent ?? this.extent,
    cover: cover ?? this.cover,
    coverInset: coverInset ?? this.coverInset,
    coverRadius: coverRadius ?? this.coverRadius,
    glyph: glyph ?? this.glyph,
    toggle: toggle ?? this.toggle,
    start: start ?? this.start,
    titleTop: titleTop ?? this.titleTop,
    titleSize: titleSize ?? this.titleSize,
    titleWeight: titleWeight ?? this.titleWeight,
    secondTop: secondTop ?? this.secondTop,
    secondSize: secondSize ?? this.secondSize,
    maxScale: maxScale ?? this.maxScale,
    more: more ?? this.more,
    moreEnd: moreEnd ?? this.moreEnd,
    end: end ?? this.end,
    dividerStart: dividerStart == null ? this.dividerStart : dividerStart(),
    inset: inset ?? this.inset,
    blockRadius: blockRadius ?? this.blockRadius,
    endExtent: endExtent ?? this.endExtent,
  );

  @override
  List<Object?> get props => [
    extent,
    cover,
    coverInset,
    coverRadius,
    glyph,
    toggle,
    start,
    titleTop,
    titleSize,
    titleWeight,
    secondTop,
    secondSize,
    maxScale,
    more,
    moreEnd,
    end,
    dividerStart,
    inset,
    blockRadius,
    endExtent,
  ];
}

/// The panel under the player bar.
@immutable
final class FullPlayerPanelSpec extends Equatable {
  /// The spec.
  const FullPlayerPanelSpec({
    this.width = 344,
    this.listHeight = 280,
    this.leastRows = 2,
    this.padding = const EdgeInsets.only(top: 6, bottom: 12),
    this.radius = 8,
    this.elevation = 8,
    this.margin = 10,
    this.head = 36,
    this.headInset = 17,
    this.headSize = 13,
    this.order = const FullPlayerButtonSpec(
      FullPlayerPart.order,
      size: 30,
      glyph: 18,
      ink: 12,
    ),
    this.fade = const MotionSpec(Duration(milliseconds: 150), Curves.linear),
  });

  /// How wide it is.
  final double width;

  /// How tall its list gets.
  final double listHeight;

  /// The fewest rows it opens for.
  final int leastRows;

  /// Around the list.
  final EdgeInsets padding;

  /// Its corners.
  final double radius;

  /// How far its shadow goes.
  final double elevation;

  /// From the window's sides.
  final double margin;

  /// How tall the row with the title and the order button is; 0 for none.
  final double head;

  /// From the panel's sides to what is in that row.
  final double headInset;

  /// The size of its title.
  final double headSize;

  /// The order button in it.
  final FullPlayerButtonSpec order;

  /// How it comes and goes.
  final MotionSpec fade;

  /// A copy with the given parts replaced.
  FullPlayerPanelSpec copyWith({
    double? width,
    double? listHeight,
    int? leastRows,
    EdgeInsets? padding,
    double? radius,
    double? elevation,
    double? margin,
    double? head,
    double? headInset,
    double? headSize,
    FullPlayerButtonSpec? order,
    MotionSpec? fade,
  }) => FullPlayerPanelSpec(
    width: width ?? this.width,
    listHeight: listHeight ?? this.listHeight,
    leastRows: leastRows ?? this.leastRows,
    padding: padding ?? this.padding,
    radius: radius ?? this.radius,
    elevation: elevation ?? this.elevation,
    margin: margin ?? this.margin,
    head: head ?? this.head,
    headInset: headInset ?? this.headInset,
    headSize: headSize ?? this.headSize,
    order: order ?? this.order,
    fade: fade ?? this.fade,
  );

  @override
  List<Object?> get props => [
    width,
    listHeight,
    leastRows,
    padding,
    radius,
    elevation,
    margin,
    head,
    headInset,
    headSize,
    order,
    fade,
  ];
}

/// What stands in the list when a search finds nothing.
@immutable
final class FullPlayerNothingSpec extends Equatable {
  /// The spec.
  const FullPlayerNothingSpec({
    this.inset = 40,
    this.glyph = 72,
    this.titleGap = 11,
    this.titleSize = 17,
    this.titleWeight = FontWeight.w600,
    this.textGap = 6,
    this.textSize = 15,
  });

  /// From the list's sides to the words.
  final double inset;

  /// The size of the glyph over them.
  final double glyph;

  /// From it to the title.
  final double titleGap;

  /// The size of the title.
  final double titleSize;

  /// Its weight.
  final FontWeight titleWeight;

  /// From it to the text.
  final double textGap;

  /// The size of the text.
  final double textSize;

  /// A copy with the given parts replaced.
  FullPlayerNothingSpec copyWith({
    double? inset,
    double? glyph,
    double? titleGap,
    double? titleSize,
    FontWeight? titleWeight,
    double? textGap,
    double? textSize,
  }) => FullPlayerNothingSpec(
    inset: inset ?? this.inset,
    glyph: glyph ?? this.glyph,
    titleGap: titleGap ?? this.titleGap,
    titleSize: titleSize ?? this.titleSize,
    titleWeight: titleWeight ?? this.titleWeight,
    textGap: textGap ?? this.textGap,
    textSize: textSize ?? this.textSize,
  );

  @override
  List<Object?> get props => [
    inset,
    glyph,
    titleGap,
    titleSize,
    titleWeight,
    textGap,
    textSize,
  ];
}
