import 'package:chrome_foundation/src/cue/chrome_cue.dart';
import 'package:chrome_foundation/src/cue/chrome_cue_sink.dart';
import 'package:chrome_foundation/src/cue/chrome_moment.dart';

/// The host's switches in front of its sink: what a switch that is off holds
/// back does not reach [sink], and the other half of the cue still does.
///
/// The switches are asked as each cue plays, so a change of a setting needs
/// no new door.
///
/// ```dart
/// ChromeCues.bind(ChromeCues(
///   sink: ChromeCueGate(
///     samplesAndHaptics,
///     sounds: (moment) => settings.sounds,
///     haptics: (moment) => settings.haptics,
///   ),
/// ));
/// ```
final class ChromeCueGate implements ChromeCueSink {
  /// Switches in front of [sink]; one left out is always on.
  const ChromeCueGate(this.sink, {this.sounds, this.haptics});

  /// Where what passes goes.
  final ChromeCueSink sink;

  /// Whether the sound of a moment passes now.
  final bool Function(ChromeMoment moment)? sounds;

  /// Whether the haptic of a moment passes now.
  final bool Function(ChromeMoment moment)? haptics;

  @override
  void play(ChromeMoment moment, ChromeCue cue) {
    var passed = cue;
    if (cue.sound != null && !(sounds?.call(moment) ?? true)) {
      passed = passed.copyWith(sound: () => null);
    }
    if (cue.haptic != null && !(haptics?.call(moment) ?? true)) {
      passed = passed.copyWith(haptic: () => null);
    }
    if (!passed.isNone) sink.play(moment, passed);
  }
}
