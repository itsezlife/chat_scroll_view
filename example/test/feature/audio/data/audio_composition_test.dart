/// The app's sound as it is composed: the switches over the door, the chat's
/// moments, the arbiter over all of it.
///
/// **Seam:** `AudioComposition.compose` over fake sound hands, sample hands
/// and haptics.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatViewportCues;
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_audio.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/audio_composition.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_cues/mpx_cues.dart';
import 'package:mpx_cues/testing.dart';

void main() {
  late TeardownStack teardowns;
  late FakeKeyValueStore storage;
  late FakeSampleHands samples;
  late FakeHapticPlayer haptics;
  late FakeRaiseDetector ear;
  late List<bool> volumeAtEar;
  late Map<String, ({bool afterFirstFrame, Future<void> Function() work})>
  started;

  setUp(() {
    teardowns = TeardownStack();
    storage = FakeKeyValueStore();
    samples = FakeSampleHands();
    haptics = FakeHapticPlayer();
    ear = FakeRaiseDetector();
    volumeAtEar = [];
    started = {};
    // The rows of Android: both ticks sound there.
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    await teardowns.unwind();
  });

  AppAudio compose({
    bool ownsProcess = false,
    bool canPlay = true,
    SoundPlatform platform = SoundPlatform.android,
  }) => AudioComposition.compose(
    teardowns: teardowns,
    start: (what, work, {afterFirstFrame = false, closeWaits = false}) {
      started[what] = (afterFirstFrame: afterFirstFrame, work: work);
      return Future.value();
    },
    storage: storage,
    ports: SoundPorts(
      platform: platform,
      hands: FakeSoundHands(),
      samples: canPlay ? samples : null,
      hapticsOf: (_) => haptics,
      openEar: () => ear,
      volumeKeysAtEar: volumeAtEar.add,
    ),
    ownsProcess: ownsProcess,
  );

  Future<AppAudio> ready([
    SoundPlatform platform = SoundPlatform.android,
  ]) async {
    final audio = compose(platform: platform);
    for (final MapEntry(:value) in started.entries) {
      await value.work();
    }
    return audio;
  }

  List<String> heard() => [
    for (final voice in samples.voices)
      (voice.source as SampleSource$Asset).key.split('/').last,
  ];

  test('the switches are read at once, the samples after the first frame, '
      'and neither is waited for', () async {
    compose();

    expect(
      {
        for (final MapEntry(:key, :value) in started.entries)
          key: value.afterFirstFrame,
      },
      {'the cue switches': false, 'the cue samples': true},
    );
    expect(samples.loads, isEmpty);

    await started['the cue samples']!.work();
    expect(samples.open, hasLength(4));
  });

  test('the ear is the arbiter\'s, and is used as the switches say', () async {
    final audio = compose();
    expect(audio.ear, same(ear));
    expect(ear.used, RaiseUse.none, reason: 'nothing is read yet');
    await started['the cue switches']!.work();
    expect(ear.used, RaiseUse.none, reason: 'a raise starts nothing here');

    await audio.settings.switches.value!.raiseToSpeak.set(true);
    expect(ear.used, RaiseUse.start);
    await audio.settings.switches.value!.raiseToListen.set(false);
    expect(ear.used, RaiseUse.none);

    await teardowns.unwind();
    expect(ear.isDisposed, isTrue);
  });

  test('on iOS one switch is both', () async {
    final audio = await ready(SoundPlatform.ios);
    expect(ear.used, RaiseUse.start);
    await audio.settings.switches.value!.raiseToListen.set(false);
    expect(ear.used, RaiseUse.none);
  });

  test('at the ear the volume keys are the earpiece\'s', () async {
    final audio = await ready();
    await audio.settings.switches.value!.raiseToSpeak.set(true);
    ear
      ..enter(RaiseSurface(mayStart: () => true, onRaised: (_) {}))
      ..raise()
      ..lower();
    expect(volumeAtEar, [true, false]);
  });

  test('a notice is heard and felt', () async {
    final audio = await ready();

    audio.door.raise(ChromeMoment.noticeArrived);

    expect(heard(), ['notice.wav']);
    expect(samples.voices.single.use, SampleUse.notification);
    expect(haptics.played, [HapticKind.notification]);
  });

  test('before the switches are read nothing is heard or felt', () {
    compose().door.raise(ChromeMoment.noticeArrived);

    expect(heard(), isEmpty);
    expect(haptics.played, isEmpty);
  });

  test('with both switches off no moment is heard or felt', () async {
    final audio = await ready();
    final switches = audio.settings.switches.value;
    await switches?.sounds.set(false);
    await switches?.haptics.set(false);

    _moments.forEach(audio.door.raise);

    expect(samples.loads, isNotEmpty, reason: 'they could sound');
    expect(heard(), isEmpty);
    expect(haptics.played, isEmpty);
  });

  test('each switch leaves the other half', () async {
    final audio = await ready();
    final switches = audio.settings.switches.value;
    await switches?.sounds.set(false);
    audio.door.raise(ChromeMoment.noticeArrived);
    expect(heard(), isEmpty);
    expect(haptics.played, [HapticKind.notification]);

    await switches?.sounds.set(true);
    await switches?.haptics.set(false);
    audio.door.raise(ChromeMoment.noticeArrived);
    expect(heard(), ['notice.wav']);
    expect(haptics.played, hasLength(1));
  });

  test('while the microphone records no tick is heard', () async {
    final audio = await ready();
    audio.door.raise(ChromeMoment.messageReceived);
    expect(heard(), ['received.wav']);

    audio.arbiter.file(const SoundClaim(SoundKind.voiceRecording));
    await pumpEventQueue();
    expect(audio.arbiter.microphoneRecords, isTrue);
    audio.door.raise(ChromeMoment.messageSent);

    expect(heard(), ['received.wav']);
  });

  test('three messages confirmed at once tick once on Android, thrice on '
      'iOS', () async {
    final audio = await ready();
    for (var i = 0; i < 3; i++) {
      audio.door.raise(ChromeMoment.messageSent);
    }
    expect(heard(), ['sent.wav']);

    samples.voices.clear();
    final onIOS = await ready(SoundPlatform.ios);
    for (var i = 0; i < 3; i++) {
      onIOS.door.raise(ChromeMoment.messageSent);
    }
    expect(heard(), ['sent.wav', 'sent.wav', 'sent.wav']);
  });

  test('where nothing can play a sample haptics still are felt', () async {
    final audio = compose(canPlay: false);
    for (final MapEntry(:value) in started.entries) {
      await value.work();
    }

    audio.door.raise(ChromeMoment.noticeArrived);

    expect(haptics.played, [HapticKind.notification]);
  });

  test('the process\'s door and the viewport\'s are the app\'s until it '
      'closes; a test\'s run leaves them', () async {
    final system = ChatViewportCues.play;
    final before = ChromeCues.bound;
    compose();
    expect(ChromeCues.bound, same(before));
    expect(ChatViewportCues.play, system);

    final audio = compose(ownsProcess: true);
    expect(ChromeCues.bound, same(audio.door));
    expect(ChatViewportCues.play, isNot(system));

    await teardowns.unwind();
    expect(ChromeCues.bound, isNot(same(audio.door)));
    expect(ChatViewportCues.play, system);
    expect(samples.isDisposed, isTrue);
  });
}

const List<ChromeMoment> _moments = [
  ChromeMoment.messageSent,
  ChromeMoment.messageReceived,
  ChromeMoment.noticeArrived,
  ChromeMoment.recordStarted,
  ChromeMoment.recordLocked,
  ChromeMoment.recordSent,
  ChromeMoment.rowHeld,
  ChromeMoment.messageHeld,
];
