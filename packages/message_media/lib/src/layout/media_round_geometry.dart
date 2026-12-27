import 'dart:math' as math;
import 'dart:ui' show Rect, Size, lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:message_media/src/policy/row/media_round_row_look.dart';

/// Where the parts of a round video are at one moment of its growth, from
/// the block's top left.
///
/// One function of [growth]: a layout holds it at 0 or 1, a frame of a
/// transition between them. The circle keeps the side it stands at
/// ([standsRight]); the transcribe button goes out from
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
    required this.standsRight,
    required this.hasButton,
    double? buttonShown,
    this.gutter = 0,
    this.timeShift = 0,
  }) : buttonShown = buttonShown ?? (hasButton ? 1 : 0);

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
    standsRight: b.standsRight,
    // One that goes is there until it is gone.
    hasButton: b.hasButton || (a.hasButton && t < 1),
    buttonShown: lerpDouble(a.buttonShown, b.buttonShown, t),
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

  /// Whether its row stands at the right: one of the user's own, or another's
  /// where text runs from right to left. The circle grows from there.
  final bool standsRight;

  /// Whether a transcribe button stands beside it.
  final bool hasButton;

  /// How much of that button is there, 0 to 1: one that comes or goes fades,
  /// and its room comes and goes with it, so that the circle stands still.
  final double buttonShown;

  /// The room beside the row's content that the circle has when grown.
  final double gutter;

  /// How much of the growth the message's time stays behind the circle's
  /// side, where the circle took a [gutter].
  final double timeShift;

  /// How far into the row's gutter the block reaches now.
  double get leading => grown > idle ? gutter * growth : 0;

  // How far what stands on the side it grows to stays behind that side, where
  // the circle took a gutter.
  double get _behind =>
      leading > 0 ? math.max(0, (diameter - idle) * timeShift - leading) : 0;

  /// The right side the message's time is placed from.
  double get timeRight => circle.right - (standsRight ? leading : _behind);

  /// The circle's diameter now.
  double get diameter => lerpDouble(idle, grown, growth)!;

  // The circle takes the button's room as it grows, and more.
  double get _room => look.button.room * _away * buttonShown;

  double get _away => grown > idle ? 1 - growth : 1;

  /// The block's size.
  Size get size => Size(diameter + _room, diameter);

  /// The circle.
  Rect get circle =>
      Rect.fromLTWH(standsRight ? _room : 0, 0, diameter, diameter);

  /// The transcribe button, or null without one.
  Rect? get button {
    if (!hasButton) return null;
    final button = look.button;
    return Rect.fromLTWH(
      standsRight ? circle.left - button.room : circle.right + button.gap,
      math.max(0, diameter - button.bottom - button.extent),
      button.extent,
      button.extent,
    );
  }

  /// That button's opacity: none beside a circle that has grown.
  double get buttonOpacity => _away * buttonShown;

  /// The left of the time's pill.
  double get clockLeft =>
      circle.left +
      look.clock.left +
      switch (standsRight) {
        false => leading,
        true when leading > 0 => _behind,
        true => (diameter - idle) * look.clock.growthShift,
      };

  /// The top of the time's pill.
  double get clockTop => diameter - look.clock.bottom - look.clock.height;

  /// This geometry at another [growth].
  MediaRoundGeometry at(double growth) => MediaRoundGeometry(
    look: look,
    idle: idle,
    grown: grown,
    growth: growth,
    standsRight: standsRight,
    hasButton: hasButton,
    buttonShown: buttonShown,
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
      other.standsRight == standsRight &&
      other.hasButton == hasButton &&
      other.buttonShown == buttonShown &&
      other.gutter == gutter &&
      other.timeShift == timeShift;

  @override
  int get hashCode => Object.hash(
    look,
    idle,
    grown,
    growth,
    standsRight,
    hasButton,
    buttonShown,
    gutter,
    timeShift,
  );
}
