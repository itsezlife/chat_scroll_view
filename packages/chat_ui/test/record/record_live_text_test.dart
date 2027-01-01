/// What the field of a recording that is written down says and offers, state
/// by state on each platform.
///
/// **Seam:** the presets of `RecordLiveTextPolicy` over the session's phases.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

const _english = SpokenLanguage('en');
const _german = SpokenLanguage('de');
const _words = SpokenText([
  SpokenWord('one', start: Duration.zero, end: Duration(seconds: 1)),
]);
const _download = SpeechDownload(received: 1500000, total: 3000000);

const _settings = RecordTranscriptAction.settings;
const _language = RecordTranscriptAction.language;
const _fetch = RecordTranscriptAction.fetchModel;
const _send = RecordTranscriptAction.sendText;
const _back = RecordTranscriptAction.takeBack;
const _skip = RecordTranscriptAction.skip;

const _listening = RecordTranscriptNote.listening();
const _arrives = RecordTranscriptNote.downloading(_download);
const _missing = RecordTranscriptNote.needsModel(_german);
const _noWords = RecordTranscriptNote.noWords();
const _last = RecordTranscriptNote.lastWords();
const _broke = SpeechFailure.languageUnknown();
const _failed = RecordTranscriptNote.failed(_broke);

LiveSpeech _speech(
  LiveSpeechStage stage, {
  SpokenText text = const SpokenText(),
}) =>
    LiveSpeech(text: text, stage: stage, languages: const [_english, _german]);

RecordPhase _locked(LiveSpeech speech) => RecordPhase.recordingLocked(
  LiveRecording(ownerKey: 'chat', kind: RecordKind.voice, speech: speech),
);

RecordPhase _waits(LiveSpeech speech) => RecordPhase.preview(
  ownerKey: 'chat',
  take: RecordedTake(
    kind: RecordKind.voice,
    path: '/take',
    duration: const Duration(seconds: 4),
    transcript: speech.text,
  ),
  speech: speech,
);

RecordPhase _ends(LiveSpeech speech) => RecordPhase.finishing(
  ownerKey: 'chat',
  kind: RecordKind.voice,
  speech: speech,
);

typedef _Shown = (RecordTranscriptNote?, List<RecordTranscriptAction>);

/// The field is not there.
const _Shown? _hidden = null;

void main() {
  const kept = LiveSpeechStage.kept();
  const downloading = LiveSpeechStage.downloading(_download);
  const needsModel = LiveSpeechStage.needsModel(_german);
  const loading = LiveSpeechStage.loading();
  const listening = LiveSpeechStage.listening();
  const done = LiveSpeechStage.done();
  const failed = LiveSpeechStage.failed(_broke);
  const silent = LiveSpeechStage.failed(SpeechFailure.noSpeech());

  const chips = [_settings, _language];
  const both = (_listening, chips);
  const bare = (_listening, <RecordTranscriptAction>[]);
  final table = <(String, RecordPhase, _Shown?, _Shown?, _Shown?, _Shown?)>[
    // what, the phase, android, ios, desktop, web
    ('kept', _locked(_speech(kept)), both, bare, both, both),
    ('loading', _locked(_speech(loading)), both, bare, both, both),
    ('nothing said yet', _locked(_speech(listening)), both, bare, both, both),
    (
      'a model arrives',
      _locked(_speech(downloading)),
      (_arrives, chips),
      (_arrives, []),
      _hidden,
      (_arrives, chips),
    ),
    (
      'a model waits to be asked for',
      _locked(_speech(needsModel)),
      (_missing, _chipsAnd(_fetch)),
      (_missing, [_fetch]),
      (_missing, _chipsAnd(_fetch)),
      (_missing, _chipsAnd(_fetch)),
    ),
    (
      'words',
      _locked(_speech(listening, text: _words)),
      (null, _chipsAnd(_send)),
      (null, [_send]),
      (null, _chipsAnd(_send)),
      (null, _chipsAnd(_send)),
    ),
    (
      'failed before a word',
      _locked(_speech(failed)),
      (_failed, [_settings]),
      _hidden,
      _hidden,
      _hidden,
    ),
    (
      'failed after words',
      _locked(_speech(failed, text: _words)),
      (null, [_settings, _send]),
      (null, [_send]),
      (null, [_settings, _send]),
      (null, [_settings, _send]),
    ),
    (
      'over without a word',
      _locked(_speech(done)),
      (_noWords, [_settings]),
      _hidden,
      (_noWords, [_settings]),
      (_noWords, [_settings]),
    ),
    (
      'heard no speech',
      _locked(_speech(silent)),
      (_noWords, [_settings]),
      _hidden,
      (_noWords, [_settings]),
      (_noWords, [_settings]),
    ),
    (
      'a take waits with words',
      _waits(_speech(done, text: _words)),
      (null, [_settings]),
      (null, []),
      (null, [_settings]),
      (null, [_settings]),
    ),
    (
      'a take waits without any',
      _waits(_speech(done)),
      (_noWords, [_settings]),
      _hidden,
      (_noWords, [_settings]),
      (_noWords, [_settings]),
    ),
    (
      'a take waits and its words still come',
      _waits(_speech(listening)),
      (_last, [_settings]),
      (_last, []),
      (_last, [_settings]),
      (_last, [_settings]),
    ),
    (
      'a take waits for a model',
      _waits(_speech(downloading)),
      (_arrives, [_settings]),
      (_arrives, []),
      (_last, [_settings]),
      (_arrives, [_settings]),
    ),
    (
      'the last words of a text',
      _ends(_speech(listening)),
      (_last, [_back, _skip]),
      (_last, [_back, _skip]),
      (_last, [_back, _skip]),
      (_last, [_back, _skip]),
    ),
    (
      'the last words after others',
      _ends(_speech(listening, text: _words)),
      (null, [_back, _skip]),
      (null, [_back, _skip]),
      (null, [_back, _skip]),
      (null, [_back, _skip]),
    ),
    (
      'a text waits for a model nobody asked for',
      _ends(_speech(needsModel)),
      (_missing, [_fetch, _back, _skip]),
      (_missing, [_fetch, _back, _skip]),
      (_missing, [_fetch, _back, _skip]),
      (_missing, [_fetch, _back, _skip]),
    ),
  ];

  for (final (what, phase, android, ios, desktop, web) in table) {
    for (final (platform, expected) in [
      (SoundPlatform.android, android),
      (SoundPlatform.ios, ios),
      (SoundPlatform.desktop, desktop),
      (SoundPlatform.web, web),
    ]) {
      test('${platform.name}: $what', () {
        final shown = RecordTranscript.of(
          phase,
          policy: RecordLiveTextPolicy.of(platform),
          hasSettings: true,
        );
        expect(
          shown == null ? null : (shown.note, shown.actions.join(',')),
          expected == null ? null : (expected.$1, expected.$2.join(',')),
        );
      });
    }
  }

  // Android, iOS, desktop, web.
  for (final (platform, locks, keeps) in [
    (SoundPlatform.android, false, true),
    (SoundPlatform.ios, true, true),
    (SoundPlatform.desktop, false, false),
    (SoundPlatform.web, false, true),
  ]) {
    test('${platform.name}: a voice is written down from its lock, a forbidden '
        'one is dictated, and no slide dictates', () {
      final speech = RecordSpeechPolicy.of(platform);
      expect(speech.transcribesVoice, isTrue);
      expect(speech.slides, isFalse);
      expect(speech.holdsInsteadOfVoice, isTrue);
      expect(speech.locksDictation, locks);
      expect(speech.keepsText, keeps, reason: 'into the field');
      final held = RecordPhase.recordingHeld(
        LiveRecording(
          ownerKey: 'chat',
          kind: RecordKind.voice,
          speech: _speech(kept, text: _words),
        ),
      );
      final policy = ChatRecordPolicy.of(platform).liveText;
      expect(policy, RecordLiveTextPolicy.of(platform));
      expect(RecordTranscript.of(held, policy: policy), isNull);
    });
  }

  test('the host without settings for speech is offered none', () {
    final shown = RecordTranscript.of(_locked(_speech(listening)))!;
    expect(shown.actions, [_language]);
  });

  test('a language that is the only one is named and opens nothing', () {
    final shown = RecordTranscript.of(
      _locked(const LiveSpeech(stage: listening, language: _english)),
    )!;
    expect(shown.actions, [_language]);
    expect(shown.language, _english);
    expect(shown.languages, isEmpty);
  });

  test('what is ticked: with a chip the choice of none until one is picked, '
      'with a hold the picked, the heard, the likeliest', () {
    SpokenLanguage? ticked(
      RecordLiveTextPolicy policy, {
      SpokenLanguage? language,
      bool isPicked = false,
    }) => RecordTranscript.of(
      _locked(
        _speech(
          listening,
        ).copyWith(language: () => language, isLanguagePicked: isPicked),
      ),
      policy: policy,
    )!.tickedLanguage;
    const chip = RecordLiveTextPolicy.android;
    const hold = RecordLiveTextPolicy.ios;
    expect(ticked(chip), isNull);
    expect(ticked(chip, language: _german), isNull);
    expect(ticked(chip, language: _german, isPicked: true), _german);
    expect(ticked(hold), _english);
    expect(ticked(hold, language: _german), _german);
    expect(ticked(hold, language: _german, isPicked: true), _german);
  });

  test('a dictation that is held has no actions: the finger is down', () {
    final shown = RecordTranscript.of(
      RecordPhase.dictatingHeld(
        LiveDictation(ownerKey: 'chat', speech: _speech(listening)),
      ),
      hasSettings: true,
    )!;
    expect(shown.actions, isEmpty);
    expect(shown.isListening, isTrue);
  });

  test('a policy of the host changes one answer', () {
    final shown = RecordTranscript.of(
      _locked(_speech(listening, text: _words)),
      policy: RecordLiveTextPolicy.android.copyWith(
        sendsWhileListening: false,
        language: RecordLanguageEntry.hold,
      ),
    )!;
    expect(shown.actions, isEmpty);
    expect(shown.opensLanguagesOnHold, isTrue);
  });
}

List<RecordTranscriptAction> _chipsAnd(RecordTranscriptAction last) => [
  _settings,
  _language,
  last,
];
