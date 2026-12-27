import 'dart:math' as math;
import 'dart:ui' show Rect, Size, lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:message_media/src/policy/row/media_round_row_look.dart';

/// Where the parts of a round video are at one moment of its growth, from
/// the block's top left.
///
/// One function of [growth]: a layout holds it at 0 or 1, a frame of a
/// transition between them. The circle keeps the side it stands at (the right
/// one on a message of the user's own); the transcribe button goes out from
/// that side as the circle takes its room. Where the row has a gutter beside
/// it, the circle grows into that too: the block is then [leading] further out
/// than at rest, and what stands on it stays where it was in the row.
@immutable
final class MediaRoundGeometry {
  /// The parts of a round [idle] wide at rest and [grown] while it plays,
  /// [growth] of the way, 0 to 1.
  const MediaRoundGeometry({
    required this.look,
    required this.idle,
    required this.grown,
    required this.growth,
    required this.isOutgoing,
    required this.hasButton,
    this.gutter = 0,
    this.timeShift = 0,
  });

  /// The frame [t] of the way from [a] to [b].
  factory MediaRoundGeometry.lerp(
    MediaRoundGeometry a,
    MediaRoundGeometry b,
    double t,
  ) => MediaRoundGeometry(
    look: b.look,
    idle: lerpDouble(a.idle, b.idle, t)!,
    grown: lerpDouble(a.grown, b.grown, t)!,
    growth: lerpDouble(a.growth, b.growth, t)!,
    isOutgoing: b.isOutgoing,
    hasButton: b.hasButton,
    gutter: lerpDouble(a.gutter, b.gutter, t)!,
    timeShift: b.timeShift,
  );

  /// What it looks like.
  final MediaRoundRowLook look;

  /// The circle's diameter at rest.
  final double idle;

  /// Its diameter while it plays.
  final double grown;

  /// How far it has grown, 0 to 1.
  final double growth;

  /// Whether the message is the user's own: the circle is at its right.
  final bool isOutgoing;

  /// Whether a transcribe button stands beside it.
  final bool hasButton;

  /// The room beside the row's content that the circle has when grown.
  final double gutter;

  /// How much of the growth the message's time stays behind the circle's
  /// side, where the circle took a [gutter].
  final double timeShift;

  /// How far into the row's gutter the block reaches now.
  double get leading => grown > idle ? gutter * growth : 0;

  /// The right side the message's time is placed from.
  double get timeRight =>
      circle.right -
      (leading > 0 ? math.max(0, (diameter - idle) * timeShift - leading) : 0);

  /// The circle's diameter now.
  double get diameter => lerpDouble(idle, grown, growth)!;

  // The circle takes the button's room as it grows, and more.
  double get _room => hasButton ? look.button.room * _away : 0;

  double get _away => grown > idle ? 1 - growth : 1;

  /// The block's size.
  Size get size => Size(diameter + _room, diameter);

  /// The circle.
  Rect get circle =>
      Rect.fromLTWH(isOutgoing ? _room : 0, 0, diameter, diameter);

  /// The transcribe button, or null without one.
  Rect? get button {
    if (!hasButton) return null;
    final button = look.button;
    return Rect.fromLTWH(
      isOutgoing ? circle.left - button.room : circle.right + button.gap,
      math.max(0, diameter - button.bottom - button.extent),
      button.extent,
      button.extent,
    );
  }

  /// That button's opacity: none beside a circle that has grown.
  double get buttonOpacity => hasButton ? _away : 0;

  /// The left of the time's pill.
  double get clockLeft =>
      circle.left +
      look.clock.left +
      leading +
      (isOutgoing ? (diameter - idle) * look.clock.growthShift : 0);

  /// The top of the time's pill.
  double get clockTop => diameter - look.clock.bottom - look.clock.height;

  /// This geometry at another [growth].
  MediaRoundGeometry at(double growth) => MediaRoundGeometry(
    look: look,
    idle: idle,
    grown: grown,
    growth: growth,
    isOutgoing: isOutgoing,
    hasButton: hasButton,
    gutter: gutter,
    timeShift: timeShift,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaRoundGeometry &&
      other.look == look &&
      other.idle == idle &&
      other.grown == grown &&
      other.growth == growth &&
      other.isOutgoing == isOutgoing &&
      other.hasButton == hasButton &&
      other.gutter == gutter &&
      other.timeShift == timeShift;

  @override
  int get hashCode => Object.hash(
    look,
    idle,
    grown,
    growth,
    isOutgoing,
    hasButton,
    gutter,
    timeShift,
  );
}
