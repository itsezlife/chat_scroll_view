import 'dart:async';

import 'package:chat_scroll_view_example/src/common/util/start_work.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/speech/controller/app_speech.dart';
import 'package:chat_scroll_view_example/src/feature/speech/data/device_speech.dart';
import 'package:chat_scroll_view_example/src/feature/speech/data/last_heard_language_stored.dart';
import 'package:content_model/content_model.dart' show KeyValueStore;

/// The app's speech turned into text.
abstract final class SpeechComposition {
  /// Composes it over [device], which it closes; [hasServer] where the build
  /// has a server that hears recordings. What [lastHeard] keeps is read from
  /// here on.
  ///
  /// Nothing is awaited: the settings are read, and the device's engine is
  /// looked at behind the first frame, both started through [start].
  static AppSpeech compose({
    required TeardownStack teardowns,
    required StartWork start,
    required KeyValueStore storage,
    required DeviceSpeech device,
    required LastHeardLanguage$Stored lastHeard,
    required bool hasServer,
  }) {
    teardowns.own(lastHeard, (lastHeard) => lastHeard.dispose());
    teardowns.ownAsync(
      device,
      (device) => device.dispose(),
      what: 'the speech of the device',
    );
    final speech = teardowns.own(
      AppSpeech(device: device, hasServer: hasServer),
      (speech) => speech.dispose(),
    );
    unawaited(start('the speech settings', () => speech.load(storage)));
    unawaited(start('the last heard language', lastHeard.load));
    unawaited(
      start('the speech of the device', device.start, afterFirstFrame: true),
    );
    return speech;
  }
}
