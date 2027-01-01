import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_speech/mpx_speech.dart' show DeviceSpeech;

/// Speech over a recogniser a test answers for.
final class DeviceSpeech$Fake implements DeviceSpeech {
  /// [recogniser] hears recordings and [live] who speaks, with [models];
  /// without them this device has no engine.
  DeviceSpeech$Fake({
    ClipRecogniser? recogniser,
    RecordRecogniser? live,
    this.models,
  }) : recogniser = recogniser ?? const DeviceSpeech.none().recogniser,
       live = ValueNotifier(live);

  @override
  final ClipRecogniser recogniser;

  @override
  final ValueNotifier<RecordRecogniser?> live;

  @override
  final SpeechModels? models;

  @override
  Future<void> start() async {}

  @override
  Future<void> dispose() async => live.dispose();
}
