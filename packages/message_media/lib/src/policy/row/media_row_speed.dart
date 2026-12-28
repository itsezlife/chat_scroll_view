import 'package:flutter/foundation.dart';

/// What a tap on the speed button does.
enum MediaSpeedTap {
  /// Goes to the next speed of a short cycle.
  cycle,

  /// Goes between 1 and the last other speed.
  toggle,

  /// Opens the menu of speeds.
  menu,
}

/// What opens the menu of speeds beside a tap that does.
enum MediaSpeedMenuTrigger {
  /// Nothing else.
  none,

  /// A long press.
  longPress,

  /// A mouse over the button.
  hover,
}

/// The speed button: whether a voice row has one, and how it answers.
///
/// No preset puts it on the row, since the platforms keep it on the bar over
/// the chat; a host that wants it on the row sets [onRow].
@immutable
final class MediaRowSpeed {
  /// A button that answers a tap by [tap].
  const MediaRowSpeed({
    required this.tap,
    this.onRow = false,
    this.menu = MediaSpeedMenuTrigger.none,
    this.cycle = const [1, 1.5, 2],
    this.firstOther = 1.7,
    this.tells = false,
  });

  /// Whether the row has the button while its item is a slot's.
  final bool onRow;

  /// What a tap does.
  final MediaSpeedTap tap;

  /// What else opens the menu.
  final MediaSpeedMenuTrigger menu;

  /// The speeds a [MediaSpeedTap.cycle] goes through.
  final List<double> cycle;

  /// The other speed of a [MediaSpeedTap.toggle] before the user chose one.
  final double firstOther;

  /// Whether a change is told in a notice, which is the host's to show.
  final bool tells;

  /// The speed a tap goes to from [speed], or null when it opens the menu.
  /// [lastOther] is the last speed other than 1 the user had.
  ///
  /// A cycle goes from a speed outside it to its first.
  double? next(double speed, {double? lastOther}) => switch (tap) {
    MediaSpeedTap.menu => null,
    MediaSpeedTap.toggle => speed == 1 ? lastOther ?? firstOther : 1,
    MediaSpeedTap.cycle => cycle[(cycle.indexOf(speed) + 1) % cycle.length],
  };

  /// This button with some parts replaced.
  MediaRowSpeed copyWith({
    bool? onRow,
    MediaSpeedTap? tap,
    MediaSpeedMenuTrigger? menu,
    List<double>? cycle,
    double? firstOther,
    bool? tells,
  }) => MediaRowSpeed(
    onRow: onRow ?? this.onRow,
    tap: tap ?? this.tap,
    menu: menu ?? this.menu,
    cycle: cycle ?? this.cycle,
    firstOther: firstOther ?? this.firstOther,
    tells: tells ?? this.tells,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaRowSpeed &&
      other.onRow == onRow &&
      other.tap == tap &&
      other.menu == menu &&
      listEquals(other.cycle, cycle) &&
      other.firstOther == firstOther &&
      other.tells == tells;

  @override
  int get hashCode =>
      Object.hash(onRow, tap, menu, Object.hashAll(cycle), firstOther, tells);
}
