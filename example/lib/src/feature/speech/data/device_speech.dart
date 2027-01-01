import 'package:flutter/foundation.dart';
import 'package:mpx/mpx.dart' show IDeviceSignals, NetworkClass;
import 'package:mpx_core/mpx_core.dart'
    show
        ClipRecogniser,
        RecordRecogniser,
        SoundPlatform,
        SpeechModels,
        SpokenLanguage;
import 'package:mpx_speech/mpx_speech.dart' show LastHeardLanguage;

/// Speech turned into text on this device: one for the app, made with it and
/// there until it closes.
abstract interface class DeviceSpeech {
  /// Hears finished recordings. There from the start, also on a device that
  /// turns out to have no engine: it says so itself once that is known, and
  /// what is asked of it before waits.
  ClipRecogniser get recogniser;

  /// Writes down who speaks now; null until [start] ended, and on a device
  /// without an engine.
  ValueListenable<RecordRecogniser?> get live;

  /// The models it writes with, for a settings surface; null until [start]
  /// ended, and where none can be kept.
  ValueListenable<SpeechModels?> get models;

  /// Finds out what there is, once. A recording that is asked for starts it
  /// too.
  Future<void> start();

  /// Ends what is heard and lets the engine and the models go. Idempotent.
  Future<void> dispose();
}

/// Makes the app's [DeviceSpeech]; nothing of it is started.
///
/// Models are kept in a folder of their own in [folder], the app's own files';
/// null where there are none. [network] and [signals] say what may be fetched
/// unasked and when the device has to cool, [memoryWarning] when its memory is
/// short. [candidates] are the languages the user is likely to speak, likeliest
/// first. [lastHeard] keeps the one they were last heard in live, and
/// [isKeyboardUp] says whether the soft keyboard is on the screen.
typedef DeviceSpeechStarter =
    DeviceSpeech Function({
      required SoundPlatform platform,
      required String? folder,
      required IDeviceSignals signals,
      required ValueListenable<NetworkClass> network,
      required Listenable memoryWarning,
      required List<SpokenLanguage> Function() candidates,
      required LastHeardLanguage lastHeard,
      required ValueGetter<bool> isKeyboardUp,
    });
