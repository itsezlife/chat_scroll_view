import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/widgets.dart' show TargetPlatform;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_cues/mpx_cues.dart';
import 'package:mpx_player/mpx_player.dart' show VideoSound;

/// The platform's side of the app's sound, which a test replaces with fakes.
final class SoundPorts {
  /// The parts given; what is made of them owns them.
  const SoundPorts({
    required this.platform,
    required this.hands,
    required this.samples,
    required this.hapticsOf,
  });

  /// This device's.
  factory SoundPorts.device() {
    // One output layer for everything where the app has one (Windows, Linux):
    // a second would open the device twice.
    final desktop = DesktopSoundHands.open();
    return SoundPorts(
      platform: switch (defaultTargetPlatform) {
        _ when kIsWeb => SoundPlatform.web,
        TargetPlatform.android => SoundPlatform.android,
        TargetPlatform.iOS => SoundPlatform.ios,
        _ => SoundPlatform.desktop,
      },
      hands: desktop ?? VideoSound.hands(),
      samples: PlatformSampleHands.forPlatform(layer: desktop?.layer),
      hapticsOf: (arbiter) =>
          PlatformHapticPlayer.forPlatform(arbiter: arbiter),
    );
  }

  /// Whose rules the arbiter and the samples follow.
  final SoundPlatform platform;

  /// What the one arbiter works through.
  final SoundHands hands;

  /// What plays the samples; null where nothing can.
  final SampleHands? samples;

  /// Makes what is felt, still where the arbiter says the microphone records.
  final HapticPlayer Function(SoundArbiter arbiter) hapticsOf;
}
