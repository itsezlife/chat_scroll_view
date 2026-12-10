import 'dart:async';

import 'package:flutter/scheduler.dart';

/// The input guard of a chat list's rows: one open at a time.
///
/// A tap while an open is running is ignored. An open that answers a
/// future (a pushed route's, which completes when the chat closes) keeps
/// the guard busy until it completes; one that answers at once keeps it
/// busy to the end of the frame, so a burst of taps in one frame opens
/// once. A failed open frees the guard.
final class ChatListOpenGuard {
  bool _$busy = false;

  /// Whether an open is running: taps are ignored.
  bool get busy => _$busy;

  /// Runs [open] unless one is running; answers whether it ran.
  bool run(FutureOr<void> Function() open) {
    if (_$busy) return false;
    _$busy = true;
    final FutureOr<void> result;
    try {
      result = open();
    } catch (_) {
      _$busy = false;
      rethrow;
    }
    switch (result) {
      case final Future<void> pending:
        pending.whenComplete(_free).ignore();
      default:
        SchedulerBinding.instance
          ..addPostFrameCallback((_) => _free())
          ..ensureVisualUpdate();
    }
    return true;
  }

  void _free() => _$busy = false;
}
