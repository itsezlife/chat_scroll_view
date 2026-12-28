import 'dart:async';

import 'package:flutter/services.dart';

/// What the volume keys of an Android phone change while the app is in front
/// (`MainActivity` answers).
abstract final class EarVolume$Android {
  static const MethodChannel _channel = MethodChannel(
    'chat_scroll_view_example/system',
  );

  /// The volume of the earpiece while [atEar], what the system says otherwise.
  // ignore: avoid_positional_boolean_parameters
  static void set(bool atEar) =>
      unawaited(_channel.invokeMethod<void>('volumeKeysAtEar', atEar));
}
