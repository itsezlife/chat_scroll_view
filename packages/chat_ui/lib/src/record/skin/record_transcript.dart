import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';

/// What the control shows of the words of a recording or a dictation.
///
/// | Phase | Words | Listens | Sent by a button of its own |
/// | --- | --- | --- | --- |
/// | a locked recording that is written down | all so far | yes | no |
/// | that one paused, with no take yet | all so far | no | no |
/// | its take waits | what the trim keeps; under a held handle all, the rest marked | no | yes, while there are any |
/// | a dictation | all so far | yes, not while it is paused | no, the record button does |
/// | anything else | — | — | — |
@immutable
final class RecordTranscript extends Equatable {
  /// Creates a state of the words.
  const RecordTranscript({
    required this.words,
    this.kept,
    this.isListening = false,
    this.canSend = false,
  });

  /// The words of [phase]; null where none are written down. [trimming] is the
  /// part the held handle of the trim line would keep.
  static RecordTranscript? of(
    RecordPhase phase, {
    ({RecordTrim? range})? trimming,
  }) => switch (phase) {
    RecordPhase$RecordingLocked(recording: LiveRecording(:final transcript?)) =>
      RecordTranscript(words: transcript, isListening: true),
    RecordPhase$Paused(recording: LiveRecording(:final transcript?)) =>
      RecordTranscript(words: transcript),
    RecordPhase$Preview(:final take) when take.transcript != null =>
      RecordTranscript(
        words: trimming == null ? take.keptTranscript! : take.transcript!,
        kept: trimming?.range,
        canSend: !take.transcript!
            .within(trimming == null ? take.trim : trimming.range)
            .isEmpty,
      ),
    RecordPhase$DictatingHeld(:final dictation) ||
    RecordPhase$DictatingLocked(
      :final dictation,
    ) => RecordTranscript(words: dictation.text, isListening: true),
    RecordPhase$DictationPaused(:final dictation) => RecordTranscript(
      words: dictation.text,
    ),
    _ => null,
  };

  /// The words shown.
  final SpokenText words;

  /// The part of the sound whose words stay; the others are marked. Null
  /// while none is taken away.
  final RecordTrim? kept;

  /// Whether more may come.
  final bool isListening;

  /// Whether they may be sent in place of the voice.
  final bool canSend;

  /// Whether [word] is marked: the trim takes it away. A word cut in two stays
  /// when its middle does.
  bool isMarked(SpokenWord word) {
    final kept = this.kept;
    if (kept == null) return false;
    final middle = (word.start + word.end) ~/ 2;
    return middle < kept.start || middle >= kept.end;
  }

  @override
  List<Object?> get props => [words, kept, isListening, canSend];
}
