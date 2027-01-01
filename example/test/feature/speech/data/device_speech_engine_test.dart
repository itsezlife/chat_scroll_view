/// Speech on the device, from a run that started nothing to a recording that is
/// heard.
///
/// **Seam:** `DeviceSpeech`, as the app's own fills it, over a made-up library,
/// models in memory and a device in the test's hands.
library;

import 'package:chat_scroll_view_example/src/feature/speech/data/device_speech_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart' show NetworkClass, ThermalStatus;
import 'package:mpx/testing.dart' show FakeDeviceSignals;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_speech/mpx_speech.dart';
import 'package:mpx_speech/testing.dart';
import 'package:tinyasr/testing.dart';

void main() {
  late FakeTinyasr library;
  late FakeSpeechModelSource source;
  late FakeDeviceSignals signals;
  late int opens;

  setUp(() {
    library = FakeTinyasr(languages: ['en', 'de']);
    source = FakeSpeechModelSource();
    signals = FakeDeviceSignals();
    addTearDown(signals.dispose);
    opens = 0;
  });

  DeviceSpeech$Engine make({bool hasStorage = true}) {
    final speech = DeviceSpeech$Engine(
      engine: ({required discard, required isHot, required memoryWarning}) =>
          SpeechEngine(
            policy: const SpeechEnginePolicy(),
            processor: const SpeechProcessor(),
            discard: discard,
            isHot: isHot,
            memoryWarning: memoryWarning,
            open: (_) {
              opens++;
              return library.recognizer();
            },
          ),
      storage: hasStorage ? FakeSpeechModelStorage() : null,
      signals: signals,
      network: signals.network,
      memoryWarning: ChangeNotifier(),
      candidates: () => const [SpokenLanguage('en')],
      codec: FakeOggOpusCodec(),
      sounds: FakeClipSounds(),
      source: source,
    );
    addTearDown(speech.dispose);
    return speech;
  }

  SpokenClip clip() => SpokenClip(
    key: 'voice',
    mimeType: 'audio/ogg',
    open: () async => ClipFile.bytes(
      FakeOggOpusCodec.fileOf(
        Float32List.fromList([
          for (var i = 0; i < 3 * 48000; i++)
            if (i ~/ 48000 == 1) (i ~/ 60).isEven ? .3 : -.3 else 0,
        ]),
      ),
    ),
  );

  Future<void> arrive() async {
    await pumpEventQueue();
    while (source.reading.isNotEmpty) {
      source.arrive();
      await pumpEventQueue();
    }
  }

  test('made, it has started nothing; a recording has its button', () async {
    final speech = make();
    await pumpEventQueue();
    expect(opens, 0);
    expect(source.asked, 0);
    expect(speech.models.value, isNull);
    expect(speech.recogniser.refusalOf(clip()), isNull);
  });

  test('a recording asked for first starts it, fetches its model and is '
      'heard', () async {
    final speech = make();
    final events = <ClipHearing>[];
    final heard = speech.recogniser
        .hear(clip(), language: const SpokenLanguage('en'))
        .listen(events.add)
        .asFuture<void>();
    await arrive();
    await heard;
    expect(opens, 1);
    expect(events.first, const ClipHearing.waiting());
    expect(events, contains(isA<ClipHearing$Downloading>()));
    expect(
      events.last,
      isA<ClipHearing$Heard>().having(
        (heard) => heard.speech.text.text,
        'text',
        'one two three',
      ),
    );
    expect(speech.models.value, isNotNull);
  });

  test('without an engine nothing is heard, and the rows are told', () async {
    library.isAvailable = false;
    final speech = make();
    var told = 0;
    speech.recogniser.refusals.addListener(() => told++);
    final early = speech.recogniser.hear(clip()).last;
    await speech.start();
    expect(await early, const ClipHearing.failed(SpeechFailure.unavailable()));
    expect(told, greaterThan(0));
    expect(
      speech.recogniser.refusalOf(clip()),
      const SpeechFailure.unavailable(),
    );
    expect(
      speech.models.value?.state.value.listing,
      SpeechModelsListing.unavailable,
    );
  });

  test('where nothing can be kept the engine is not started', () async {
    final speech = make(hasStorage: false);
    await speech.start();
    expect(opens, 0);
    expect(
      speech.recogniser.refusalOf(clip()),
      const SpeechFailure.unavailable(),
    );
    expect(speech.models.value, isNull);
  });

  test('a hot device hears no recording until it cooled', () async {
    final speech = make();
    signals.thermal.value = ThermalStatus.serious;
    final events = <ClipHearing>[];
    final heard = speech.recogniser
        .hear(clip(), language: const SpokenLanguage('en'))
        .listen(events.add)
        .asFuture<void>();
    await arrive();
    expect(events, isNot(contains(isA<ClipHearing$Heard>())));
    signals.thermal.value = ThermalStatus.fair;
    await heard;
    expect(events.last, isA<ClipHearing$Heard>());
  });

  test('one let go before the engine is known is not heard', () async {
    final speech = make();
    final events = <ClipHearing>[];
    final heard = speech.recogniser.hear(clip()).listen(events.add);
    await heard.cancel();
    await arrive();
    expect(events, isEmpty);
    expect(source.reads, isEmpty);
  });

  test('closed twice, and closed while it starts, it is closed', () async {
    final speech = make();
    final starting = speech.start();
    await Future.wait([speech.dispose(), speech.dispose(), starting]);
    expect(library.running, 0);
  });

  test('downloads go by the network and the power the device has', () {
    for (final (network, expected) in const [
      (NetworkClass.none, SpeechNetwork.none),
      (NetworkClass.unmetered, SpeechNetwork.unmetered),
      (NetworkClass.metered, SpeechNetwork.metered),
      (NetworkClass.roaming, SpeechNetwork.roaming),
    ]) {
      final conditions = DeviceSpeech$Engine.conditionsOf(
        network,
        savesPower: true,
      );
      expect(conditions.network, expected);
      expect(conditions.isSavingPower, isTrue);
    }
  });
}
