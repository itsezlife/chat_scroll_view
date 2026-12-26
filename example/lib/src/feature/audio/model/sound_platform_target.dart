import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

/// The platform the app sounds as, as the presets that are not of sound name
/// it: one answer for the bar, the keys, the cues and the player.
extension SoundPlatformTarget on SoundPlatform {
  /// Whether it is a browser, on any device.
  bool get isWeb => this == SoundPlatform.web;

  /// The target platform it is. Which desktop, and which device a browser is
  /// on, are this device's to say.
  TargetPlatform get target => switch (this) {
    SoundPlatform.android => TargetPlatform.android,
    SoundPlatform.ios => TargetPlatform.iOS,
    SoundPlatform.desktop => switch (defaultTargetPlatform) {
      final TargetPlatform desktop &&
          (TargetPlatform.macOS ||
              TargetPlatform.windows ||
              TargetPlatform.linux) =>
        desktop,
      _ => TargetPlatform.linux,
    },
    SoundPlatform.web => defaultTargetPlatform,
  };
}
