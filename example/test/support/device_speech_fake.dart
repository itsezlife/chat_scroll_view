import 'package:chat_scroll_view_example/src/feature/speech/data/device_speech.dart';
import 'package:flutter/animation.dart' show AlwaysStoppedAnimation;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';

/// Speech over a recogniser a test answers for.
final class DeviceSpeech$Fake implements DeviceSpeech {
  /// [recogniser] hears recordings and [live] who speaks, with [models];
  /// without them this device has no engine.
  DeviceSpeech$Fake({
    ClipRecogniser? recogniser,
    RecordRecogniser? live,
    SpeechModels? models,
  }) : recogniser = recogniser ?? const _NoEngine(),
       live = ValueNotifier(live),
       models = ValueNotifier(models);

  @override
  final ClipRecogniser recogniser;

  @override
  final ValueNotifier<RecordRecogniser?> live;

  @override
  final ValueNotifier<SpeechModels?> models;

  @override
  Future<void> start() async {}

  @override
  Future<void> dispose() async {
    live.dispose();
    models.dispose();
  }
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
