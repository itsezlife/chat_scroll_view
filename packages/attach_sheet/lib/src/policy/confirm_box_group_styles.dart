import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

/// A media group of a confirm box and how its pictures are moved by hand.
@immutable
final class ConfirmBoxGroupStyle {
  /// Every value given.
  const ConfirmBoxGroupStyle({
    required this.radius,
    required this.reorders,
    required this.slop,
    required this.hold,
    required this.shrink,
    required this.lift,
    required this.neighbours,
    required this.settle,
    required this.scrollEdge,
    required this.scrollSpeed,
    required this.heldCursor,
  });

  /// Outer corners of 6. A picture is moved as soon as the mouse moves: all
  /// shrink by 5 a side in 150 ms, those beside the gap go 5 apart in 150 ms,
  /// and a drop settles in 200 ms. Held 24 from the edge of the list it scrolls,
  /// up to 600 a second.
  static const ConfirmBoxGroupStyle $Desktop = ConfirmBoxGroupStyle(
    radius: 6,
    reorders: true,
    slop: 1,
    hold: Duration(milliseconds: 500),
    shrink: 5,
    lift: MotionSpec(Duration(milliseconds: 150), Curves.linear),
    neighbours: MotionSpec(Duration(milliseconds: 150), Curves.linear),
    settle: MotionSpec(Duration(milliseconds: 200), Curves.linear),
    scrollEdge: 24,
    scrollSpeed: 600,
    heldCursor: SystemMouseCursors.move,
  );

  /// [$Desktop] with a closed hand on a held picture: macOS has no cursor of its
  /// own for moving.
  static final ConfirmBoxGroupStyle $MacOS = $Desktop.copyWith(
    heldCursor: SystemMouseCursors.grabbing,
  );

  /// Square corners, nothing moves.
  static const ConfirmBoxGroupStyle $Web = ConfirmBoxGroupStyle(
    radius: 0,
    reorders: false,
    slop: 0,
    hold: Duration.zero,
    shrink: 0,
    lift: MotionSpec(Duration.zero, Curves.linear),
    neighbours: MotionSpec(Duration.zero, Curves.linear),
    settle: MotionSpec(Duration.zero, Curves.linear),
    scrollEdge: 0,
    scrollSpeed: 0,
    heldCursor: MouseCursor.defer,
  );

  /// The corners of the group; those between its pictures are square.
  final double radius;

  /// Whether its pictures are put in another order by a drag.
  final bool reorders;

  /// How far the pressed mouse moves before the picture comes with it; up to
  /// there it is a click.
  final double slop;

  /// How long a press that does not move takes to lift the picture. A finger
  /// has to wait for it: one that moves earlier scrolls.
  final Duration hold;

  /// How much each picture loses on each side while one is held, and how far
  /// the two beside the gap go apart.
  final double shrink;

  /// All pictures shrinking and their buttons fading as one is lifted, and
  /// back as it is dropped.
  final MotionSpec lift;

  /// The two beside the gap going apart, and back.
  final MotionSpec neighbours;

  /// The pictures and the height of the group going to a new layout: after a
  /// drop, and as an edit gives a picture another ratio. A picture on its own
  /// goes to its size by it too. One whose size is read for the first time is
  /// in its place at once.
  final MotionSpec settle;

  /// How near the edge of the list the pointer brings the list to scroll while
  /// a picture is held.
  final double scrollEdge;

  /// How fast it scrolls at the most, in logical pixels a second; slower as the
  /// pointer only comes near. Zero for a list that stays.
  final double scrollSpeed;

  /// The pointer while it holds a picture.
  final MouseCursor heldCursor;

  /// This with its motion run at [speed]. The list scrolls as fast at any.
  ConfirmBoxGroupStyle withSpeed(ChromeMotionSpeed speed) => copyWith(
    lift: lift.withSpeed(speed),
    neighbours: neighbours.withSpeed(speed),
    settle: settle.withSpeed(speed),
  );

  /// This with some values changed.
  ConfirmBoxGroupStyle copyWith({
    double? radius,
    bool? reorders,
    double? slop,
    Duration? hold,
    double? shrink,
    MotionSpec? lift,
    MotionSpec? neighbours,
    MotionSpec? settle,
    double? scrollEdge,
    double? scrollSpeed,
    MouseCursor? heldCursor,
  }) => ConfirmBoxGroupStyle(
    radius: radius ?? this.radius,
    reorders: reorders ?? this.reorders,
    slop: slop ?? this.slop,
    hold: hold ?? this.hold,
    shrink: shrink ?? this.shrink,
    lift: lift ?? this.lift,
    neighbours: neighbours ?? this.neighbours,
    settle: settle ?? this.settle,
    scrollEdge: scrollEdge ?? this.scrollEdge,
    scrollSpeed: scrollSpeed ?? this.scrollSpeed,
    heldCursor: heldCursor ?? this.heldCursor,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxGroupStyle &&
      other.radius == radius &&
      other.reorders == reorders &&
      other.slop == slop &&
      other.hold == hold &&
      other.shrink == shrink &&
      other.lift == lift &&
      other.neighbours == neighbours &&
      other.settle == settle &&
      other.scrollEdge == scrollEdge &&
      other.scrollSpeed == scrollSpeed &&
      other.heldCursor == heldCursor;

  @override
  int get hashCode => Object.hash(
    radius,
    reorders,
    slop,
    hold,
    shrink,
    lift,
    neighbours,
    settle,
    scrollEdge,
    scrollSpeed,
    heldCursor,
  );
}

/// A word on a plate over a picture.
@immutable
final class ConfirmBoxPlateStyle {
  /// Every value given.
  const ConfirmBoxPlateStyle({
    required this.inset,
    required this.padding,
    required this.radius,
    required this.text,
  });

  /// The space from the corner of the picture.
  final double inset;

  /// The space around the word.
  final EdgeInsets padding;

  /// The corners of the plate, round where they are more than its half.
  final double radius;

  /// The word.
  final TextStyle text;

  /// This with some values changed.
  ConfirmBoxPlateStyle copyWith({
    double? inset,
    EdgeInsets? padding,
    double? radius,
    TextStyle? text,
  }) => ConfirmBoxPlateStyle(
    inset: inset ?? this.inset,
    padding: padding ?? this.padding,
    radius: radius ?? this.radius,
    text: text ?? this.text,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxPlateStyle &&
      other.inset == inset &&
      other.padding == padding &&
      other.radius == radius &&
      other.text == text;

  @override
  int get hashCode => Object.hash(inset, padding, radius, text);
}

/// What a picture that goes as media says of itself: play, its length, that it
/// is a GIF, its quality, its timer. In the colours of the edit mark
/// (`ConfirmBoxColors.mark`).
@immutable
final class ConfirmBoxBadgeStyle {
  /// Every value given.
  const ConfirmBoxBadgeStyle({
    required this.play,
    required this.playIcon,
    required this.kind,
    required this.info,
    required this.room,
  });

  /// A play disc of 44, "HD" and "GIF" in bold 11 at 3 from the corner, the
  /// rest in 13 on round plates at 4.
  static const ConfirmBoxBadgeStyle $Desktop = ConfirmBoxBadgeStyle(
    play: 44,
    playIcon: 20,
    kind: ConfirmBoxPlateStyle(
      inset: 3,
      padding: EdgeInsets.symmetric(horizontal: 2.5, vertical: 0.5),
      radius: 4,
      text: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
    ),
    info: ConfirmBoxPlateStyle(
      inset: 4,
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      radius: 20,
      text: TextStyle(fontSize: 13),
    ),
    room: 2,
  );

  /// The disc in the middle of a video; a smaller picture has none.
  final double play;

  /// The glyph on it.
  final double playIcon;

  /// "HD" at the bottom start and "GIF" at the bottom end.
  final ConfirmBoxPlateStyle kind;

  /// The quality at the bottom start, the length at the bottom end, the timer
  /// at the top start.
  final ConfirmBoxPlateStyle info;

  /// How many times its plate a picture has to be, in both directions, to
  /// show one of [info].
  final double room;

  /// This with some values changed.
  ConfirmBoxBadgeStyle copyWith({
    double? play,
    double? playIcon,
    ConfirmBoxPlateStyle? kind,
    ConfirmBoxPlateStyle? info,
    double? room,
  }) => ConfirmBoxBadgeStyle(
    play: play ?? this.play,
    playIcon: playIcon ?? this.playIcon,
    kind: kind ?? this.kind,
    info: info ?? this.info,
    room: room ?? this.room,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxBadgeStyle &&
      other.play == play &&
      other.playIcon == playIcon &&
      other.kind == kind &&
      other.info == info &&
      other.room == room;

  @override
  int get hashCode => Object.hash(play, playIcon, kind, info, room);
}

/// The cover of a picture that goes under a spoiler: a blur of it, under the
/// host's particles (`ConfirmBoxSlots.spoiler`).
@immutable
final class ConfirmBoxSpoilerStyle {
  /// Every value given.
  const ConfirmBoxSpoilerStyle({required this.blur, required this.dim});

  /// A blur of 20 under a light shade.
  static const ConfirmBoxSpoilerStyle $Desktop = ConfirmBoxSpoilerStyle(
    blur: 20,
    dim: Color(0x26000000),
  );

  /// The blur, in logical pixels.
  final double blur;

  /// The shade over it.
  final Color dim;

  /// This with some values changed.
  ConfirmBoxSpoilerStyle copyWith({double? blur, Color? dim}) =>
      ConfirmBoxSpoilerStyle(blur: blur ?? this.blur, dim: dim ?? this.dim);

  @override
  bool operator ==(Object other) =>
      other is ConfirmBoxSpoilerStyle && other.blur == blur && other.dim == dim;

  @override
  int get hashCode => Object.hash(blur, dim);
}
