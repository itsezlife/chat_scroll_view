import 'package:chat_ui/src/record/record_live_text_policy.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';

/// What the field says while it has no words.
@immutable
sealed class RecordTranscriptNote extends Equatable {
  const RecordTranscriptNote();

  /// It listens; also while it only gets ready, since the sound is kept and
  /// heard later.
  const factory RecordTranscriptNote.listening() =
      RecordTranscriptNote$Listening;

  /// What the language needs is on its way.
  const factory RecordTranscriptNote.downloading(SpeechDownload download) =
      RecordTranscriptNote$Downloading;

  /// What [language] needs is fetched only when it is asked for.
  const factory RecordTranscriptNote.needsModel(SpokenLanguage language) =
      RecordTranscriptNote$NeedsModel;

  /// The sound is over and its last words are still written.
  const factory RecordTranscriptNote.lastWords() =
      RecordTranscriptNote$LastWords;

  /// Nothing was said.
  const factory RecordTranscriptNote.noWords() = RecordTranscriptNote$NoWords;

  /// It could not be written down.
  const factory RecordTranscriptNote.failed(SpeechFailure reason) =
      RecordTranscriptNote$Failed;

  @override
  List<Object?> get props => const [];
}

/// See [RecordTranscriptNote.listening].
final class RecordTranscriptNote$Listening extends RecordTranscriptNote {
  /// Creates the note.
  const RecordTranscriptNote$Listening();
}

/// See [RecordTranscriptNote.downloading].
final class RecordTranscriptNote$Downloading extends RecordTranscriptNote {
  /// Creates the note.
  const RecordTranscriptNote$Downloading(this.download);

  /// How far it is.
  final SpeechDownload download;

  @override
  List<Object?> get props => [download];
}

/// See [RecordTranscriptNote.needsModel].
final class RecordTranscriptNote$NeedsModel extends RecordTranscriptNote {
  /// Creates the note.
  const RecordTranscriptNote$NeedsModel(this.language);

  /// The language to ask for.
  final SpokenLanguage language;

  @override
  List<Object?> get props => [language];
}

/// See [RecordTranscriptNote.lastWords].
final class RecordTranscriptNote$LastWords extends RecordTranscriptNote {
  /// Creates the note.
  const RecordTranscriptNote$LastWords();
}

/// See [RecordTranscriptNote.noWords].
final class RecordTranscriptNote$NoWords extends RecordTranscriptNote {
  /// Creates the note.
  const RecordTranscriptNote$NoWords();
}

/// See [RecordTranscriptNote.failed].
final class RecordTranscriptNote$Failed extends RecordTranscriptNote {
  /// Creates the note.
  const RecordTranscriptNote$Failed(this.reason);

  /// Why.
  final SpeechFailure reason;

  @override
  List<Object?> get props => [reason];
}

/// What can be done over the field, in the order it stands there.
enum RecordTranscriptAction {
  /// Opens the settings of speech.
  settings,

  /// Names the language and opens the others.
  language,

  /// Fetches what the language needs.
  fetchModel,

  /// Sends the words now, in place of the voice under way.
  sendText,

  /// Takes the text back instead of waiting for its last words.
  takeBack,

  /// Goes on without the last words.
  skip,
}

/// What the control shows of the words of a recording or a dictation.
///
/// | Phase | Words | Listens | Actions |
/// | --- | --- | --- | --- |
/// | a locked recording that is written down | all so far | until the recogniser is over | settings, language, send at once |
/// | that one paused, with no take yet | all so far | no | — |
/// | its take waits | what the trim keeps; under a held handle all, the rest marked | no | settings; the button beside the words sends them |
/// | a dictation | all so far | as the recording, not while it is paused | settings, language; the record button sends |
/// | its last words are waited for | all so far | no | take back, skip |
/// | anything else | — | — | — |
///
/// Without a word there is a [note], or no field at all where the platform's
/// [RecordLiveTextPolicy] says so.
@immutable
final class RecordTranscript extends Equatable {
  /// Creates a state of the words.
  const RecordTranscript({
    required this.words,
    this.note,
    this.kept,
    this.trim,
    this.isListening = false,
    this.canSend = false,
    this.actions = const [],
    this.language,
    this.isLanguagePicked = false,
    this.languages = const [],
    this.missingModel,
    this.opensLanguagesOnHold = false,
  });

  /// What [phase] shows by [policy]; null where nothing is written down, or
  /// nothing is shown of it. [trimming] is the part the held handle of the trim
  /// line would keep. [hasSettings] is whether the host has any for speech.
  static RecordTranscript? of(
    RecordPhase phase, {
    RecordLiveTextPolicy policy = RecordLiveTextPolicy.android,
    ({RecordTrim? range})? trimming,
    bool hasSettings = false,
  }) {
    final offersSettings = hasSettings && policy.offersSettings;
    return switch (phase) {
      RecordPhase$RecordingLocked(recording: LiveRecording(:final speech?)) =>
        _live(
          speech,
          policy,
          offersSettings: offersSettings,
          sendsNow: policy.sendsWhileListening,
        ),
      RecordPhase$Paused(recording: LiveRecording(:final speech?)) => _standing(
        speech.text,
        speech,
        policy,
      ),
      RecordPhase$Preview(:final take, :final speech)
          when take.transcript != null =>
        _standing(
          trimming == null ? take.keptTranscript! : take.transcript!,
          speech,
          policy,
          kept: trimming?.range,
          trim: take.trim,
          canSend: !take.transcript!
              .within(trimming == null ? take.trim : trimming.range)
              .isEmpty,
          offersSettings: offersSettings,
        ),
      RecordPhase$DictatingHeld(:final dictation) => _live(
        dictation.speech,
        policy,
        isHeld: true,
      ),
      RecordPhase$DictatingLocked(:final dictation) => _live(
        dictation.speech,
        policy,
        offersSettings: offersSettings,
      ),
      RecordPhase$DictationPaused(:final dictation) => _standing(
        dictation.text,
        dictation.speech,
        policy,
        offersSettings: offersSettings,
      ),
      RecordPhase$Finishing(:final speech?) => RecordTranscript(
        words: speech.text,
        note: speech.text.isEmpty ? _waitingNote(speech, policy) : null,
        missingModel: _missingIn(speech),
        actions: [
          if (_missingIn(speech) != null) RecordTranscriptAction.fetchModel,
          RecordTranscriptAction.takeBack,
          RecordTranscriptAction.skip,
        ],
      ),
      _ => null,
    };
  }

  static RecordTranscript? _live(
    LiveSpeech speech,
    RecordLiveTextPolicy policy, {
    bool offersSettings = false,
    bool sendsNow = false,
    bool isHeld = false,
  }) {
    final LiveSpeech(:text, :stage, :languages) = speech;
    final note = text.isEmpty ? _liveNote(stage, policy) : null;
    if (text.isEmpty && note == null) return null;
    final picks =
        !isHeld &&
        !stage.isOver &&
        (languages.isNotEmpty || speech.language != null);
    final missing = _missingIn(speech);
    return RecordTranscript(
      words: text,
      note: note,
      isListening: !stage.isOver,
      language: speech.language,
      isLanguagePicked: speech.isLanguagePicked,
      languages: languages,
      missingModel: missing,
      opensLanguagesOnHold:
          picks &&
          languages.isNotEmpty &&
          policy.language == RecordLanguageEntry.hold,
      actions: [
        if (offersSettings) RecordTranscriptAction.settings,
        if (picks && policy.language == RecordLanguageEntry.chip)
          RecordTranscriptAction.language,
        if (missing != null && !isHeld) RecordTranscriptAction.fetchModel,
        if (sendsNow && !text.isEmpty) RecordTranscriptAction.sendText,
      ],
    );
  }

  static RecordTranscript? _standing(
    SpokenText words,
    LiveSpeech? speech,
    RecordLiveTextPolicy policy, {
    RecordTrim? kept,
    RecordTrim? trim,
    bool canSend = false,
    bool offersSettings = false,
  }) {
    final note = words.isEmpty ? _standingNote(speech, policy, trim) : null;
    if (words.isEmpty && note == null) return null;
    return RecordTranscript(
      words: words,
      note: note,
      kept: kept,
      trim: trim,
      canSend: canSend,
      actions: [if (offersSettings) RecordTranscriptAction.settings],
    );
  }

  static SpokenLanguage? _missingIn(LiveSpeech speech) =>
      switch (speech.stage) {
        LiveSpeechStage$NeedsModel(:final language) => language,
        LiveSpeechStage() => null,
      };

  static RecordTranscriptNote? _liveNote(
    LiveSpeechStage stage,
    RecordLiveTextPolicy policy,
  ) => switch (stage) {
    LiveSpeechStage$Kept() ||
    LiveSpeechStage$Loading() ||
    LiveSpeechStage$Listening() => const RecordTranscriptNote.listening(),
    LiveSpeechStage$Downloading(:final download) =>
      policy.download == RecordDownloadForm.hidden
          ? null
          : RecordTranscriptNote.downloading(download),
    LiveSpeechStage$NeedsModel(:final language) =>
      RecordTranscriptNote.needsModel(language),
    LiveSpeechStage$Done() => _endNote(null, policy),
    LiveSpeechStage$Failed(:final reason) => _endNote(reason, policy),
  };

  /// What a sound that is over says while words may still come.
  static RecordTranscriptNote _waitingNote(
    LiveSpeech speech,
    RecordLiveTextPolicy policy,
  ) => switch (speech.stage) {
    LiveSpeechStage$Downloading(:final download)
        when policy.download != RecordDownloadForm.hidden =>
      RecordTranscriptNote.downloading(download),
    LiveSpeechStage$NeedsModel(:final language) =>
      RecordTranscriptNote.needsModel(language),
    LiveSpeechStage() => const RecordTranscriptNote.lastWords(),
  };

  static RecordTranscriptNote? _standingNote(
    LiveSpeech? speech,
    RecordLiveTextPolicy policy,
    RecordTrim? trim,
  ) => switch (speech) {
    // A trim that keeps only silence: what was said is known.
    _ when trim != null => _endNote(null, policy),
    final speech? when !speech.stage.isOver => _waitingNote(speech, policy),
    LiveSpeech(stage: LiveSpeechStage$Failed(:final reason)) => _endNote(
      reason,
      policy,
    ),
    _ => _endNote(null, policy),
  };

  static RecordTranscriptNote? _endNote(
    SpeechFailure? reason,
    RecordLiveTextPolicy policy,
  ) => switch (reason) {
    null || SpeechFailure$NoSpeech() =>
      policy.tellsNoWords ? const RecordTranscriptNote.noWords() : null,
    _ => policy.tellsFailure ? RecordTranscriptNote.failed(reason) : null,
  };

  /// The words shown.
  final SpokenText words;

  /// What is said in their place; null while there are some.
  final RecordTranscriptNote? note;

  /// The part of the sound whose words stay; the others are marked. Null
  /// while none is taken away.
  final RecordTrim? kept;

  /// The part of the take that stays, whose words these are; null for all.
  final RecordTrim? trim;

  /// Whether more may come.
  final bool isListening;

  /// Whether the button beside them sends them in place of the voice.
  final bool canSend;

  /// What can be done over the field.
  final List<RecordTranscriptAction> actions;

  /// The language that was heard or picked; null while it is not sure.
  final SpokenLanguage? language;

  /// Whether [language] was picked by hand.
  final bool isLanguagePicked;

  /// The languages there are to pick, likeliest first.
  final List<SpokenLanguage> languages;

  /// The language whose model [RecordTranscriptAction.fetchModel] asks for.
  final SpokenLanguage? missingModel;

  /// Whether a hold on the field opens [languages].
  final bool opensLanguagesOnHold;

  /// The language that is ticked in the menu of them; null for the choice of
  /// none, which a menu opened by a hold does not have: there it is the one
  /// heard, or the likeliest.
  SpokenLanguage? get tickedLanguage => isLanguagePicked
      ? language
      : opensLanguagesOnHold
      ? language ?? languages.firstOrNull
      : null;

  /// Whether [word] is marked: the trim takes it away. A word cut in two stays
  /// when its middle does.
  bool isMarked(SpokenWord word) {
    final kept = this.kept;
    if (kept == null) return false;
    final middle = (word.start + word.end) ~/ 2;
    return middle < kept.start || middle >= kept.end;
  }

  @override
  List<Object?> get props => [
    words,
    note,
    kept,
    trim,
    isListening,
    canSend,
    actions,
    language,
    isLanguagePicked,
    languages,
    missingModel,
    opensLanguagesOnHold,
  ];
}
