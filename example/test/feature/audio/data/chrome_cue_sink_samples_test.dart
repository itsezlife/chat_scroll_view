/// The app's cue sink: what the door gives it, as samples and haptics.
///
/// **Seam:** `ChromeCueSink$Samples` over the fakes of the sample and the
/// haptic player.
library;

import 'dart:typed_data' show Endian;

import 'package:chat_scroll_view_example/src/feature/audio/data/chrome_cue_sink_samples.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/cue_samples.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_cues/mpx_cues.dart';
import 'package:mpx_cues/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSamplePlayer player;
  late FakeHapticPlayer haptics;
  late ChromeCueSink$Samples sink;
  const moment = ChromeMoment('a moment');

  setUp(() async {
    player = FakeSamplePlayer();
    haptics = FakeHapticPlayer();
    sink = ChromeCueSink$Samples(
      samples: CueSamples.app,
      player: player,
      haptics: haptics,
    );
    await sink.load();
  });

  test('plays the slot\'s sample at the cue\'s volume', () {
    sink.play(
      moment,
      const ChromeCue(sound: ChromeSoundSlot.sent, volume: 0.2),
    );

    expect(player.sounding, hasLength(1));
    final play = player.sounding.single;
    expect(play.source, const SampleSource.asset('assets/cues/sent.wav'));
    expect(play.volume, 0.2);
    expect(haptics.played, isEmpty);
  });

  test('a notice sounds as a notification, every other slot as feedback', () {
    for (final slot in CueSamples.app.of.keys) {
      sink.play(moment, ChromeCue(sound: slot));
    }

    expect(
      {for (final play in player.plays) play.source: play.use},
      {
        const SampleSource.asset('assets/cues/sent.wav'): SampleUse.feedback,
        const SampleSource.asset('assets/cues/received.wav'):
            SampleUse.feedback,
        const SampleSource.asset('assets/cues/recordStart.wav'):
            SampleUse.feedback,
        const SampleSource.asset('assets/cues/notice.wav'):
            SampleUse.notification,
      },
    );
  });

  test('a pattern is felt in place of its kind, which stands by for a device '
      'that takes none', () {
    const cue = ChromeCue(
      haptic: ChromeHapticKind.error,
      pattern: ChromeHapticPattern([
        Duration.zero,
        Duration(milliseconds: 200),
      ]),
    );
    sink.play(moment, cue);

    expect(haptics.played, isEmpty);
    expect(haptics.playedPatterns, [
      HapticPattern.alternating(const [
        Duration.zero,
        Duration(milliseconds: 200),
      ], nearest: HapticKind.error),
    ]);
  });

  test('a slot with no file is silent, and its haptic plays', () {
    sink.play(
      moment,
      const ChromeCue(
        haptic: ChromeHapticKind.success,
        sound: ChromeSoundSlot('unknown'),
      ),
    );

    expect(player.plays, isEmpty);
    expect(haptics.played, [HapticKind.success]);
  });

  group('a cue with a file of its own', () {
    final cue = ChromeCue(
      sound: ChromeSoundSlot.notice,
      volume: 0.5,
      sample: Uri.file('/tones/knock.mp3'),
    );

    test('plays it once it is read, as its slot is played', () async {
      sink.play(moment, cue);
      await pumpEventQueue();

      final play = player.plays.single;
      expect(play.source, const SampleSource.file('/tones/knock.mp3'));
      expect(play.use, SampleUse.notification);
      expect(play.volume, 0.5);
    });

    test('plays the slot\'s when it cannot be read', () async {
      player.broken.add(const SampleSource.file('/tones/knock.mp3'));
      sink.play(moment, cue);
      await pumpEventQueue();

      expect(
        player.plays.single.source,
        const SampleSource.asset('assets/cues/notice.wav'),
      );
    });

    test('plays the slot\'s when it is no file of this device', () async {
      sink.play(moment, cue.copyWith(sample: () => Uri.parse('tone:knock')));
      await pumpEventQueue();

      expect(
        player.plays.single.source,
        const SampleSource.asset('assets/cues/notice.wav'),
      );
    });
  });

  test('each haptic is the device\'s of the same name', () {
    for (final kind in ChromeHapticKind.values) {
      sink.play(moment, ChromeCue(haptic: kind));
    }

    expect(haptics.played.map((kind) => kind.name), [
      for (final kind in ChromeHapticKind.values) kind.name,
    ]);
    expect(player.plays, isEmpty);
  });

  test('the system\'s click needs no file: the system plays it', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add('${call.method} ${call.arguments}');
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    sink.play(moment, const ChromeCue(sound: ChromeSoundSlot.systemClick));

    expect(calls, ['SystemSound.play SystemSoundType.click']);
    expect(player.plays, isEmpty);
  });

  test('every sample of the app is a short sound in the bundle', () async {
    for (final source in CueSamples.app.of.values) {
      final data = await rootBundle.load((source as SampleSource$Asset).key);
      String tag(int at) => String.fromCharCodes(
        data.buffer.asUint8List(data.offsetInBytes + at, 4),
      );
      expect((tag(0), tag(8)), ('RIFF', 'WAVE'), reason: '$source');
      final perSecond = data.getUint32(28, Endian.little);
      expect(data.lengthInBytes / perSecond, lessThan(1), reason: '$source');
    }
  });

  group('the ringer (S-04)', () {
    test('on Android a tick is skipped in the silent mode only', () {
      final policy = CueSamples.policyOf(SoundPlatform.android);
      expect(
        {
          for (final mode in RingerMode.values)
            mode: policy.silences(ringer: mode, isQuiet: false),
        },
        {
          RingerMode.normal: false,
          RingerMode.vibrate: false,
          RingerMode.silent: true,
        },
      );
      expect(
        policy.silences(ringer: RingerMode.normal, isQuiet: true),
        isTrue,
        reason: 'Do Not Disturb',
      );
      expect(policy.voices, SamplePolicies.android.voices);
    });

    test('elsewhere the system or nothing silences it', () {
      for (final platform in SoundPlatform.values) {
        if (platform == SoundPlatform.android) continue;
        final policy = CueSamples.policyOf(platform);
        for (final mode in RingerMode.values) {
          expect(policy.silences(ringer: mode, isQuiet: true), isFalse);
        }
      }
    });
  });
}
