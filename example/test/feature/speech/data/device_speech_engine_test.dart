/// Speech on the device, from a run that started nothing to a recording that is
/// heard.
///
/// **Seam:** `DeviceSpeech`, as the app's own fills it, over a made-up library,
/// models in memory and a device in the test's hands.
library;

import 'package:chat_scroll_view_example/src/feature/speech/data/device_speech_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart' show ThermalStatus;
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
  late LastHeardLanguage lastHeard;

  setUp(() {
    library = FakeTinyasr(languages: ['en', 'de']);
    source = FakeSpeechModelSource();
    signals = FakeDeviceSignals();
    addTearDown(signals.dispose);
    opens = 0;
    lastHeard = LastHeardLanguage.inMemory();
  });

  DeviceSpeech$Engine make({
    bool keepsModels = true,
    LiveSpeechPolicy live = LiveSpeechPolicy.android,
  }) {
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
      models:
          ({required folder, required engineVersion, required conditions}) =>
              keepsModels
              ? SpeechModelStore(
                  storage: FakeSpeechModelStorage(),
                  source: source,
                  engineVersion: engineVersion,
                  conditions: conditions,
                )
              : null,
      folder: null,
      signals: signals,
      network: signals.network,
      memoryWarning: ChangeNotifier(),
      candidates: () => const [SpokenLanguage('en')],
      livePolicy: live,
      lastHeard: lastHeard,
      isKeyboardUp: () => false,
      codec: FakeOggOpusCodec(),
      sounds: FakeClipSounds(),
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

  test('where nothing can be kept nothing is heard', () async {
    final speech = make(keepsModels: false);
    await speech.start();
    expect(
      speech.recogniser.refusalOf(clip()),
      const SpeechFailure.unavailable(),
    );
    expect(speech.models.value, isNull);
  });

  group('who speaks now', () {
    List<Float32List> speech(int seconds) => [
      for (var block = 0; block < seconds * 50; block++)
        Float32List.fromList([
          for (var i = 0; i < 960; i++)
            if ((block * 960 + i) % 24000 < 18000)
              (i ~/ 60).isEven ? .3 : -.3
            else
              0,
        ]),
    ];

    test('is written down once the engine is known, with a model that is '
        'fetched for it', () async {
      final device = make();
      expect(device.live.value, isNull);
      await device.start();
      await pumpEventQueue();
      final listening = device.live.value!.listen(
        'chat',
        languages: const [SpokenLanguage('de')],
      )..begin();
      speech(3).forEach(listening.hear);
      await arrive();
      listening.end();
      await pumpEventQueue(times: 400);
      expect(listening.speech.value.text.text, isNotEmpty);
      expect(listening.speech.value.stage, const LiveSpeechStage.done());
    });

    test('has nothing fetched on iOS for a language only the keyboards '
        'tell', () async {
      final device = make(live: LiveSpeechPolicy.of(SoundPlatform.ios));
      await device.start();
      await pumpEventQueue();
      final listening = device.live.value!.listen(
        'chat',
        languages: const [SpokenLanguage('de')],
      )..begin();
      await pumpEventQueue();
      expect(source.reads.map((read) => read.id), isNot(contains('shared')));
      expect(
        listening.speech.value.stage,
        const LiveSpeechStage.needsModel(SpokenLanguage('de')),
      );
      listening.letGo();
    });

    test('is not written down without an engine, nor where nothing can be '
        'kept, nor after the end', () async {
      final kept = make(keepsModels: false);
      await kept.start();
      expect(kept.live.value, isNull);

      final there = make();
      await there.start();
      var told = 0;
      there.live.addListener(() {
        told++;
        expect(there.live.value, isNull);
      });
      await there.dispose();
      expect(told, 1);

      library.isAvailable = false;
      final without = make();
      await without.start();
      expect(without.live.value, isNull);
    });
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
}
