import 'dart:async';

/// A header's guard against a burst of taps: one action at a time.
///
/// An action that opens something (a menu, a page, a sheet) runs until what
/// it opened has gone; a tap on any of the header's buttons meanwhile does
/// nothing, so a double tap opens one menu, not two stacked. A back that
/// left the page keeps the guard shut: the page is on its way out, and a
/// second back would leave the page under it too.
final class HeaderTapGuard {
  bool _busy = false;
  bool _closed = false;

  /// Whether a tap would be dropped now.
  bool get isBusy => _busy || _closed;

  /// Runs [action] unless one is running; a [leaves] action whose future
  /// completes with true shuts the guard for good. One that fails frees the
  /// guard, and its error goes to the zone.
  void run<T>(Future<T> Function() action, {bool leaves = false}) {
    if (isBusy) return;
    _busy = true;
    unawaited(_run(action, leaves: leaves));
  }

  Future<void> _run<T>(
    Future<T> Function() action, {
    required bool leaves,
  }) async {
    try {
      final result = await action();
      if (leaves && result == true) _closed = true;
    } finally {
      _busy = false;
    }
  }
}
