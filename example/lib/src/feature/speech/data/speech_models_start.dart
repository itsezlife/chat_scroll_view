import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:l/l.dart';
import 'package:mpx/mpx.dart' show NetworkClass;
import 'package:mpx_speech/mpx_speech.dart';

/// Makes the models an engine of `engineVersion` writes with, kept in `folder`,
/// the app's own files' (null where there are none); null where none can be
/// kept. The caller frees them.
typedef SpeechModelsStarter =
    SpeechModelStore? Function({
      required String? folder,
      required int engineVersion,
      required SpeechFetchConditions Function() conditions,
    });

/// The app's models of speech.
abstract final class SpeechModelsStart {
  /// The name of their folder, and of their cache in a browser.
  ///
  /// It is left out of the device's backups by this name, in the Android
  /// backup rules and the Apple runners: the files can be fetched again.
  static const String place = 'speech-models';

  /// The models that ship, from the public repository. Making them lists what
  /// is here; nothing is fetched before the user asks for it.
  static SpeechModelStore? platform({
    required String? folder,
    required int engineVersion,
    required SpeechFetchConditions Function() conditions,
  }) {
    if (folder == null && !kIsWeb) return null;
    return SpeechModelStore(
      storage: SpeechModelStorage(folder == null ? place : '$folder/$place'),
      engineVersion: engineVersion,
      conditions: conditions,
      onError: (error, stackTrace) =>
          l.w('A model of speech failed: $error', stackTrace),
    );
  }

  /// What automatic downloads go by, on [network].
  static SpeechFetchConditions conditionsOf(
    NetworkClass network, {
    required bool isSavingPower,
  }) => SpeechFetchConditions(
    network: switch (network) {
      NetworkClass.none => SpeechNetwork.none,
      NetworkClass.unmetered => SpeechNetwork.unmetered,
      NetworkClass.metered => SpeechNetwork.metered,
      NetworkClass.roaming => SpeechNetwork.roaming,
    },
    isSavingPower: isSavingPower,
  );
}
