import 'package:chrome_foundation/chrome_foundation.dart' show ChromeSoundSlot;
import 'package:flutter/foundation.dart' show immutable;
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_cues/mpx_cues.dart';

/// The app's sample for each sound slot, and how each is played.
///
/// A slot that is not here is silent; the haptic beside it still plays.
@immutable
final class CueSamples {
  /// The samples [of] each slot. Those of [notices] are played as a
  /// notification is, the others as feedback of the interface.
  const CueSamples(this.of, {this.notices = const {ChromeSoundSlot.notice}});

  /// The app's own files, one per slot of the chat (`assets/cues/`).
  static const CueSamples app = CueSamples({
    ChromeSoundSlot.sent: SampleSource.asset('assets/cues/sent.wav'),
    ChromeSoundSlot.received: SampleSource.asset('assets/cues/received.wav'),
    ChromeSoundSlot.recordStart: SampleSource.asset(
      'assets/cues/recordStart.wav',
    ),
    ChromeSoundSlot.notice: SampleSource.asset('assets/cues/notice.wav'),
  });

  /// Each slot's sample.
  final Map<ChromeSoundSlot, SampleSource> of;

  /// The slots that sound by the volume and the ringer of notifications.
  final Set<ChromeSoundSlot> notices;

  /// What the sample of [slot] is played for.
  SampleUse useOf(ChromeSoundSlot slot) =>
      notices.contains(slot) ? SampleUse.notification : SampleUse.feedback;

  /// How samples are played on [platform]: the preset, but on Android a phone
  /// set to vibrate still ticks, and only the silent mode and Do Not Disturb
  /// silence it.
  static SamplePolicy policyOf(SoundPlatform platform) => switch (platform) {
    SoundPlatform.android => SamplePolicy(
      voices: SamplePolicies.android.voices,
      silentRingers: const {RingerMode.silent},
      isSilentInQuietMode: SamplePolicies.android.isSilentInQuietMode,
    ),
    SoundPlatform.ios ||
    SoundPlatform.desktop ||
    SoundPlatform.web => SamplePolicies.of(platform),
  };
}
