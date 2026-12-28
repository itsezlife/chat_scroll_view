import 'package:flutter/widgets.dart';
import 'package:message_media/src/paint/media_cell_builders.dart';

/// Builds one part of a voice row in the box of the package's own, [stock].
typedef MediaVoiceSlotBuilder =
    Widget Function(BuildContext context, MediaCellData data, Widget stock);

/// The builders a host puts in place of single parts of a voice row; the
/// package draws the parts left null.
///
/// A part keeps its place, its hits and its semantics whoever draws it. The
/// play control's picture is `MediaChromeSlots.statusControl`, as on every
/// item.
@immutable
final class MediaVoiceRowSlots {
  /// The given builders.
  const MediaVoiceRowSlots({
    this.level,
    this.control,
    this.waveform,
    this.clock,
    this.dot,
    this.onceMark,
    this.speedButton,
    this.transcriptButton,
  });

  /// What moves behind the control while the item plays.
  final MediaVoiceSlotBuilder? level;

  /// The whole control, its disc with it: for what moves it, as a recording's
  /// flight into its row does. Its picture alone is
  /// `MediaChromeSlots.statusControl`.
  final MediaVoiceSlotBuilder? control;

  /// The waveform.
  final MediaVoiceSlotBuilder? waveform;

  /// The time under it.
  final MediaVoiceSlotBuilder? clock;

  /// The mark of an item nobody heard yet.
  final MediaVoiceSlotBuilder? dot;

  /// The mark of an item heard once.
  final MediaVoiceSlotBuilder? onceMark;

  /// The speed button.
  final MediaVoiceSlotBuilder? speedButton;

  /// The transcribe button.
  final MediaVoiceSlotBuilder? transcriptButton;

  /// These slots with some builders replaced.
  MediaVoiceRowSlots copyWith({
    MediaVoiceSlotBuilder? level,
    MediaVoiceSlotBuilder? control,
    MediaVoiceSlotBuilder? waveform,
    MediaVoiceSlotBuilder? clock,
    MediaVoiceSlotBuilder? dot,
    MediaVoiceSlotBuilder? onceMark,
    MediaVoiceSlotBuilder? speedButton,
    MediaVoiceSlotBuilder? transcriptButton,
  }) => MediaVoiceRowSlots(
    level: level ?? this.level,
    control: control ?? this.control,
    waveform: waveform ?? this.waveform,
    clock: clock ?? this.clock,
    dot: dot ?? this.dot,
    onceMark: onceMark ?? this.onceMark,
    speedButton: speedButton ?? this.speedButton,
    transcriptButton: transcriptButton ?? this.transcriptButton,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaVoiceRowSlots &&
      other.level == level &&
      other.control == control &&
      other.waveform == waveform &&
      other.clock == clock &&
      other.dot == dot &&
      other.onceMark == onceMark &&
      other.speedButton == speedButton &&
      other.transcriptButton == transcriptButton;

  @override
  int get hashCode => Object.hash(
    level,
    control,
    waveform,
    clock,
    dot,
    onceMark,
    speedButton,
    transcriptButton,
  );
}
