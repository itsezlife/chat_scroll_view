import 'package:chrome_foundation/src/cue/chrome_cues.dart';
import 'package:chrome_foundation/src/cue/chrome_moment.dart';

/// The two haptics the chrome had before the cue door, played through it.
/// Name a [ChromeMoment] to [ChromeCues.play] instead.
abstract final class ChromeHaptics {
  /// A long press was accepted.
  static Future<void> longPress() async =>
      ChromeCues.play(ChromeMoment.rowHeld);

  /// A drag crossed the point past which its release acts.
  static Future<void> threshold() async =>
      ChromeCues.play(ChromeMoment.swipeArmed);
}
