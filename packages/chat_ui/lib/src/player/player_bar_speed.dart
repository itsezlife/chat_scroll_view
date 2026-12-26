import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// What a press on the speed button does. A host with another rule implements
/// this.
abstract interface class PlayerBarSpeedTap {
  /// The speed after [speed], or null when the press opens the menu.
  /// [other] is the last one used beside 1, or null when there was none.
  double? next(double speed, {double? other});
}

/// Goes through its steps, one a press.
@immutable
final class PlayerBarSpeedTap$Cycle implements PlayerBarSpeedTap {
  /// Goes through [steps], rising, and from the last one to [first].
  const PlayerBarSpeedTap$Cycle(
    this.steps, {
    this.first = 1,
    this.countsUp = false,
  });

  /// The steps, rising.
  final List<double> steps;

  /// The one after the last.
  final double first;

  /// Whether a speed between two steps counts as the upper one, not the lower;
  /// one that is 0.1 past a step still counts as that step.
  final bool countsUp;

  @override
  double? next(double speed, {double? other}) {
    final at = countsUp
        ? steps.indexWhere(
            (step) => step >= PlayerBarSpeed.rounded(speed - 0.1),
          )
        : steps.lastIndexWhere((step) => step <= PlayerBarSpeed.rounded(speed));
    if (at < 0) return countsUp ? first : steps.first;
    return at + 1 < steps.length ? steps[at + 1] : first;
  }
}

/// Switches between 1 and the last other speed.
@immutable
final class PlayerBarSpeedTap$Switch implements PlayerBarSpeedTap {
  /// Switches to [initial] while no other speed was used.
  const PlayerBarSpeedTap$Switch({this.initial = 1.7});

  /// The other speed before the user chose one.
  final double initial;

  @override
  double? next(double speed, {double? other}) =>
      PlayerBarSpeed.isSame(speed, 1) ? other ?? initial : 1;
}

/// Opens the menu.
@immutable
final class PlayerBarSpeedTap$Menu implements PlayerBarSpeedTap {
  /// The rule.
  const PlayerBarSpeedTap$Menu();

  @override
  double? next(double speed, {double? other}) => null;
}

/// The slider in the speed menu.
@immutable
final class PlayerBarSpeedSlider {
  /// A slider from [slowest] to [fastest].
  const PlayerBarSpeedSlider(
    this.slowest,
    this.fastest, {
    this.sticksTo = const [],
    this.settlesAfter = Duration.zero,
  });

  /// Its lower end.
  final double slowest;

  /// Its upper end.
  final double fastest;

  /// The speeds its knob holds on to while it is near them.
  final List<double> sticksTo;

  /// How long it rests before its speed is set; letting go sets it at once.
  /// Zero sets it as it moves.
  final Duration settlesAfter;

  /// Where the knob stands when it is dragged to [speed]: near one of
  /// [sticksTo], on it.
  double knobAt(double speed) {
    final inside = speed.clamp(slowest, fastest).toDouble();
    return sticksTo
            .where((step) => PlayerBarSpeed.isSame(step, inside))
            .firstOrNull ??
        inside;
  }

  @override
  bool operator ==(Object other) =>
      other is PlayerBarSpeedSlider &&
      other.slowest == slowest &&
      other.fastest == fastest &&
      listEquals(other.sticksTo, sticksTo) &&
      other.settlesAfter == settlesAfter;

  @override
  int get hashCode =>
      Object.hash(slowest, fastest, Object.hashAll(sticksTo), settlesAfter);
}

/// Speeds as the bar compares and writes them.
abstract final class PlayerBarSpeed {
  /// The slowest a slot is asked to play.
  static const double slowest = 0.1;

  /// Whether [a] and [b] read as the same speed.
  static bool isSame(double a, double b) => (a - b).abs() < 0.05;

  /// [speed] to one decimal.
  static double rounded(double speed) =>
      math.max(slowest, (speed * 10).round() / 10);

  /// [speed] in digits: "1.5", "2".
  static String format(double speed) {
    final text = speed.toStringAsFixed(1);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }
}
