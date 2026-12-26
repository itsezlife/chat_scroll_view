import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// What a sound picker asks the host's sample player to do.
@immutable
sealed class SoundPreview {
  const SoundPreview();

  /// Play [sound].
  const factory SoundPreview.play(PlayableNoticeSound sound) =
      SoundPreview$Play;

  /// End what the last [SoundPreview.play] started, if it still sounds.
  const factory SoundPreview.stop() = SoundPreview$Stop;
}

/// See [SoundPreview.play].
final class SoundPreview$Play extends SoundPreview {
  /// Play [sound].
  const SoundPreview$Play(this.sound);

  /// What to play.
  final PlayableNoticeSound sound;

  /// The mark of a sound the user asked to hear: the device's ringer and
  /// quiet mode do not silence it.
  bool get isAskedFor => true;

  @override
  bool operator ==(Object other) =>
      other is SoundPreview$Play && other.sound == sound;

  @override
  int get hashCode => Object.hash(SoundPreview$Play, sound);

  @override
  String toString() => 'SoundPreview.play($sound)';
}

/// See [SoundPreview.stop].
final class SoundPreview$Stop extends SoundPreview {
  /// End the preview.
  const SoundPreview$Stop();

  @override
  bool operator ==(Object other) => other is SoundPreview$Stop;

  @override
  int get hashCode => (SoundPreview$Stop).hashCode;

  @override
  String toString() => 'SoundPreview.stop';
}

/// What a sound picker tells the user once, in words the skin takes from its
/// strings.
@immutable
sealed class SoundPickerNotice {
  const SoundPickerNotice();

  /// The file cannot be a tone, for [reason]; [rules] have the limits to
  /// name.
  const factory SoundPickerNotice.refused(ToneRefusal reason, ToneRules rules) =
      SoundPickerNotice$Refused;

  /// The file could not be made a tone now.
  const factory SoundPickerNotice.addFailed() = SoundPickerNotice$AddFailed;

  /// The tone could not be deleted now.
  const factory SoundPickerNotice.removeFailed() =
      SoundPickerNotice$RemoveFailed;
}

/// See [SoundPickerNotice.refused].
final class SoundPickerNotice$Refused extends SoundPickerNotice {
  /// The file cannot be a tone, for [reason].
  const SoundPickerNotice$Refused(this.reason, this.rules);

  /// Why.
  final ToneRefusal reason;

  /// What a file must be.
  final ToneRules rules;

  @override
  bool operator ==(Object other) =>
      other is SoundPickerNotice$Refused &&
      other.reason == reason &&
      other.rules == rules;

  @override
  int get hashCode => Object.hash(reason, rules);

  @override
  String toString() => 'SoundPickerNotice.refused(${reason.name})';
}

/// See [SoundPickerNotice.addFailed].
final class SoundPickerNotice$AddFailed extends SoundPickerNotice {
  /// The file could not be made a tone now.
  const SoundPickerNotice$AddFailed();

  @override
  bool operator ==(Object other) => other is SoundPickerNotice$AddFailed;

  @override
  int get hashCode => (SoundPickerNotice$AddFailed).hashCode;

  @override
  String toString() => 'SoundPickerNotice.addFailed';
}

/// See [SoundPickerNotice.removeFailed].
final class SoundPickerNotice$RemoveFailed extends SoundPickerNotice {
  /// The tone could not be deleted now.
  const SoundPickerNotice$RemoveFailed();

  @override
  bool operator ==(Object other) => other is SoundPickerNotice$RemoveFailed;

  @override
  int get hashCode => (SoundPickerNotice$RemoveFailed).hashCode;

  @override
  String toString() => 'SoundPickerNotice.removeFailed';
}
