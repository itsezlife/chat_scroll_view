import 'package:flutter/foundation.dart';

/// How a moment feels: one of a closed set of eleven figures. What each is
/// on a device is the `ChromeCueSink`'s.
enum ChromeHapticKind {
  /// A tick, as a choice moves by one.
  selection,

  /// A light tap.
  light,

  /// A medium tap: a key press.
  medium,

  /// A heavy tap.
  heavy,

  /// A soft, dull tap.
  soft,

  /// A short, hard tap.
  rigid,

  /// Something succeeded.
  success,

  /// Something needs care.
  warning,

  /// Something failed or is refused.
  error,

  /// A message arrived.
  notification,

  /// A long press was accepted.
  longPress,
}

/// A **sound slot**: a named place for a short sample. No package ships the
/// sample; the host registers a file for the slot when it binds the
/// `ChromeCueSink`, and a slot with none is silent. A host adds slots with
/// any other name.
extension type const ChromeSoundSlot._(String name) {
  /// A slot. The name must not be empty.
  const ChromeSoundSlot(this.name)
    : assert(name != '', 'a sound slot needs a name');

  /// A message was sent.
  static const ChromeSoundSlot sent = ChromeSoundSlot('sent');

  /// A message arrived in the open chat.
  static const ChromeSoundSlot received = ChromeSoundSlot('received');

  /// A notice is shown inside the app. It is a notification's sound, not a
  /// tick of the interface: a sink plays it as one, by the volume and the
  /// ringer of notifications.
  static const ChromeSoundSlot notice = ChromeSoundSlot('notice');

  /// The tone before a recording started by raising the phone.
  static const ChromeSoundSlot recordStart = ChromeSoundSlot('recordStart');

  /// The system's own click. It needs no file: the default sink plays it.
  static const ChromeSoundSlot systemClick = ChromeSoundSlot('systemClick');
}

/// A vibration of its own: waits and pulses in turn, for a device that can.
/// Where it cannot, the [ChromeHapticKind] beside it is felt instead.
@immutable
final class ChromeHapticPattern {
  /// The [steps] of a vibration, a wait first, then a pulse, and so on.
  const ChromeHapticPattern(this.steps);

  /// How long each wait and each pulse is, a wait first.
  final List<Duration> steps;

  @override
  bool operator ==(Object other) =>
      other is ChromeHapticPattern && listEquals(other.steps, steps);

  @override
  int get hashCode => Object.hashAll(steps);

  @override
  String toString() =>
      'ChromeHapticPattern(${[for (final step in steps) step.inMilliseconds]})';
}

/// What a moment gives on one platform: a haptic, a sound, both or neither,
/// and the guards on the sound. One row of a `ChromeCueTable`.
@immutable
final class ChromeCue {
  /// A cue. Everything left out is absent, and the sound unguarded.
  const ChromeCue({
    this.haptic,
    this.pattern,
    this.sound,
    this.sample,
    this.volume = 1,
    this.soundGap = Duration.zero,
    this.soundsWhileRecording = true,
  }) : assert(volume >= 0 && volume <= 1, 'a volume is 0 to 1');

  /// Nothing felt and nothing heard.
  static const ChromeCue none = ChromeCue();

  /// How it feels, or null.
  final ChromeHapticKind? haptic;

  /// The vibration [haptic] is felt as, or null for the kind's own.
  final ChromeHapticPattern? pattern;

  /// The slot whose sample it plays, or null.
  final ChromeSoundSlot? sound;

  /// The file played in place of the slot's own, or null. It is played as the
  /// slot's would be: by the same volume and ringer.
  final Uri? sample;

  /// How loud the sample is against its file, 0 to 1.
  final double volume;

  /// The least time since the moment's last sound; one sooner is dropped.
  /// The haptic is not held by it.
  final Duration soundGap;

  /// Whether the sound plays while the microphone records.
  final bool soundsWhileRecording;

  /// Whether there is nothing to play.
  bool get isNone => haptic == null && sound == null;

  /// A copy with the named fields replaced. Those that can be null are given
  /// as functions so that a null can be told from a field left alone.
  ChromeCue copyWith({
    ValueGetter<ChromeHapticKind?>? haptic,
    ValueGetter<ChromeHapticPattern?>? pattern,
    ValueGetter<ChromeSoundSlot?>? sound,
    ValueGetter<Uri?>? sample,
    double? volume,
    Duration? soundGap,
    bool? soundsWhileRecording,
  }) => ChromeCue(
    haptic: haptic == null ? this.haptic : haptic(),
    pattern: pattern == null ? this.pattern : pattern(),
    sound: sound == null ? this.sound : sound(),
    sample: sample == null ? this.sample : sample(),
    volume: volume ?? this.volume,
    soundGap: soundGap ?? this.soundGap,
    soundsWhileRecording: soundsWhileRecording ?? this.soundsWhileRecording,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChromeCue &&
          other.haptic == haptic &&
          other.pattern == pattern &&
          other.sound == sound &&
          other.sample == sample &&
          other.volume == volume &&
          other.soundGap == soundGap &&
          other.soundsWhileRecording == soundsWhileRecording;

  @override
  int get hashCode => Object.hash(
    haptic,
    pattern,
    sound,
    sample,
    volume,
    soundGap,
    soundsWhileRecording,
  );

  @override
  String toString() =>
      'ChromeCue(${haptic?.name ?? 'not felt'}, '
      '${sound?.name ?? 'silent'})';
}
