import 'dart:async';

import 'package:chat_ui/src/player/player_bar_notice.dart';
import 'package:chat_ui/src/player/player_bar_policy.dart';
import 'package:chat_ui/src/player/player_bar_speed.dart';
import 'package:flutter/foundation.dart';

/// What a player's speed button and its menu do, by a [PlayerBarSpeedRule];
/// the player bar and the full player have one each.
final class PlayerSpeedButton {
  /// The button over the speed [read] tells, null while there is no button.
  PlayerSpeedButton({
    required this.rule,
    required this.read,
    required this.write,
    required this.onNotice,
    required this.onMenu,
    required this.onChanged,
    double? other,
  }) : _other = other;

  /// The rules now; null for no button.
  final ValueGetter<PlayerBarSpeedRule?> rule;

  /// The speed now.
  final ValueGetter<double?> read;

  /// Sets the speed.
  final ValueChanged<double> write;

  /// Hears what to tell the user.
  final ValueChanged<PlayerBarNotice> onNotice;

  /// Hears that the menu opens.
  final VoidCallback onMenu;

  /// Hears that [waiting] is another one.
  final VoidCallback onChanged;

  double? _other;
  double? _slidFrom;
  Timer? _settling;

  /// The last speed beside 1.
  double? get other => _other;

  /// The slider's speed until it is set.
  double? get waiting => _waiting;
  double? _waiting;

  (PlayerBarSpeedRule, double)? get _now => switch ((rule(), read())) {
    (final rule?, final speed?) => (rule, speed),
    _ => null,
  };

  /// A press on the button: the next speed, or the menu. Answers whether it
  /// set a speed.
  bool tap() {
    final now = _now;
    if (now == null) return false;
    final (rule, speed) = now;
    _keep(speed);
    final next = rule.tap.next(speed, other: _other);
    if (next == null) {
      onMenu();
      return false;
    }
    _set(next);
    _tell(speed, next, PlayerBarSpeedCause.tap);
    return true;
  }

  /// The button is held, or a pointer rests on it.
  void gesture(PlayerBarMenuGesture gesture) {
    if (_now case (final rule, _) when rule.menu == gesture) onMenu();
  }

  /// A step of the menu was pressed.
  void pick(double speed) {
    final from = _now?.$2;
    if (from == null) return;
    _slidFrom = null;
    final to = PlayerBarSpeed.rounded(speed);
    _set(to);
    _tell(from, to, PlayerBarSpeedCause.pick);
  }

  /// The slider was dragged to [speed].
  void slide(double speed) {
    final now = _now;
    final slider = now?.$1.slider;
    if (now == null || slider == null) return;
    _slidFrom ??= now.$2;
    final to = PlayerBarSpeed.rounded(slider.knobAt(speed));
    if (slider.settlesAfter == Duration.zero) return _set(to);
    _settling?.cancel();
    _settling = Timer(slider.settlesAfter, endSlide);
    _waiting = to;
    onChanged();
  }

  /// The slider was let go.
  void endSlide() {
    if (_waiting case final speed?) _set(speed);
  }

  /// The menu closed.
  void closeMenu() {
    endSlide();
    final (from, to) = (_slidFrom, _now?.$2);
    _slidFrom = null;
    if (from != null && to != null) {
      _tell(from, to, PlayerBarSpeedCause.slider);
    }
  }

  /// Forgets a speed that is not set yet.
  void drop() {
    _settling?.cancel();
    _waiting = null;
  }

  void _set(double speed) {
    drop();
    _keep(speed);
    write(speed);
    onChanged();
  }

  void _keep(double speed) {
    if (!PlayerBarSpeed.isSame(speed, 1)) _other = speed;
  }

  void _tell(double from, double to, PlayerBarSpeedCause cause) {
    final notice = rule()?.notices.of(from, to, cause);
    if (notice != null) onNotice(notice);
  }
}
