import 'dart:async';

import 'package:flutter/foundation.dart';

/// Tells when what is counted down goes: whoever shows it asks about its end,
/// and hears once an end that was asked about has come.
///
/// One timer for all of them, however many rows ask, and none while nothing is
/// counted down. It looks again at least each [check], so an end that passed
/// while the device slept is told soon after it wakes.
final class MediaDeadlines extends ChangeNotifier {
  /// Deadlines by [now], the server's clock as the device knows it.
  MediaDeadlines({
    DateTime Function() now = DateTime.now,
    this.check = const Duration(seconds: 1),
  }) : _now = now;

  final DateTime Function() _now;

  /// The longest wait between two looks at the clock.
  final Duration check;

  /// Whether [end] has come. While it has not, listeners are called when it
  /// does.
  bool isPast(DateTime end) {
    if (!_now().isBefore(end)) return true;
    if (!_isDisposed && _awaited.add(end)) _wait();
    return false;
  }

  final Set<DateTime> _awaited = {};
  Timer? _timer;
  bool _isDisposed = false;

  void _wait() {
    _timer?.cancel();
    _timer = null;
    if (_awaited.isEmpty) return;
    final next = _awaited.reduce((a, b) => a.isBefore(b) ? a : b);
    final left = next.difference(_now());
    _timer = Timer(left > check ? check : left, _look);
  }

  void _look() {
    final now = _now();
    final awaited = _awaited.length;
    _awaited.removeWhere((end) => !now.isBefore(end));
    _wait();
    if (_awaited.length < awaited) notifyListeners();
  }

  /// Waits for none any more.
  void forget() {
    _timer?.cancel();
    _timer = null;
    _awaited.clear();
  }

  @override
  void dispose() {
    _isDisposed = true;
    forget();
    super.dispose();
  }
}
