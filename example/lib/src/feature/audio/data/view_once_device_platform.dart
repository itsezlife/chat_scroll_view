import 'dart:async';

import 'package:chat_scroll_view_example/src/common/platform/secure_window.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_protection.dart'
    show ChatProtectionOp;
import 'package:chat_ui/chat_ui.dart' show ViewOnceDevice;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// This device while an item played once is open.
///
/// | | Hides the window | Tells of a screenshot, a recording |
/// | --- | --- | --- |
/// | Android, macOS, Windows | yes, by [SecureWindow] | no |
/// | iOS | no | yes, a screenshot only once taken |
/// | Linux, the web | no | no |
///
/// It does not know the volume and does not keep the screen on.
final class ViewOnceDevice$Platform implements ViewOnceDevice {
  /// The device behind [window], and on iOS [screen], which is asked at once
  /// whether the screen is recorded. There is one for the app.
  ViewOnceDevice$Platform({SecureWindow? window, MethodChannel? screen})
    : _claim = SecureWindowClaim(window ?? SecureWindow.shared),
      _screen =
          screen ?? const MethodChannel('chat_scroll_view_example/screen') {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      _screen.setMethodCallHandler(_onScreen);
      unawaited(_watch());
    }
  }

  final SecureWindowClaim _claim;
  final MethodChannel _screen;
  final List<VoidCallback> _$listeners = [];
  bool _$isRecorded = false;
  bool _$isHidden = false;

  // --- Out of captures ---

  @override
  void guard({required bool isHidden, required bool staysAwake}) =>
      _hide(isHidden);

  @override
  void release() => _hide(false);

  void _hide(bool isHidden) {
    if (isHidden == _$isHidden) return;
    _$isHidden = isHidden;
    unawaited(_apply(isHidden));
  }

  Future<void> _apply(bool isHidden) async {
    final outcome = await _claim.set(secure: isHidden);
    ChatDiagnostics.current.emit(
      outcome == SecureWindowOutcome.failed
          ? ChatEventLevel.warning
          : ChatEventLevel.info,
      ChatEventCategory.capabilities,
      ChatProtectionOp.captureBlocked,
      fields: () => {'on': isHidden, 'outcome': outcome.name},
    );
  }

  // --- Told of captures ---

  @override
  bool get isScreenRecorded => _$isRecorded;

  @override
  void addScreenshotListener(VoidCallback listener) =>
      _$listeners.add(listener);

  @override
  void removeScreenshotListener(VoidCallback listener) =>
      _$listeners.remove(listener);

  // Asks the platform's side to tell what it sees, and what is so already.
  Future<void> _watch() async {
    try {
      _$isRecorded = await _screen.invokeMethod<bool>('watch') ?? false;
    } on MissingPluginException {
      // A widget test: no capture is seen.
    }
  }

  Future<void> _onScreen(MethodCall call) async {
    switch (call) {
      case MethodCall(method: 'recorded', arguments: final bool isRecorded):
        final begins = isRecorded && !_$isRecorded;
        _$isRecorded = isRecorded;
        if (begins) _tell();
      case MethodCall(method: 'screenshot'):
        _tell();
      default:
        throw MissingPluginException(call.method);
    }
  }

  void _tell() {
    for (final listener in [..._$listeners]) {
      listener();
    }
  }

  // --- Not known here ---

  @override
  Future<double?> readVolume() async => null;

  @override
  void showVolume() {}
}
