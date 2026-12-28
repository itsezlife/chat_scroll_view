import 'dart:async';

import 'package:flutter/services.dart';

/// The screen as bright as it gets, for as long as it is a light.
///
/// Android sets the brightness of the activity's window, which goes with the
/// window; iOS sets the screen's and puts it back, also as the app is left.
/// Elsewhere nothing happens.
final class ScreenLight {
  /// The screen behind [channel].
  const ScreenLight({MethodChannel channel = _light}) : _channel = channel;

  static const _light = MethodChannel('chat_scroll_view_example/light');

  final MethodChannel _channel;

  /// Makes the screen bright, or as it was before.
  // The callback of a skin has this form.
  // ignore: avoid_positional_boolean_parameters
  void set(bool isBright) => unawaited(_set(isBright));

  Future<void> _set(bool isBright) async {
    try {
      await _channel.invokeMethod<void>('bright', isBright);
    } on MissingPluginException {
      // This platform's screen is not set by the app, or it is a widget test.
    }
  }
}
