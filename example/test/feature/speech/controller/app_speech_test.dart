/// What the app keeps of speech turned into text.
///
/// **Seam:** `AppSpeech` over a fake device and a fake store.
library;

import 'package:chat_scroll_view_example/src/feature/speech/controller/app_speech.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import '../../../support/device_speech_fake.dart';

void main() {
  late DeviceSpeech$Fake device;

  AppSpeech speechOf({bool hasServer = false, SpeechModels? models}) {
    device = DeviceSpeech$Fake(models: models);
    final speech = AppSpeech(device: device, hasServer: hasServer);
    addTearDown(speech.dispose);
    return speech;
  }

  test('there are settings once the device has its models', () {
    final speech = speechOf();
    expect(speech.settings(), isNull);
    device.models.value = FakeSpeechModels();
    final settings = speech.settings();
    addTearDown(() => settings?.dispose());
    expect(settings, isNotNull);
  });

  test('nothing leaves the device before the user says so, also in a build '
      'with a server', () async {
    final speech = speechOf(hasServer: true, models: FakeSpeechModels());
    expect(speech.route.value, TranscriptionRoutePolicy.device);
    await speech.load(FakeKeyValueStore());
    expect(speech.route.value, TranscriptionRoutePolicy.device);
    final settings = speech.settings()!;
    addTearDown(settings.dispose);
    expect(settings.state.value.place, isNotNull, reason: 'a choice there is');
    expect(settings.state.value.mayLeaveDevice, isFalse);
  });

  test('what the user set is there after a restart', () async {
    final storage = FakeKeyValueStore();
    final first = speechOf(hasServer: true);
    await first.load(storage);
    expect(first.liveText.value, isTrue);
    await first.writeLiveText(on: false);
    await first.hearBy(TranscriptionRoutePolicy.serverThenDevice);

    final next = speechOf(hasServer: true);
    await next.load(storage);
    expect(next.liveText.value, isFalse);
    expect(next.route.value, TranscriptionRoutePolicy.serverThenDevice);

    // Without the server there is no choice, whatever was chosen.
    final without = speechOf(models: FakeSpeechModels());
    await without.load(storage);
    await without.hearBy(TranscriptionRoutePolicy.serverThenDevice);
    expect(without.route.value, TranscriptionRoutePolicy.device);
    final settings = without.settings()!;
    addTearDown(settings.dispose);
    expect(settings.state.value.place, isNull);
    expect(settings.state.value.mayLeaveDevice, isFalse);
  });

  test('what is set before the settings are read is kept', () async {
    final storage = FakeKeyValueStore();
    final speech = speechOf();
    final written = speech.writeLiveText(on: false);
    await speech.load(storage);
    await written;
    expect(speech.liveText.value, isFalse);
  });

  test('its settings change what it keeps', () async {
    final speech = speechOf(hasServer: true, models: FakeSpeechModels());
    await speech.load(FakeKeyValueStore());
    final settings = speech.settings()!;
    addTearDown(settings.dispose);
    settings
      ..writeLiveText(on: false)
      ..hearAt(SpeechPlace.server);
    await pumpEventQueue();
    expect(speech.liveText.value, isFalse);
    expect(speech.route.value, TranscriptionRoutePolicy.serverThenDevice);
    expect(settings.state.value.mayLeaveDevice, isTrue);
  });
}
