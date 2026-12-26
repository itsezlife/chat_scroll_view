import 'dart:async';

import 'package:chat_scroll_view_example/src/common/util/start_work.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_audio.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/chrome_cue_sink_samples.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/cue_settings.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/notice_previews.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/tone_catalog_device.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/cue_samples.dart';
import 'package:chat_ui/chat_ui.dart' show ChatUiCues;
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeCues;
import 'package:content_model/content_model.dart' show KeyValueStore, ToneRules;
import 'package:mpx_core/mpx_core.dart'
    show PolicySoundArbiter, SoundPlatform, SoundPolicies;
import 'package:mpx_cues/mpx_cues.dart'
    show NoHapticPlayer, PolicySamplePlayer, RingerMode;

/// The app's sound: the arbiter, the samples, the haptics and the cue door.
abstract final class AudioComposition {
  /// Composes the sound over [ports], which it takes over.
  ///
  /// Nothing of it is awaited: the switches are read from [storage] at once
  /// and the samples after the first frame, both started through [start].
  /// With [ownsProcess] the door becomes the process's, for the packages'
  /// own cues and the viewport's; a test leaves the process as it is.
  static AppAudio compose({
    required TeardownStack teardowns,
    required StartWork start,
    required KeyValueStore storage,
    required SoundPorts ports,
    required bool ownsProcess,
  }) {
    final arbiter = teardowns.ownAsync(
      PolicySoundArbiter(
        policy: SoundPolicies.of(ports.platform),
        hands: ports.hands,
      ),
      (arbiter) => arbiter.dispose(),
      what: 'the sound arbiter',
      // What plays lets go of its claims first.
      afterDependents: true,
    );
    final settings = teardowns.own(
      CueSettings(),
      (settings) => settings.dispose(),
    );
    final player = switch (ports.samples) {
      final hands? => teardowns.ownAsync(
        PolicySamplePlayer(
          arbiter: arbiter,
          hands: hands,
          policy: CueSamples.policyOf(ports.platform),
        ),
        (player) => player.dispose(),
        what: 'the sample player',
      ),
      null => null,
    };
    final haptics = ports.hapticsOf(arbiter);
    final sink = ChromeCueSink$Samples(
      samples: CueSamples.app,
      player: player,
      haptics: haptics,
    );
    final audio = AppAudio(
      arbiter: arbiter,
      sink: sink,
      settings: settings,
      previews: NoticePreviews(player: player),
      vibrates: haptics is! NoHapticPlayer,
      isRingerSilent: switch ((ports.platform, ports.samples)) {
        (SoundPlatform.android, final hands?) =>
          () => hands.ringer != RingerMode.normal,
        _ => null,
      },
    );
    unawaited(start('the cue switches', () => settings.load(storage)));
    unawaited(start('the cue samples', afterFirstFrame: true, sink.load));
    if (ownsProcess) {
      ChromeCues.bind(audio.door);
      ChatUiCues.bindViewport();
      teardowns.add(() {
        ChatUiCues.unbindViewport();
        ChromeCues.unbind();
      });
    }
    return audio;
  }

  /// The tones [account] can choose from, over [ports].
  ///
  /// The device's list and the added ones are read when a picker or a notice
  /// asks for them first.
  static ToneCatalog$Device tones({
    required TeardownStack teardowns,
    required KeyValueStore storage,
    required SoundPorts ports,
    required AccountCacheOwner account,
  }) => teardowns.own(
    ToneCatalog$Device(
      rules: switch (ports.platform) {
        SoundPlatform.android => ToneRules.android,
        SoundPlatform.ios => ToneRules.ios,
        SoundPlatform.desktop => ToneRules.desktop,
        SoundPlatform.web => ToneRules.web,
      },
      account: account,
      storage: storage,
      files: ports.toneFiles(),
      system: ports.systemTones,
    ),
    (tones) => tones.dispose(),
  );
}
