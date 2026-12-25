import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/fake/sync_source_fake.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;

/// "Send while away" of the in-process server: what an app misses in the
/// background, acted out.
///
/// At the next hide of the app its live feed is lost (as a phone's socket
/// dies in the background) and a peer posts into the account's chats a
/// moment later, one message at a time; at the next show the feed is back.
/// The chat list and an open chat then catch up from the log, not from the
/// feed. With the server cut off the feed is down already: the peer posts at
/// once.
final class AwayPosts {
  /// Peer posts into the chats of [log].
  AwayPosts(
    this._log, {
    this.delay = const Duration(seconds: 1),
    this.pace = const Duration(milliseconds: 300),
  }) {
    _lifecycle = AppLifecycleListener(onHide: _onHide, onShow: _onShow);
  }

  final SyncSource$Fake _log;

  /// How long after the hide the peer starts posting.
  final Duration delay;

  /// How long between the peer's posts.
  final Duration pace;

  late final AppLifecycleListener _lifecycle;
  final List<Timer> _$timers = [];
  int? _$count;
  bool _$lost = false;
  bool _$disposed = false;

  /// Whether an [arm] waits for the app to leave.
  bool get armed => _$count != null;

  /// Arms [count] peer posts for the app's next stay in the background; posts
  /// at once when the server is cut off. A later call replaces an armed one.
  void arm(int count) {
    if (_$disposed || count < 1) return;
    if (!_log.reachable) {
      _post(count);
      return;
    }
    _$count = count;
  }

  void _onHide() {
    final count = _$count;
    if (count == null) return;
    _$count = null;
    _$lost = true;
    _log.feedLost();
    _$timers.add(Timer(delay, () => _post(count)));
  }

  void _onShow() {
    if (!_$lost) return;
    _$lost = false;
    _log.feedBack();
  }

  void _post(int count) {
    final chats = _log.directory.toList();
    if (chats.isEmpty) return;
    for (var i = 0; i < count; i++) {
      _$timers.add(
        Timer(pace * i, () {
          if (_$disposed) return;
          _log.postPeer(
            chats[i % chats.length].id,
            body: 'Posted while you were away (${i + 1} of $count)',
          );
        }),
      );
    }
  }

  /// Stops listening and calls off what is not posted yet. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _lifecycle.dispose();
    for (final timer in _$timers) {
      timer.cancel();
    }
  }
}
