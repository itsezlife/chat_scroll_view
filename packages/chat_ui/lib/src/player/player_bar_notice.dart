import 'package:chat_ui/src/player/player_bar_speed.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show PlayerStrings;
import 'package:flutter/foundation.dart';

/// What the bar tells the user once, in words the skin takes from its strings.
@immutable
sealed class PlayerBarNotice {
  const PlayerBarNotice();

  /// Sound plays at its own speed again.
  const factory PlayerBarNotice.normalSpeed() = PlayerBarNotice$NormalSpeed;

  /// Sound plays twice as fast.
  const factory PlayerBarNotice.doubleSpeed() = PlayerBarNotice$DoubleSpeed;

  /// Sound plays at [speed].
  const factory PlayerBarNotice.speed(double speed) = PlayerBarNotice$Speed;

  /// Holding the speed button offers more speeds: a hint beside it.
  const factory PlayerBarNotice.holdForSpeeds() = PlayerBarNotice$HoldForSpeeds;

  /// The notice as text, from the [strings] of the skin.
  String say(PlayerStrings strings) => switch (this) {
    PlayerBarNotice$NormalSpeed() => strings.normalSpeed,
    PlayerBarNotice$DoubleSpeed() => strings.doubleSpeed,
    PlayerBarNotice$Speed(:final speed) => strings.speed(
      PlayerBarSpeed.format(speed),
    ),
    PlayerBarNotice$HoldForSpeeds() => strings.holdForSpeeds,
  };
}

/// See [PlayerBarNotice.normalSpeed].
final class PlayerBarNotice$NormalSpeed extends PlayerBarNotice {
  /// The notice.
  const PlayerBarNotice$NormalSpeed();
}

/// See [PlayerBarNotice.doubleSpeed].
final class PlayerBarNotice$DoubleSpeed extends PlayerBarNotice {
  /// The notice.
  const PlayerBarNotice$DoubleSpeed();
}

/// See [PlayerBarNotice.speed].
final class PlayerBarNotice$Speed extends PlayerBarNotice {
  /// The notice.
  const PlayerBarNotice$Speed(this.speed);

  /// The speed now.
  final double speed;

  @override
  bool operator ==(Object other) =>
      other is PlayerBarNotice$Speed && other.speed == speed;

  @override
  int get hashCode => speed.hashCode;

  @override
  String toString() => 'PlayerBarNotice.speed($speed)';
}

/// See [PlayerBarNotice.holdForSpeeds].
final class PlayerBarNotice$HoldForSpeeds extends PlayerBarNotice {
  /// The notice.
  const PlayerBarNotice$HoldForSpeeds();
}

/// How the user changed the speed.
enum PlayerBarSpeedCause {
  /// A press on the speed button.
  tap,

  /// A step of the menu.
  pick,

  /// The menu's slider.
  slider,
}

/// What a change of speed tells the user. A host with another rule implements
/// this.
abstract interface class PlayerBarSpeedNotices {
  /// The notice of a change [from] one speed [to] another, or null.
  PlayerBarNotice? of(double from, double to, PlayerBarSpeedCause cause);
}

/// Tells nothing.
final class PlayerBarSpeedNotices$None implements PlayerBarSpeedNotices {
  /// The rule.
  const PlayerBarSpeedNotices$None();

  @override
  PlayerBarNotice? of(double from, double to, PlayerBarSpeedCause cause) =>
      null;
}

/// Tells each change but the way up to 1.
final class PlayerBarSpeedNotices$Android implements PlayerBarSpeedNotices {
  /// The rule.
  const PlayerBarSpeedNotices$Android();

  @override
  PlayerBarNotice? of(double from, double to, PlayerBarSpeedCause cause) {
    if (PlayerBarSpeed.isSame(from, to)) return null;
    if (PlayerBarSpeed.isSame(to, 1)) {
      return from < 1 ? null : const PlayerBarNotice.normalSpeed();
    }
    final doubles =
        cause == PlayerBarSpeedCause.tap &&
        PlayerBarSpeed.isSame(from, 1.5) &&
        PlayerBarSpeed.isSame(to, 2);
    return doubles
        ? const PlayerBarNotice.doubleSpeed()
        : PlayerBarNotice.speed(to);
  }
}

/// Tells each change but one to a step slower than 1.
final class PlayerBarSpeedNotices$Ios implements PlayerBarSpeedNotices {
  /// The rule.
  const PlayerBarSpeedNotices$Ios();

  static const List<double> _steps = [1, 1.5, 2];

  static bool _isStep(double speed) =>
      _steps.any((step) => PlayerBarSpeed.isSame(step, speed));

  @override
  PlayerBarNotice? of(double from, double to, PlayerBarSpeedCause cause) {
    final slid = cause == PlayerBarSpeedCause.slider;
    if (slid && PlayerBarSpeed.isSame(from, to)) return null;
    if (PlayerBarSpeed.isSame(to, 1)) {
      return const PlayerBarNotice.normalSpeed();
    }
    if (slid || !_isStep(from)) return PlayerBarNotice.speed(to);
    if (PlayerBarSpeed.isSame(to, 2)) {
      return const PlayerBarNotice.doubleSpeed();
    }
    return _isStep(to) ? PlayerBarNotice.speed(to) : null;
  }
}
