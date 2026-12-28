import 'dart:math' as math;
import 'dart:ui' show Color, Offset, Size;

import 'package:chrome_foundation/chrome_foundation.dart' show ChromeWidthClass;
import 'package:flutter/foundation.dart';
import 'package:message_media/src/motion/media_round_motion.dart';
import 'package:message_media/src/policy/row/media_round_ring_look.dart';
import 'package:message_media/src/policy/row/media_voice_row_look.dart'
    show MediaOnceMark;

/// How large a round video is at rest.
@immutable
final class MediaRoundSize {
  /// [windowShare] of the window's shorter side; or [compact] in a compact
  /// window and [regular] in any other.
  const MediaRoundSize({this.windowShare, this.compact = 240, double? regular})
    : regular = regular ?? compact;

  /// The share of the window's shorter side it takes, or null where its size
  /// does not follow the window.
  final double? windowShare;

  /// Its size in a compact window.
  final double compact;

  /// Its size in a wider one.
  final double regular;

  /// The size in a window whose shorter side is [windowSide], of
  /// [widthClass]; never wider than [available].
  double sizeOf({
    required double windowSide,
    required ChromeWidthClass widthClass,
    required double available,
  }) {
    final own = switch (windowShare) {
      final share? => (windowSide * share).floorToDouble(),
      null => widthClass == ChromeWidthClass.compact ? compact : regular,
    };
    return math.max(0, math.min(own, available));
  }
}

/// The time on a round video: a pill at the circle's lower left with a mark
/// after the time.
@immutable
final class MediaRoundClockLook {
  /// A pill of the given values.
  const MediaRoundClockLook({
    this.height = 17,
    this.radius = 6,
    this.left = 4,
    this.bottom = 5.5,
    this.growthShift = 0,
    this.textLeft = 4,
    this.textTop = 1.7,
    this.textSize = 12,
    this.trailing = 4,
    this.markRoom = 14,
    this.dotRadius = 3,
    this.dotAt = const Offset(8, 8.3),
    this.bars,
    this.barsAt = const Offset(2, 2.3),
    this.mutedSize = 14,
    this.background = const Color(0x59000000),
    this.color = const Color(0xFFFFFFFF),
  });

  /// The pill's height.
  final double height;

  /// Its corners.
  final double radius;

  /// How far right of the circle's left edge it stands at rest.
  final double left;

  /// How far above the circle's bottom it stands.
  final double bottom;

  /// How much of the circle's growth it moves right by, on a message of the
  /// user's own.
  final double growthShift;

  /// The time's left in the pill.
  final double textLeft;

  /// The time's top in the pill.
  final double textTop;

  /// The time's size.
  final double textSize;

  /// What stays free after the time where no mark follows it.
  final double trailing;

  /// The room a mark takes after that.
  final double markRoom;

  /// The radius of the mark of an item nobody saw yet.
  final double dotRadius;

  /// That mark's middle, from the time's right and the pill's top.
  final Offset dotAt;

  /// The bars that move in the mark's place while the item plays, or null
  /// where nothing takes it.
  final MediaRoundBars? bars;

  /// The top left of the bars' box, from the time's right and the pill's
  /// top.
  final Offset barsAt;

  /// The size of the crossed speaker (`MediaRoundRowPolicy.mutedMark`).
  final double mutedSize;

  /// The pill's colour.
  final Color background;

  /// The colour of the time and its marks.
  final Color color;

  /// The pill's width round a time [textWidth] wide, with a mark or not.
  double widthOf(double textWidth, {required bool hasMark}) =>
      textLeft + textWidth + trailing + (hasMark ? markRoom : 0);

  /// This pill with some values replaced; [bars] are cleared with
  /// [replaceBars].
  MediaRoundClockLook copyWith({
    double? height,
    double? radius,
    double? left,
    double? bottom,
    double? growthShift,
    double? textLeft,
    double? textTop,
    double? textSize,
    double? trailing,
    double? markRoom,
    double? dotRadius,
    Offset? dotAt,
    MediaRoundBars? bars,
    bool replaceBars = false,
    Offset? barsAt,
    double? mutedSize,
    Color? background,
    Color? color,
  }) => MediaRoundClockLook(
    height: height ?? this.height,
    radius: radius ?? this.radius,
    left: left ?? this.left,
    bottom: bottom ?? this.bottom,
    growthShift: growthShift ?? this.growthShift,
    textLeft: textLeft ?? this.textLeft,
    textTop: textTop ?? this.textTop,
    textSize: textSize ?? this.textSize,
    trailing: trailing ?? this.trailing,
    markRoom: markRoom ?? this.markRoom,
    dotRadius: dotRadius ?? this.dotRadius,
    dotAt: dotAt ?? this.dotAt,
    bars: replaceBars ? bars : bars ?? this.bars,
    barsAt: barsAt ?? this.barsAt,
    mutedSize: mutedSize ?? this.mutedSize,
    background: background ?? this.background,
    color: color ?? this.color,
  );
}

/// The transcribe button beside a round video.
@immutable
final class MediaRoundButtonLook {
  /// A button of the given values.
  const MediaRoundButtonLook({
    this.extent = 32,
    this.gap = 12,
    this.radius = 16,
    this.bottom = 0,
    this.background = const Color(0x59000000),
    this.color = const Color(0xFFFFFFFF),
  });

  /// Its side.
  final double extent;

  /// What stays free between it and the circle.
  final double gap;

  /// Its corners.
  final double radius;

  /// How far above the circle's bottom it stands.
  final double bottom;

  /// Its colour.
  final Color background;

  /// The colour of what is on it.
  final Color color;

  /// The width a message keeps for it.
  double get room => extent + gap;
}

/// What shows while a side of a playing round is held to scan it.
@immutable
final class MediaRoundScanLook {
  /// Marks of the given values.
  const MediaRoundScanLook({
    this.lens = const Color(0x50FFFFFF),
    this.color = const Color(0xFFFFFFFF),
    this.textSize = 12,
    this.fade = const Duration(milliseconds: 150),
    this.run = const Duration(milliseconds: 800),
    this.box = 32,
    this.shift = 10,
    this.step = 18,
    this.mark = const Size(16, 18),
    this.textShift = 32,
    this.textDrop = 47,
  });

  /// A lens at the side, three marks running over it, the seconds under
  /// them.
  static const MediaRoundScanLook android = MediaRoundScanLook();

  /// The colour of the lens the side is covered with: a circle as large as
  /// the picture, its middle on the picture's edge.
  final Color lens;

  /// The colour of the marks and the seconds.
  final Color color;

  /// The seconds' size.
  final double textSize;

  /// How long all of it takes to come, and to go.
  final Duration fade;

  /// How long the marks take for one run.
  final Duration run;

  /// The height of the marks' box, which stands in the picture's middle.
  final double box;

  /// The first mark's distance from the line three quarters of the way to
  /// the side.
  final double shift;

  /// The next mark's distance from it.
  final double step;

  /// A mark's size: a triangle that points to the side.
  final Size mark;

  /// How far outward of that line the middle of the seconds is.
  final double textShift;

  /// How far under the top of the marks' box their base line is.
  final double textDrop;

  // A mark comes over a fifth of the run, stands for another and goes over a
  // third; each starts a fifth after the one before.
  static const double _part = .2;

  /// The opacity of the three marks, from the middle of the picture out,
  /// after [time].
  List<double> markOpacities(Duration time) {
    final way = time.inMicroseconds / run.inMicroseconds % 1;
    return [
      for (var index = 0; index < 3; index++) _markAt(way / _part - index),
    ];
  }

  // A mark [parts] fifths of the run after its own start.
  static double _markAt(double parts) => switch (parts) {
    <= 0 || >= 3 => 0,
    < 1 => parts,
    < 2 => 1,
    _ => 3 - parts,
  };

  double _line(Size size, {required bool forward}) =>
      size.width * (forward ? .75 : .25);

  double _top(Size size) => (size.height - box) / 2;

  /// The point of the base of each mark in a picture of [size]: its x, and
  /// the top of the marks' box.
  List<Offset> marksAt(Size size, {required bool forward}) => [
    for (var index = 0; index < 3; index++)
      Offset(
        _line(size, forward: forward) +
            (shift + index * step) * (forward ? 1 : -1),
        _top(size),
      ),
  ];

  /// The middle of the seconds' base line in a picture of [size].
  Offset textAt(Size size, {required bool forward}) => Offset(
    _line(size, forward: forward) + textShift * (forward ? 1 : -1),
    _top(size) + textDrop,
  );
}

/// The glyph in the middle of a paused round video.
@immutable
final class MediaRoundPausedGlyph {
  /// A play glyph [extent] high that comes from [fromScale] of its size.
  const MediaRoundPausedGlyph({
    this.extent = 18,
    this.fromScale = 2.4,
    this.color = const Color(0xFFFFFFFF),
  });

  /// Its height.
  final double extent;

  /// The scale it starts at.
  final double fromScale;

  /// Its colour.
  final Color color;
}

/// The look of a round video's row: every size, colour and time of it.
///
/// | Part | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | Circle at rest | 0.6 of the window's shorter side | 212, 240 in a wide window | 240 | 240, 280 in a wide window |
/// | Time | pill of 17, moving bars while it plays | pill of 18 | pill of 17 | pill of 18 |
/// | Transcribe button | 32, 12 beside | 30, 8 beside | 28, 8 beside | 32, 8 beside |
/// | Paused | the ring's knob | the ring's knob and a play glyph | the ring's knob | a play control |
/// | Seen once | a mark at the control's edge | a mark lower right of the control | as android | as android |
/// | Side held | a lens, three marks, the seconds | — | — | — |
///
/// The ring has a table of its own ([MediaRoundRingLook]).
@immutable
final class MediaRoundRowLook {
  /// A look of the given parts.
  const MediaRoundRowLook({
    required this.size,
    required this.ring,
    this.clock = const MediaRoundClockLook(),
    this.button = const MediaRoundButtonLook(),
    this.scan = MediaRoundScanLook.android,
    this.pausedGlyph,
    this.controlExtent = 44,
    this.once = const MediaOnceMark(shift: Offset(18, 18), clear: 1.33),
    this.pictureOutset = 0,
    this.discScrim = const Color(0x40000000),
  });

  /// See the table.
  static const MediaRoundRowLook android = MediaRoundRowLook(
    size: MediaRoundSize(windowShare: .6),
    pictureOutset: 2,
    ring: MediaRoundRingLook.android,
    clock: MediaRoundClockLook(growthShift: .2, bars: MediaRoundBars.android),
  );

  /// See the table.
  static const MediaRoundRowLook ios = MediaRoundRowLook(
    size: MediaRoundSize(compact: 212, regular: 240),
    ring: MediaRoundRingLook.ios,
    clock: MediaRoundClockLook(
      height: 18,
      radius: 9,
      textLeft: 5,
      trailing: 5,
      textSize: 11,
      textTop: 2,
      markRoom: 10,
      dotRadius: 2,
      dotAt: Offset(8, 9),
    ),
    button: MediaRoundButtonLook(extent: 30, gap: 8, radius: 15),
    pausedGlyph: MediaRoundPausedGlyph(),
    once: MediaOnceMark(shift: Offset(37, 37)),
  );

  /// See the table.
  static const MediaRoundRowLook desktop = MediaRoundRowLook(
    size: MediaRoundSize(),
    ring: MediaRoundRingLook.desktop,
    button: MediaRoundButtonLook(extent: 28, gap: 8, radius: 14),
  );

  /// See the table.
  static const MediaRoundRowLook web = MediaRoundRowLook(
    size: MediaRoundSize(regular: 280),
    ring: MediaRoundRingLook.web,
    clock: MediaRoundClockLook(
      height: 18,
      radius: 9,
      textLeft: 6,
      trailing: 6,
      markRoom: 18,
      mutedSize: 16,
    ),
    button: MediaRoundButtonLook(gap: 8),
    pausedGlyph: MediaRoundPausedGlyph(extent: 24, fromScale: 1),
  );

  /// Its size at rest.
  final MediaRoundSize size;

  /// Its progress ring.
  final MediaRoundRingLook ring;

  /// Its time.
  final MediaRoundClockLook clock;

  /// Its transcribe button.
  final MediaRoundButtonLook button;

  /// What shows while a side is held.
  final MediaRoundScanLook scan;

  /// The glyph in the middle while it is paused, or null for none.
  final MediaRoundPausedGlyph? pausedGlyph;

  /// The side of the control in the middle of a round that is not here yet,
  /// or is seen once.
  final double controlExtent;

  /// The mark on the control of one that is seen once.
  final MediaOnceMark once;

  /// How far the player's picture reaches past the circle that clips it.
  final double pictureOutset;

  /// What darkens the picture under the play glyph once the round is a row
  /// with its transcript.
  final Color discScrim;

  /// This look with some parts replaced; [pausedGlyph] is cleared with
  /// [replacePausedGlyph].
  MediaRoundRowLook copyWith({
    MediaRoundSize? size,
    MediaRoundRingLook? ring,
    MediaRoundClockLook? clock,
    MediaRoundButtonLook? button,
    MediaRoundScanLook? scan,
    MediaRoundPausedGlyph? pausedGlyph,
    bool replacePausedGlyph = false,
    double? controlExtent,
    MediaOnceMark? once,
    double? pictureOutset,
    Color? discScrim,
  }) => MediaRoundRowLook(
    size: size ?? this.size,
    ring: ring ?? this.ring,
    clock: clock ?? this.clock,
    button: button ?? this.button,
    scan: scan ?? this.scan,
    pausedGlyph: replacePausedGlyph
        ? pausedGlyph
        : pausedGlyph ?? this.pausedGlyph,
    controlExtent: controlExtent ?? this.controlExtent,
    once: once ?? this.once,
    pictureOutset: pictureOutset ?? this.pictureOutset,
    discScrim: discScrim ?? this.discScrim,
  );
}
