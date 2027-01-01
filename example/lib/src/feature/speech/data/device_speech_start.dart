import 'package:flutter/foundation.dart';
import 'package:l/l.dart';
import 'package:mpx/mpx.dart' show AutoDownloadPresets, NetworkClass;
import 'package:mpx_core/mpx_core.dart' show SoundPlatform, SpokenLanguage;
import 'package:mpx_opus/mpx_opus.dart' show LibopusCodec;
import 'package:mpx_player/mpx_player.dart' show PlatformClipSounds;
import 'package:mpx_speech/mpx_speech.dart';

/// Makes the app's [DeviceSpeech]; nothing of it is started.
///
/// Models are kept in a folder of their own in [folder], the app's own files';
/// null where there are none. [conditions] say what may be fetched unasked now,
/// on the networks of [fetchesOn] alone. [isHot] says that the device has to
/// cool, [memoryWarning] that its memory is short. [candidates] are the
/// languages the user is likely to speak, likeliest first. [lastHeard] keeps
/// the one they were last heard in live, and [isKeyboardUp] says whether the
/// soft keyboard is on the screen.
typedef DeviceSpeechStarter =
    DeviceSpeech Function({
      required SoundPlatform platform,
      required String? folder,
      required SpeechFetchConditions Function() conditions,
      required Set<SpeechNetwork> fetchesOn,
      required ValueListenable<bool> isHot,
      required Listenable memoryWarning,
      required List<SpokenLanguage> Function() candidates,
      required LastHeardLanguage lastHeard,
      required ValueGetter<bool> isKeyboardUp,
    });

/// Speech on this device, with what the app knows of it.
abstract final class DeviceSpeechStart {
  /// The name of the models' folder, and of their cache in a browser.
  ///
  /// It is left out of the device's backups by this name, in the Android
  /// backup rules and the Apple runners: the files can be fetched again.
  static const String place = 'speech-models';

  /// The engine of this device and the models that ship.
  static DeviceSpeech platform({
    required SoundPlatform platform,
    required String? folder,
    required SpeechFetchConditions Function() conditions,
    required Set<SpeechNetwork> fetchesOn,
    required ValueListenable<bool> isHot,
    required Listenable memoryWarning,
    required List<SpokenLanguage> Function() candidates,
    required LastHeardLanguage lastHeard,
    required ValueGetter<bool> isKeyboardUp,
  }) {
    if (folder == null && !kIsWeb) return const DeviceSpeech.none();
    return DeviceSpeech(
      policy: policyOf(platform, fetchesOn: fetchesOn),
      storage: SpeechModelStorage(folder == null ? place : '$folder/$place'),
      conditions: conditions,
      isHot: isHot,
      memoryWarning: memoryWarning,
      codec: LibopusCodec(),
      sounds: PlatformClipSounds(),
      candidates: candidates,
      lastHeard: lastHeard,
      isKeyboardUp: isKeyboardUp,
      onError: (error, stackTrace) =>
          l.w('Speech on the device: $error', stackTrace),
    );
  }

  /// The rules of [platform], with nothing fetched unasked on other networks
  /// than [fetchesOn].
  static DeviceSpeechPolicy policyOf(
    SoundPlatform platform, {
    required Set<SpeechNetwork> fetchesOn,
  }) {
    final policy = DeviceSpeechPolicy.of(platform);
    return policy.copyWith(fetches: policy.fetches.onlyOn(fetchesOn));
  }

  /// The networks on which files come by themselves under [presets], the app's
  /// rules for media: a model is a file too.
  static Set<SpeechNetwork> networksOf(AutoDownloadPresets presets) => {
    for (final network in NetworkClass.values)
      if (network != NetworkClass.none &&
          presets.limitsFor(null, network).video.enabled)
        _networkOf(network),
  };

  /// What unasked downloads go by, on [network].
  static SpeechFetchConditions conditionsOf(
    NetworkClass network, {
    required bool isSavingPower,
  }) => SpeechFetchConditions(
    network: _networkOf(network),
    isSavingPower: isSavingPower,
  );

  static SpeechNetwork _networkOf(NetworkClass network) => switch (network) {
    NetworkClass.none => SpeechNetwork.none,
    NetworkClass.unmetered => SpeechNetwork.unmetered,
    NetworkClass.metered => SpeechNetwork.metered,
    NetworkClass.roaming => SpeechNetwork.roaming,
  };
}
