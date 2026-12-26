import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What became of a wish to keep the app's window out of captures.
enum SecureWindowOutcome {
  /// The window is as every claim wants it.
  applied,

  /// The platform has no such thing to set: iOS, Linux and the web.
  cannot,

  /// The platform has it and did not take it, or has no app's side of it
  /// (a widget test).
  failed,
}

/// The app's window, kept out of screenshots and recordings of the screen for
/// as long as one [SecureWindowClaim] wants it.
///
/// Android sets the secure flag of the activity's window: no screenshot is
/// taken, and a recording is blank. macOS sets the window's sharing type, and
/// Windows its display affinity: the window is left out, or black before
/// Windows 10 2004. Whether every capture tool minds it is the system's. None
/// of it outlives the window, so an app that dies leaves nothing behind.
final class SecureWindow {
  /// The window behind [channel].
  SecureWindow({MethodChannel channel = _system}) : _channel = channel;

  static const _system = MethodChannel('chat_scroll_view_example/system');

  /// The app's one window.
  static final SecureWindow shared = SecureWindow();

  final MethodChannel _channel;

  final Set<SecureWindowClaim> _$claims = {};

  // What the platform was last asked, and its answer.
  bool _$isAsked = false;
  Future<SecureWindowOutcome> _$answer = Future.value(
    SecureWindowOutcome.applied,
  );

  Future<SecureWindowOutcome> _set(
    SecureWindowClaim claim, {
    required bool secure,
  }) {
    secure ? _$claims.add(claim) : _$claims.remove(claim);
    final wants = _$claims.isNotEmpty;
    if (wants == _$isAsked) return _$answer;
    _$isAsked = wants;
    return _$answer = _ask(secure: wants);
  }

  static bool get _canHide =>
      !kIsWeb &&
      switch (defaultTargetPlatform) {
        TargetPlatform.android ||
        TargetPlatform.macOS ||
        TargetPlatform.windows => true,
        TargetPlatform.iOS ||
        TargetPlatform.linux ||
        TargetPlatform.fuchsia => false,
      };

  Future<SecureWindowOutcome> _ask({required bool secure}) async {
    if (!_canHide) return SecureWindowOutcome.cannot;
    try {
      return await _channel.invokeMethod<bool>('secureWindow', secure) ?? false
          ? SecureWindowOutcome.applied
          : SecureWindowOutcome.failed;
    } on MissingPluginException {
      return SecureWindowOutcome.failed;
    } on PlatformException {
      return SecureWindowOutcome.failed;
    }
  }
}

/// One owner's wish on a [SecureWindow].
final class SecureWindowClaim {
  /// A wish on the window, which wants nothing yet.
  SecureWindowClaim(this._window);

  final SecureWindow _window;

  /// Wants the window secure, or wants it no more.
  Future<SecureWindowOutcome> set({required bool secure}) =>
      _window._set(this, secure: secure);
}
