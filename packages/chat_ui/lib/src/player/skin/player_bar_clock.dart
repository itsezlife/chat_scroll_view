import 'dart:async';

import 'package:chat_ui/src/player/player_bar_controller.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:flutter/foundation.dart';

/// Tells that time went by for what shows the position of the player bar's
/// item: its line and its time.
///
/// The bar itself tells nobody: a position that moves is no change of its
/// state. The clock ticks only while the item plays, as often as [step] asks
/// for and never more often than a screen shows. Once the bar is hidden it
/// stands at the last position, so that a row that leaves leaves as it was.
final class PlayerBarClock extends ChangeNotifier {
  /// A clock of [bar].
  PlayerBarClock(PlayerBarController bar) : _bar = bar {
    bar.addListener(_onBar);
    _onBar();
  }

  /// The shortest step: a frame of a fast screen.
  static const Duration shortest = Duration(milliseconds: 8);

  /// The longest step: a time in whole seconds is never late by more.
  static const Duration longest = Duration(milliseconds: 250);

  PlayerBarController _bar;
  Timer? _timer;
  Duration _position = Duration.zero;

  /// The bar it is of.
  PlayerBarController get bar => _bar;
  set bar(PlayerBarController value) {
    if (value == _bar) return;
    _bar.removeListener(_onBar);
    _bar = value..addListener(_onBar);
    _onBar();
  }

  /// Where the item is.
  Duration get position => _position;

  /// How long a step is, between [shortest] and [longest].
  Duration get step => _step;
  Duration _step = longest;
  set step(Duration value) {
    final held = value < shortest
        ? shortest
        : value > longest
        ? longest
        : value;
    if (held == _step) return;
    _step = held;
    _run();
  }

  /// Whether nobody sees it now.
  bool get isMuted => _isMuted;
  bool _isMuted = false;
  set isMuted(bool value) {
    if (value == _isMuted) return;
    _isMuted = value;
    _run();
  }

  void _onBar() {
    if (_bar.value is PlayerBarState$Shown) _tick();
    _run();
  }

  void _run() {
    _timer?.cancel();
    _timer = null;
    final isPlaying = switch (_bar.value) {
      PlayerBarState$Shown(:final phase) => phase == PlayerBarPhase.playing,
      PlayerBarState$Hidden() => false,
    };
    if (isPlaying && !_isMuted) {
      _timer = Timer.periodic(_step, (_) => _tick());
    }
  }

  void _tick() {
    final position = _bar.position;
    if (position == _position) return;
    _position = position;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _bar.removeListener(_onBar);
    super.dispose();
  }
}
