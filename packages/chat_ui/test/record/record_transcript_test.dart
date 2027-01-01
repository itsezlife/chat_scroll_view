/// R-69, R-70: which words the control shows, phase by phase.
///
/// **Seam:** `RecordTranscript.of` over the session's phases.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

const _words = SpokenText([
  SpokenWord('one', start: Duration.zero, end: Duration(seconds: 1)),
  SpokenWord(' two', start: Duration(seconds: 1), end: Duration(seconds: 2)),
  SpokenWord(' three', start: Duration(seconds: 2), end: Duration(seconds: 3)),
]);
const _range = RecordTrim(Duration(seconds: 1), Duration(seconds: 3));
const _nothing = RecordTrim(Duration(seconds: 3), Duration(seconds: 4));

LiveRecording _live({SpokenText? transcript = _words}) => LiveRecording(
  ownerKey: 'chat',
  kind: RecordKind.voice,
  speech: transcript == null ? null : LiveSpeech(text: transcript),
);

RecordPhase _waits({RecordTrim? trim, SpokenText? transcript = _words}) =>
    RecordPhase.preview(
      ownerKey: 'chat',
      take: RecordedTake(
        kind: RecordKind.voice,
        path: '/take',
        duration: const Duration(seconds: 4),
        trim: trim,
        transcript: transcript,
      ),
    );

void main() {
  const dictation = LiveDictation(
    ownerKey: 'chat',
    speech: LiveSpeech(text: _words),
  );
  for (final (name, phase, trimming, expected)
      in <(String, RecordPhase, ({RecordTrim? range})?, RecordTranscript?)>[
        ('idle', const RecordPhase.idle(), null, null),
        ('held', RecordPhase.recordingHeld(_live()), null, null),
        (
          'locked',
          RecordPhase.recordingLocked(_live()),
          null,
          const RecordTranscript(
            words: _words,
            isListening: true,
            actions: [RecordTranscriptAction.sendText],
          ),
        ),
        (
          'locked, nothing heard yet',
          RecordPhase.recordingLocked(_live(transcript: const SpokenText())),
          null,
          const RecordTranscript(
            words: SpokenText(),
            note: RecordTranscriptNote.listening(),
            isListening: true,
          ),
        ),
        (
          'locked, not written down',
          RecordPhase.recordingLocked(_live(transcript: null)),
          null,
          null,
        ),
        (
          'paused',
          RecordPhase.paused(_live()),
          null,
          const RecordTranscript(words: _words),
        ),
        (
          'a take waits',
          _waits(),
          null,
          const RecordTranscript(words: _words, canSend: true),
        ),
        (
          'a cut take waits',
          _waits(trim: _range),
          null,
          RecordTranscript(
            words: _words.within(_range),
            trim: _range,
            canSend: true,
          ),
        ),
        (
          'a handle is held',
          _waits(),
          (range: _range),
          const RecordTranscript(words: _words, kept: _range, canSend: true),
        ),
        (
          'a handle is held back at the end',
          _waits(trim: _range),
          (range: null),
          const RecordTranscript(words: _words, trim: _range, canSend: true),
        ),
        (
          'only silence is kept',
          _waits(trim: _nothing),
          null,
          const RecordTranscript(
            words: SpokenText(),
            note: RecordTranscriptNote.noWords(),
            trim: _nothing,
          ),
        ),
        (
          'a take that was not written down',
          _waits(transcript: null),
          null,
          null,
        ),
        (
          'dictating',
          const RecordPhase.dictatingHeld(dictation),
          null,
          const RecordTranscript(words: _words, isListening: true),
        ),
        (
          'dictating, locked',
          const RecordPhase.dictatingLocked(dictation),
          null,
          const RecordTranscript(words: _words, isListening: true),
        ),
        (
          'a paused dictation',
          const RecordPhase.dictationPaused(dictation),
          null,
          const RecordTranscript(words: _words),
        ),
      ]) {
    test(
      name,
      () => expect(RecordTranscript.of(phase, trimming: trimming), expected),
    );
  }

  test('the words outside a held handle are marked', () {
    const transcript = RecordTranscript(words: _words, kept: _range);
    expect(_words.words.map(transcript.isMarked), [true, false, false]);
  });
}
