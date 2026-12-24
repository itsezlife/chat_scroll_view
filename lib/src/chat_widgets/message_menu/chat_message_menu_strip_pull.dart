import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// How a phone's strip is pulled to open the full picker.
///
/// The pull is counted in parts of its [way]: 0 at rest, 1 where a lift opens
/// the picker, [most] at the most. It takes [give] of the finger's way up to
/// 1 and hardly any ([overGive]) past it; back it follows the finger.
///
/// While it is pulled, each slot moves to the start by up to [slotShift], the
/// further along the strip the more; the next reaction comes out in the room
/// that makes before the control; and the strip grows by [growth] above and
/// below, its corners as they were.
@immutable
final class ChatMessageMenuStripPull {
  /// A pull; without arguments the phone's own.
  const ChatMessageMenuStripPull({
    this.way = 42,
    this.give = 0.6,
    this.overGive = 0.05,
    this.opensPast = 0.95,
    this.most = 2,
    this.back = const Duration(milliseconds: 150),
    this.backCurve = Curves.easeInOutSine,
    this.slotShift = 46,
    this.nextReach = 32,
    this.growth = 6,
    this.endInset = 2,
  });

  /// How far the strip is pulled to 1.
  final double way;

  /// The part of the finger's way the pull takes up to 1.
  final double give;

  /// The part it takes past 1.
  final double overGive;

  /// A lift past this opens the picker.
  final double opensPast;

  /// The most of a pull.
  final double most;

  /// How long a strip let go takes back to rest.
  final Duration back;

  /// The curve of [back].
  final Curve backCurve;

  /// How far a slot at the strip's end moves at 1.
  final double slotShift;

  /// From the last slot's start to the next reaction's picture, and how far
  /// that moves at 1 at the strip's end.
  final double nextReach;

  /// How much the strip grows above, and below, at 1.
  final double growth;

  /// How far before the strip's end what moves the whole way is.
  final double endInset;

  /// The pull after the finger went [delta] towards the strip's start.
  double after(double pull, double delta) {
    final taken = switch (delta) {
      <= 0 => 1.0,
      _ when pull > 1 => overGive,
      _ => give,
    };
    return (pull + delta * taken / way).clamp(0.0, most);
  }

  /// Whether a lift at [pull] opens the picker.
  bool opens(double pull) => pull > opensPast;

  /// How far to the start the slot [start] along a strip [width] wide is.
  double shiftOf(double start, {required double width, required double pull}) =>
      _part(start, width) * pull * slotShift;

  /// Where the next reaction's picture starts, the last slot being at [last]
  /// at rest.
  double nextStart(double last, {required double width, required double pull}) {
    final start = last + nextReach;
    return start - _part(start, width) * pull * nextReach;
  }

  /// The size of the next reaction, as a part of its own.
  double nextScale(double pull) => math.min(1, math.max(0, pull));

  /// How much the strip has grown above, and below.
  double grownBy(double pull) => pull * growth;

  double _part(double start, double width) =>
      width <= endInset ? 0 : (start / (width - endInset)).clamp(0.0, 1.0);

  @override
  bool operator ==(Object other) =>
      other is ChatMessageMenuStripPull &&
      other.way == way &&
      other.give == give &&
      other.overGive == overGive &&
      other.opensPast == opensPast &&
      other.most == most &&
      other.back == back &&
      other.backCurve == backCurve &&
      other.slotShift == slotShift &&
      other.nextReach == nextReach &&
      other.growth == growth &&
      other.endInset == endInset;

  @override
  int get hashCode => Object.hash(
    way,
    give,
    overGive,
    opensPast,
    most,
    back,
    backCurve,
    slotShift,
    nextReach,
    growth,
    endInset,
  );
}
