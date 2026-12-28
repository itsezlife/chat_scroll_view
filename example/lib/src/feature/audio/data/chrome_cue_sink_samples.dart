import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/audio/model/cue_samples.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:mpx_cues/mpx_cues.dart';

/// The cue door's sink over the app's samples and the device's haptics.
///
/// It plays what it is given: who may sound is the arbiter's to say behind
/// [player], and the user's switches stand in front of it.
final class ChromeCueSink$Samples implements ChromeCueSink {
  /// A sink playing [samples] with [player], and haptics with [haptics].
  const ChromeCueSink$Samples({
    required this.samples,
    required this.player,
    required this.haptics,
  });

  /// The sample of each slot.
  final CueSamples samples;

  /// What makes them sound; null where nothing can, and only haptics play.
  final SamplePlayer? player;

  /// What is felt.
  final HapticPlayer haptics;

  /// Reads every sample, so that the first cue sounds at once.
  Future<void> load() => switch (player) {
    final player? => samples.of.values.map(player.load).wait,
    null => Future.value(),
  };

  @override
  void play(ChromeMoment moment, ChromeCue cue) {
    if (cue.haptic case final kind?) {
      final felt = _hapticOf(kind);
      switch (cue.pattern) {
        case ChromeHapticPattern(:final steps):
          haptics.playPattern(HapticPattern.alternating(steps, nearest: felt));
        case null:
          haptics.play(felt);
      }
    }
    switch (cue.sound) {
      case null:
        break;
      // The system's own: it has no file to play.
      case ChromeSoundSlot.systemClick:
        const ChromeCueSink.system().play(
          moment,
          const ChromeCue(sound: ChromeSoundSlot.systemClick),
        );
      case final slot:
        if (cue.sample case final file? when file.isScheme('file')) {
          unawaited(_playFile(SampleSource.file(file.toFilePath()), slot, cue));
        } else {
          _playSlot(slot, cue);
        }
    }
  }

  void _playSlot(ChromeSoundSlot slot, ChromeCue cue) {
    if (samples.of[slot] case final source?) {
      player?.play(source, volume: cue.volume, use: samples.useOf(slot));
    }
  }

  // A sample sounds only once it is read; one that cannot be gives way to
  // the slot's own.
  Future<void> _playFile(
    SampleSource source,
    ChromeSoundSlot slot,
    ChromeCue cue,
  ) async {
    final player = this.player;
    if (player == null) return;
    await player.load(source);
    if (!player.isLoaded(source)) return _playSlot(slot, cue);
    player.play(source, volume: cue.volume, use: samples.useOf(slot));
  }

  static HapticKind _hapticOf(ChromeHapticKind kind) => switch (kind) {
    ChromeHapticKind.selection => HapticKind.selection,
    ChromeHapticKind.light => HapticKind.light,
    ChromeHapticKind.medium => HapticKind.medium,
    ChromeHapticKind.heavy => HapticKind.heavy,
    ChromeHapticKind.soft => HapticKind.soft,
    ChromeHapticKind.rigid => HapticKind.rigid,
    ChromeHapticKind.success => HapticKind.success,
    ChromeHapticKind.warning => HapticKind.warning,
    ChromeHapticKind.error => HapticKind.error,
    ChromeHapticKind.notification => HapticKind.notification,
    ChromeHapticKind.longPress => HapticKind.longPress,
  };
}
