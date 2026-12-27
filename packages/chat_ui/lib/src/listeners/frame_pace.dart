import 'dart:async';

import 'package:flutter/scheduler.dart';

/// Calls again and again, once every interval or with every frame of the
/// screen, for what changes by itself while it is shown.
///
/// A timer as fast as the screen is never in step with it: some frames get two
/// of its calls and some none, and what is painted goes by jerks. So what is to
/// move evenly asks for every frame, [Duration.zero].
///
/// It asks for frames only while something moves. What stands for a few of
/// them, a player that waits for its bytes, is looked at by a timer until it
/// moves again.
final class FramePace {
  /// A pace that calls [onTurn]; it rests until [every] is set.
  FramePace(this.onTurn);

  /// What is called, before the frame it is for is built. It says whether
  /// anything moved.
  final bool Function() onTurn;

  /// How many frames may show no change before it stands.
  static const int stillFrames = 3;

  /// How often it looks at what stands.
  static const Duration whileStill = Duration(milliseconds: 16);

  Timer? _timer;
  int? _frame;
  int _still = 0;

  /// How often it calls: zero for every frame, null for never.
  Duration? get every => _every;
  Duration? _every;
  set every(Duration? value) {
    if (value == _every) return;
    stop();
    _every = value;
    if (value == null) return;
    if (value <= Duration.zero) {
      _awaitFrame();
    } else {
      _timer = Timer.periodic(value, (_) => onTurn());
    }
  }

  /// Calls no more until [every] is set again.
  void stop() {
    _every = null;
    _still = 0;
    _timer?.cancel();
    _timer = null;
    if (_frame case final frame?) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(frame);
    }
    _frame = null;
  }

  void _awaitFrame() =>
      _frame = SchedulerBinding.instance.scheduleFrameCallback((_) {
        _frame = null;
        _turn();
      });

  void _awaitMove() => _timer = Timer(whileStill, () {
    _timer = null;
    _turn();
  });

  void _turn() {
    _still = onTurn() ? 0 : _still + 1;
    // It may have been stopped by that, or stopped and set again.
    if (_every != Duration.zero || _frame != null || _timer != null) return;
    _still < stillFrames ? _awaitFrame() : _awaitMove();
  }
}
