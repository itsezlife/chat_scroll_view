import 'dart:async';

import 'package:chrome_foundation/src/cue/chrome_cue.dart';
import 'package:chrome_foundation/src/cue/chrome_moment.dart';
import 'package:flutter/services.dart';

/// Where the cue door sends what a moment plays.
///
/// The default, [ChromeCueSink.system], plays the system's haptics and no
/// samples. A host implements its own over its haptic and sample player,
/// registers a file per `ChromeSoundSlot` there, and puts its switches
/// ("Sounds", "Haptics", the sounds of the open chat) in front of it: the
/// door has none.
abstract interface class ChromeCueSink {
  /// The system's haptics, no samples.
  const factory ChromeCueSink.system() = ChromeCueSink$System;

  /// Plays [cue], the row of [moment] past the door's guards; it is never
  /// empty. Returns at once: loading and playing are the sink's own time.
  /// A sound slot with no file is silent, and the haptic still plays.
  void play(ChromeMoment moment, ChromeCue cue);
}

/// The default sink: each haptic kind as the system has it, and of the sound
/// slots only `ChromeSoundSlot.systemClick`, which needs no file.
///
/// The system has no soft and no rigid impact to ask for here: they are the
/// light and the medium one.
final class ChromeCueSink$System implements ChromeCueSink {
  /// The default sink.
  const ChromeCueSink$System();

  @override
  void play(ChromeMoment moment, ChromeCue cue) {
    switch (cue.haptic) {
      case ChromeHapticKind.selection:
        unawaited(HapticFeedback.selectionClick());
      case ChromeHapticKind.light || ChromeHapticKind.soft:
        unawaited(HapticFeedback.lightImpact());
      case ChromeHapticKind.medium || ChromeHapticKind.rigid:
        unawaited(HapticFeedback.mediumImpact());
      case ChromeHapticKind.heavy:
        unawaited(HapticFeedback.heavyImpact());
      case ChromeHapticKind.success:
        unawaited(HapticFeedback.successNotification());
      case ChromeHapticKind.warning:
        unawaited(HapticFeedback.warningNotification());
      case ChromeHapticKind.error:
        unawaited(HapticFeedback.errorNotification());
      case ChromeHapticKind.notification || ChromeHapticKind.longPress:
        unawaited(HapticFeedback.vibrate());
      case null:
        break;
    }
    if (cue.sound == ChromeSoundSlot.systemClick) {
      unawaited(SystemSound.play(SystemSoundType.click));
    }
  }
}
