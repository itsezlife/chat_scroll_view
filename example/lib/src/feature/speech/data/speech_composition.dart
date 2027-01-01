import 'dart:async';

import 'package:chat_scroll_view_example/src/common/util/start_work.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/speech/controller/app_speech.dart';
import 'package:chat_scroll_view_example/src/feature/speech/data/speech_models_start.dart';
import 'package:content_model/content_model.dart' show KeyValueStore;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:mpx/mpx.dart' show IDeviceSignals, NetworkClass;

/// The app's speech turned into text.
abstract final class SpeechComposition {
  /// Composes it over the models [models] makes in [folder], on [network] and
  /// the power [signals] tell of; [hasServer] where the build has a server
  /// that hears recordings.
  ///
  /// Nothing is awaited: the settings are read behind the first frame, started
  /// through [start], and the models are made when they are first asked for.
  static AppSpeech compose({
    required TeardownStack teardowns,
    required StartWork start,
    required KeyValueStore storage,
    required SpeechModelsStarter models,
    required String? folder,
    required ValueListenable<NetworkClass> network,
    required IDeviceSignals signals,
    required bool hasServer,
  }) {
    final speech = teardowns.own(
      AppSpeech(
        hasServer: hasServer,
        start: () => models(
          folder: folder,
          conditions: () => SpeechModelsStart.conditionsOf(
            network.value,
            isSavingPower: signals.powerSaving.value,
          ),
        ),
      ),
      (speech) => speech.dispose(),
    );
    unawaited(start('the speech settings', () => speech.load(storage)));
    return speech;
  }
}
