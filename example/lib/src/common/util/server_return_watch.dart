import 'package:flutter/foundation.dart' show ValueListenable, VoidCallback;

/// Tells when the server is reached again, for whoever keeps what it was not
/// reached about.
///
/// The one rule of what is asked again, and when:
///
/// | The server | Asked again |
/// | --- | --- |
/// | was not reached (the seam's own `Unreachable`) | as the link comes back |
/// | refused | never by itself: it says the same; as the user, or a screen that opens, asks |
///
/// The link is the backend's `reachable`, never the connection status a header
/// shows: that one hides a short drop, and stays behind a catch-up.
final class ServerReturnWatch {
  /// Calls [onReturn] each time [reachable] turns true; never, with none.
  ServerReturnWatch(ValueListenable<bool>? reachable, VoidCallback onReturn)
    : _reachable = reachable,
      _onReturn = onReturn,
      _$was = reachable?.value ?? false {
    reachable?.addListener(_follow);
  }

  final ValueListenable<bool>? _reachable;
  final VoidCallback _onReturn;
  bool _$was;

  void _follow() {
    final was = _$was;
    _$was = _reachable?.value ?? false;
    if (_$was && !was) _onReturn();
  }

  /// Stops telling. Idempotent.
  void dispose() => _reachable?.removeListener(_follow);
}
