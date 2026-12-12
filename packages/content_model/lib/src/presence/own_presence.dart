import 'dart:async';

import 'package:content_model/src/presence/presence_policy.dart';
import 'package:content_model/src/presence/presence_source.dart';

/// The device's own status: online while the app is shown, offline once
/// after it hides.
///
/// ## State × trigger
///
/// | State | Trigger | Effect |
/// | --- | --- | --- |
/// | hidden | [shown] | [PresencePolicy.onlineAfterShown] later: online sent; the heartbeat starts |
/// | shown, online | [PresencePolicy.heartbeat] passes | online sent again |
/// | shown | the online fails | sent again after [PresencePolicy.heartbeatRetry] |
/// | shown | [hidden] | [PresencePolicy.offlineDelay] later: offline sent; the heartbeat stops |
/// | hiding (the delay runs) | [shown] | the delay stops; the heartbeat goes on where it was |
/// | shown | no [userActive] for [PresencePolicy.idleOffline] | offline sent (only where the preset has an idle wait) |
/// | shown, idle | [userActive] | online sent at once |
/// | shown, not idle | [linkUp] (the feed came back after a drop) | online sent at once |
/// | hidden | the offline fails | sent again after [PresencePolicy.heartbeatRetry] |
///
/// A send superseded by a later one (shown, then hidden before the online
/// answered) does not change the state when it answers. The server grants
/// each online for a while past the heartbeat, so a device killed while
/// online reads offline once the grant ends, with no offline sent.
final class OwnPresence {
  /// The device's status, told to the server through [send]; [onServerTime]
  /// hears the server's time with each answer, beside the device's [now].
  OwnPresence({
    required Future<DateTime> Function({required bool online}) send,
    this.policy = PresencePolicy.standard,
    DateTime Function()? now,
    void Function(DateTime server, DateTime local)? onServerTime,
    void Function(Object error, StackTrace stackTrace)? onFailure,
  }) : _send = send,
       _now = now ?? DateTime.now,
       _onServerTime = onServerTime,
       _onFailure = onFailure;

  /// The timings.
  final PresencePolicy policy;

  final Future<DateTime> Function({required bool online}) _send;
  final DateTime Function() _now;
  final void Function(DateTime server, DateTime local)? _onServerTime;
  final void Function(Object error, StackTrace stackTrace)? _onFailure;

  bool _$shown = false;
  bool _$idle = false;

  /// The last status the server confirmed: null before the first answer.
  bool? _$confirmed;

  /// When the last online was confirmed; null once an offline was.
  DateTime? _$confirmedAt;

  /// The online, heartbeat, retry or offline wait: one at a time.
  Timer? _$timer;
  Timer? _$idleTimer;

  /// Counts sends; an answer to one that is not the last is stale.
  int _$sends = 0;
  bool _$disposed = false;

  /// Whether the app is shown.
  bool get isShown => _$shown;

  /// Whether the server last confirmed the device online.
  bool get isOnline => _$confirmed ?? false;

  /// The app came to the front.
  void shown() {
    if (_$disposed || _$shown) return;
    _$shown = true;
    _$idle = false;
    _restartIdle();
    if (_$confirmedAt case final confirmedAt?) {
      // The offline never went out: the heartbeat goes on where it was.
      final since = _now().difference(confirmedAt);
      final left = policy.heartbeat - since;
      _schedule(left.isNegative ? Duration.zero : left, _sendOnline);
      return;
    }
    _schedule(policy.onlineAfterShown, _sendOnline);
  }

  /// The app went to the background (or its window lost focus).
  void hidden() {
    if (_$disposed || !_$shown) return;
    _$shown = false;
    _$idleTimer?.cancel();
    _$idleTimer = null;
    _schedule(policy.offlineDelay, _sendOffline);
  }

  /// The user did something in the app (a key, a pointer): only the presets
  /// with an idle wait read it.
  void userActive() {
    if (_$disposed || !_$shown || policy.idleOffline == null) return;
    _restartIdle();
    if (!_$idle) return;
    _$idle = false;
    _schedule(Duration.zero, _sendOnline);
  }

  /// The feed came back after a drop: the server may have let the grant
  /// lapse meanwhile.
  void linkUp() {
    if (_$disposed || !_$shown || _$idle) return;
    _schedule(Duration.zero, _sendOnline);
  }

  void _restartIdle() {
    final idle = policy.idleOffline;
    if (idle == null) return;
    _$idleTimer?.cancel();
    _$idleTimer = Timer(idle, () {
      _$idleTimer = null;
      _$idle = true;
      _schedule(Duration.zero, _sendOffline);
    });
  }

  // A zero wait runs at once: "at once" in a preset means in the same
  // turn as the lifecycle change, not a turn later.
  void _schedule(Duration wait, void Function() run) {
    _$timer?.cancel();
    _$timer = null;
    if (wait <= Duration.zero) {
      run();
      return;
    }
    _$timer = Timer(wait, () {
      _$timer = null;
      run();
    });
  }

  void _sendOnline() => unawaited(_sendStatus(online: true));

  void _sendOffline() {
    if (_$confirmed == false) return;
    unawaited(_sendStatus(online: false));
  }

  Future<void> _sendStatus({required bool online}) async {
    final send = ++_$sends;
    try {
      final server = await _send(online: online);
      if (_$disposed) return;
      _onServerTime?.call(server, _now());
      if (send != _$sends) return;
      _$confirmed = online;
      _$confirmedAt = online ? _now() : null;
      if (online) _schedule(policy.heartbeat, _sendOnline);
    } on Object catch (error, stackTrace) {
      if (_$disposed || send != _$sends) return;
      if (error is! PresenceUnreachable) _onFailure?.call(error, stackTrace);
      final wanted = _$shown && !_$idle;
      if (wanted != online) return;
      _schedule(policy.heartbeatRetry, online ? _sendOnline : _sendOffline);
    }
  }

  /// Stops every wait; silent after. Sends nothing: the server's grant ends
  /// on its own.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$timer?.cancel();
    _$idleTimer?.cancel();
  }
}
