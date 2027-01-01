/// What the app keeps of speech turned into text, and when its models are
/// made.
///
/// **Seam:** `AppSpeech` over fake models and a fake store.
library;

import 'package:chat_scroll_view_example/src/feature/speech/controller/app_speech.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

void main() {
  var started = 0;
  var disposed = 0;

  AppSpeech speechOf({bool hasServer = false, bool hasModels = true}) {
    started = disposed = 0;
    final speech = AppSpeech(
      hasServer: hasServer,
      start: () {
        started++;
        return hasModels
            ? (models: FakeSpeechModels(), dispose: () => disposed++)
            : null;
      },
    );
    addTearDown(speech.dispose);
    return speech;
  }

  test('the models are made once, when they are asked for', () {
    final speech = speechOf();
    expect(started, 0);
    expect(speech.models, same(speech.models));
    speech.settings()?.dispose();
    expect(started, 1);
    speech.dispose();
    expect(disposed, 1);
    expect(speech.models, isNull);
  });

  test('ones never asked for are not made to be freed', () {
    speechOf().dispose();
    expect((started, disposed), (0, 0));
  });

  test('where no model can be kept there are no settings', () {
    expect(speechOf(hasModels: false).settings(), isNull);
  });

  test('what the user set is there after a restart', () async {
    final storage = FakeKeyValueStore();
    final first = speechOf(hasServer: true);
    await first.load(storage);
    expect(first.liveText.value, isTrue);
    expect(first.route.value, TranscriptionRoutePolicy.serverThenDevice);
    await first.writeLiveText(on: false);
    await first.hearBy(TranscriptionRoutePolicy.device);

    final next = speechOf(hasServer: true);
    await next.load(storage);
    expect(next.liveText.value, isFalse);
    expect(next.route.value, TranscriptionRoutePolicy.device);

    // Without the server there is no choice, whatever was chosen.
    final without = speechOf();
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
    final speech = speechOf(hasServer: true);
    await speech.load(FakeKeyValueStore());
    final settings = speech.settings()!;
    addTearDown(settings.dispose);
    expect(settings.state.value.mayLeaveDevice, isTrue);
    settings
      ..writeLiveText(on: false)
      ..hearAt(SpeechPlace.device);
    await pumpEventQueue();
    expect(speech.liveText.value, isFalse);
    expect(speech.route.value, TranscriptionRoutePolicy.device);
    expect(settings.state.value.mayLeaveDevice, isFalse);
  });
}
