import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// What a sound picker shows: a phase over the same facts. The default and
/// none can be chosen in every phase.
@immutable
sealed class SoundPickerState {
  const SoundPickerState({required this.chosen, this.tones = const []});

  /// The tones are being brought up to date; [tones] are those known already.
  const factory SoundPickerState.loading({
    required NoticeSound chosen,
    List<NoticeTone> tones,
  }) = SoundPickerState$Loading;

  /// The tones are all here.
  const factory SoundPickerState.ready({
    required NoticeSound chosen,
    List<NoticeTone> tones,
  }) = SoundPickerState$Ready;

  /// A file is being made a tone; another cannot be added meanwhile.
  const factory SoundPickerState.adding({
    required NoticeSound chosen,
    List<NoticeTone> tones,
  }) = SoundPickerState$Adding;

  /// The tones could not be brought up to date; `load` tries again.
  const factory SoundPickerState.failed({
    required NoticeSound chosen,
    List<NoticeTone> tones,
  }) = SoundPickerState$Failed;

  /// What is chosen now, with the volume it plays at. A chosen tone that is
  /// not among the [tones] shows as what it plays, the default.
  final NoticeSound chosen;

  /// The tones to choose from, in the catalogue's order.
  final List<NoticeTone> tones;

  /// Whether the row of [sound] is the chosen one, whatever the volume.
  bool isChosen(NoticeSound sound) =>
      sound.withVolume(null) == chosen.withVolume(null);

  /// How loud the choice plays, 0 to 1.
  double get volume => chosen.volume ?? 1;

  /// Whether the volume says anything: not where nothing sounds.
  bool get hasVolume => chosen is! NoticeSound$None;

  @override
  bool operator ==(Object other) =>
      other is SoundPickerState &&
      other.runtimeType == runtimeType &&
      other.chosen == chosen &&
      listEquals(other.tones, tones);

  @override
  int get hashCode => Object.hash(runtimeType, chosen, Object.hashAll(tones));

  String get _phase => switch (this) {
    SoundPickerState$Loading() => 'loading',
    SoundPickerState$Ready() => 'ready',
    SoundPickerState$Adding() => 'adding',
    SoundPickerState$Failed() => 'failed',
  };

  @override
  String toString() =>
      'SoundPickerState.$_phase($chosen, ${tones.length} tones)';
}

/// See [SoundPickerState.loading].
final class SoundPickerState$Loading extends SoundPickerState {
  /// The tones are being brought up to date.
  const SoundPickerState$Loading({required super.chosen, super.tones});
}

/// See [SoundPickerState.ready].
final class SoundPickerState$Ready extends SoundPickerState {
  /// The tones are all here.
  const SoundPickerState$Ready({required super.chosen, super.tones});
}

/// See [SoundPickerState.adding].
final class SoundPickerState$Adding extends SoundPickerState {
  /// A file is being made a tone.
  const SoundPickerState$Adding({required super.chosen, super.tones});
}

/// See [SoundPickerState.failed].
final class SoundPickerState$Failed extends SoundPickerState {
  /// The tones could not be brought up to date.
  const SoundPickerState$Failed({required super.chosen, super.tones});
}
