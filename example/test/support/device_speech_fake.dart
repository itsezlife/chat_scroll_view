import 'package:chat_scroll_view_example/src/feature/speech/data/device_speech.dart';
import 'package:flutter/animation.dart' show AlwaysStoppedAnimation;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';

/// Speech over a recogniser a test answers for.
final class DeviceSpeech$Fake implements DeviceSpeech {
  /// [recogniser] hears, with [models]; without one this device has no engine.
  DeviceSpeech$Fake({ClipRecogniser? recogniser, SpeechModels? models})
    : recogniser = recogniser ?? const _NoEngine(),
      models = ValueNotifier(models);

  @override
  final ClipRecogniser recogniser;

  @override
  final ValueNotifier<SpeechModels?> models;

  @override
  Future<void> start() async {}

  @override
  Future<void> dispose() async => models.dispose();
}

final class _NoEngine implements ClipRecogniser {
  const _NoEngine();

  @override
  Listenable get refusals => const AlwaysStoppedAnimation(0);

  @override
  SpeechFailure? refusalOf(SpokenClip clip) =>
      const SpeechFailure.unavailable();

  @override
  Stream<ClipHearing> hear(SpokenClip clip, {SpokenLanguage? language}) =>
      Stream.value(const ClipHearing.failed(SpeechFailure.unavailable()));
}
