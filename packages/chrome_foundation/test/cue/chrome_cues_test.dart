/// The cue door: a moment in, its row of the table out to the sink, with
/// the guards on the sound.
///
/// **Seam:** `ChromeCues`, `ChromeCueSink`.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const ChromeCueTable _both = ChromeCueTable({
  ChromeMoment.messageSent: ChromeCue(
    haptic: ChromeHapticKind.light,
    sound: ChromeSoundSlot.sent,
    soundGap: Duration(milliseconds: 100),
    soundsWhileRecording: false,
  ),
});

void main() {
  late RecordingChromeCueSink sink;
  var now = Duration.zero;
  var recording = false;

  setUp(() {
    sink = RecordingChromeCueSink();
    now = Duration.zero;
    recording = false;
  });

  ChromeCues door(ChromeCueTable table) => ChromeCues(
    table: table,
    sink: sink,
    isRecording: () => recording,
    now: () => now,
  );

  test('a moment reaches the sink as its row; one with nothing to play '
      'does not', () {
    door(ChromeCueTable.iOS)
      ..raise(ChromeMoment.recordStarted)
      ..raise(ChromeMoment.recordLocked);
    expect(sink.moments, [ChromeMoment.recordStarted]);
    expect(sink.haptics, [ChromeHapticKind.light]);
    expect(sink.sounds, isEmpty);
  });

  group('a file and a vibration of the moment\'s own', () {
    final tone = Uri.file('/tones/knock');
    const pattern = ChromeHapticPattern([
      Duration.zero,
      Duration(milliseconds: 100),
    ]);

    test('go to the sink in the row, at a part of its volume', () {
      const row = ChromeCue(
        haptic: ChromeHapticKind.notification,
        sound: ChromeSoundSlot.notice,
        volume: 0.5,
      );
      door(
        const ChromeCueTable({ChromeMoment.noticeArrived: row}),
      ).raise(
        ChromeMoment.noticeArrived,
        sample: tone,
        volume: 0.5,
        pattern: pattern,
      );
      expect(sink.played, [
        (
          ChromeMoment.noticeArrived,
          row.copyWith(
            sample: () => tone,
            volume: 0.25,
            pattern: () => pattern,
          ),
        ),
      ]);
    });

    test('are held by the guards, and add nothing to a row without', () {
      recording = true;
      door(_both).raise(
        ChromeMoment.messageSent,
        sample: tone,
        pattern: pattern,
      );
      expect(sink.played.single.$2.sound, isNull);
      expect(sink.played.single.$2.pattern, pattern);

      door(
        const ChromeCueTable({ChromeMoment.messageSent: ChromeCue.none}),
      ).raise(ChromeMoment.messageSent, sample: tone, pattern: pattern);
      expect(sink.played, hasLength(1));
    });
  });

  group('V-45 the gap between two sounds', () {
    test('two inside it give one sound; the haptic plays both times', () {
      final cues = door(_both)..raise(ChromeMoment.messageSent);
      now = const Duration(milliseconds: 99);
      cues.raise(ChromeMoment.messageSent);
      expect(sink.sounds, [ChromeSoundSlot.sent]);
      expect(sink.haptics, [ChromeHapticKind.light, ChromeHapticKind.light]);
    });

    test('is counted from the last one heard, not from one it dropped', () {
      final cues = door(_both)..raise(ChromeMoment.messageSent);
      now = const Duration(milliseconds: 60);
      cues.raise(ChromeMoment.messageSent);
      now = const Duration(milliseconds: 100);
      cues.raise(ChromeMoment.messageSent);
      expect(sink.sounds, hasLength(2));
    });

    test('a burst of fifty is one sound per gap', () {
      final cues = door(ChromeCueTable.android);
      for (var i = 0; i < 50; i++) {
        now = Duration(milliseconds: i * 10);
        cues.raise(ChromeMoment.messageSent);
      }
      expect(sink.sounds, hasLength(5));
    });

    test('is each moment its own', () {
      door(ChromeCueTable.android)
        ..raise(ChromeMoment.messageSent)
        ..raise(ChromeMoment.messageReceived);
      expect(sink.sounds, [ChromeSoundSlot.sent, ChromeSoundSlot.received]);
    });
  });

  group('V-45 A-23 while the microphone records', () {
    test('the ticks are silent where the table says so, and are heard at '
        'once after', () {
      final cues = door(_both);
      recording = true;
      cues.raise(ChromeMoment.messageSent);
      expect(sink.sounds, isEmpty);
      expect(sink.haptics, [ChromeHapticKind.light]);
      recording = false;
      cues.raise(ChromeMoment.messageSent);
      expect(sink.sounds, [ChromeSoundSlot.sent]);
    });

    test('they sound elsewhere', () {
      recording = true;
      door(ChromeCueTable.iOS).raise(ChromeMoment.messageSent);
      expect(sink.sounds, [ChromeSoundSlot.sent]);
    });
  });

  test('a caller that wants only one half of a row gets that half, and a '
      'sound left out does not hold the next one', () {
    door(_both)
      ..raise(ChromeMoment.messageSent, sound: false)
      ..raise(ChromeMoment.messageSent, haptic: false)
      ..raise(ChromeMoment.messageSent, sound: false, haptic: false);
    expect(
      [for (final (_, cue) in sink.played) (cue.haptic, cue.sound)],
      [(ChromeHapticKind.light, null), (null, ChromeSoundSlot.sent)],
    );
  });

  group("a host's switches in front of its sink", () {
    var sounds = true;
    var haptics = true;
    setUp(() => sounds = haptics = true);

    ChromeCues gated() => ChromeCues(
      table: _both,
      sink: ChromeCueGate(
        sink,
        sounds: (moment) => sounds,
        haptics: (moment) => haptics,
      ),
      now: () => now += const Duration(seconds: 1),
    );

    test('one that is off holds its half back, and both hold all of it', () {
      final cues = gated();
      for (final (sound, haptic) in const [
        (true, true),
        (false, true),
        (true, false),
        (false, false),
      ]) {
        sounds = sound;
        haptics = haptic;
        sink.played.clear();
        cues.raise(ChromeMoment.messageSent);
        expect(sink.sounds, hasLength(sound ? 1 : 0), reason: '$sound');
        expect(sink.haptics, hasLength(haptic ? 1 : 0), reason: '$haptic');
        expect(sink.played, hasLength(sound || haptic ? 1 : 0));
      }
    });

    test('is asked by the moment', () {
      ChromeCueGate(
          sink,
          sounds: (moment) => moment != ChromeMoment.messageSent,
        )
        ..play(ChromeMoment.messageSent, _both[ChromeMoment.messageSent])
        ..play(ChromeMoment.noticeArrived, _both[ChromeMoment.messageSent]);
      expect(sink.sounds, [ChromeSoundSlot.sent]);
      expect(sink.haptics, hasLength(2));
    });
  });

  test('a sink that throws is reported, and the gesture goes on', () {
    final reported = <Object>[];
    final before = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = before);
    ChromeCues(
      table: _both,
      sink: const _BrokenSink(),
    ).raise(ChromeMoment.messageSent);
    expect(reported, [isA<StateError>()]);
  });

  test('the bound door gets every moment; unbinding brings the default '
      'back', () {
    addTearDown(ChromeCues.unbind);
    ChromeCues.bind(door(ChromeCueTable.android));
    ChromeCues.play(ChromeMoment.rowHeld);
    expect(sink.moments, [ChromeMoment.rowHeld]);
    ChromeCues.unbind();
    expect(ChromeCues.bound.sink, isA<ChromeCueSink$System>());
  });

  test('with no table given it follows the platform it runs on', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final cues = ChromeCues(sink: sink);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    cues.raise(ChromeMoment.rowHeld);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    cues.raise(ChromeMoment.rowHeld);
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    cues.raise(ChromeMoment.rowHeld);
    debugDefaultTargetPlatformOverride = null;
    expect(sink.haptics, [ChromeHapticKind.medium, ChromeHapticKind.longPress]);
  });

  group('the default sink', () {
    late List<String> calls;

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      calls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            calls.add(switch (call.arguments) {
              final String how => how,
              _ => call.method,
            });
            return null;
          });
    });

    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    test('plays each kind as the system has it', () {
      for (final (kind, call) in [
        (ChromeHapticKind.selection, 'HapticFeedbackType.selectionClick'),
        (ChromeHapticKind.light, 'HapticFeedbackType.lightImpact'),
        (ChromeHapticKind.medium, 'HapticFeedbackType.mediumImpact'),
        (ChromeHapticKind.heavy, 'HapticFeedbackType.heavyImpact'),
        (ChromeHapticKind.soft, 'HapticFeedbackType.lightImpact'),
        (ChromeHapticKind.rigid, 'HapticFeedbackType.mediumImpact'),
        (ChromeHapticKind.success, 'HapticFeedbackType.successNotification'),
        (ChromeHapticKind.warning, 'HapticFeedbackType.warningNotification'),
        (ChromeHapticKind.error, 'HapticFeedbackType.errorNotification'),
        (ChromeHapticKind.notification, 'HapticFeedback.vibrate'),
        (ChromeHapticKind.longPress, 'HapticFeedback.vibrate'),
      ]) {
        calls.clear();
        const ChromeCueSink.system().play(
          ChromeMoment.rowHeld,
          ChromeCue(haptic: kind),
        );
        expect(calls, [call], reason: kind.name);
      }
    });

    test('an empty sound slot is silent and the haptic still plays', () {
      ChromeCues(table: _both).raise(ChromeMoment.messageSent);
      expect(calls, ['HapticFeedbackType.lightImpact']);
    });

    test("the system's own click is the one slot it can fill", () {
      ChromeCues(table: ChromeCueTable.iOS).raise(ChromeMoment.textHeld);
      expect(calls, [
        'HapticFeedbackType.heavyImpact',
        'SystemSoundType.click',
      ]);
    });
  });

  ChromeCueSinkContract.run('the default sink', ChromeCueSink.system);
  ChromeCueSinkContract.run('the recording fake', RecordingChromeCueSink.new);
  ChromeCueSinkContract.run(
    'switches in front of a sink',
    () => const ChromeCueGate(ChromeCueSink.system()),
  );
}

final class _BrokenSink implements ChromeCueSink {
  const _BrokenSink();

  @override
  void play(ChromeMoment moment, ChromeCue cue) => throw StateError('broken');
}
