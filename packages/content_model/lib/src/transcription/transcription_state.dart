import 'package:meta/meta.dart';

/// Why an item has no transcript.
///
/// The words shown for a reason are the presentation's, in its language.
enum TranscriptionFailure {
  /// The user may not transcribe it now: the host's access says locked.
  locked,

  /// The user may not transcribe it at all: the host's access says hidden.
  hidden,

  /// It is longer than the host transcribes for this user, or than the
  /// recogniser takes.
  tooLong,

  /// The model its language needs is not on the device, and is not fetched
  /// without the user asking for it: the host shows where that is done.
  modelMissing,

  /// The model its language needs was being fetched and did not arrive.
  downloadFailed,

  /// It could not be told which language is spoken.
  languageUnknown,

  /// No model writes the language that is spoken.
  languageNotSupported,

  /// The recogniser could not be reached.
  unreachable,

  /// Too much was asked in a short time.
  tooMany,

  /// The recording is gone, or cannot be read.
  mediaMissing,

  /// Anything else.
  other,
}

/// The language a recording is in, by its tag: `en`, `pt-BR`, `uz-Cyrl`.
///
/// Two are equal when their tags differ only in case or in `_` for `-`.
@immutable
final class TranscribedLanguage {
  /// Names the language with [tag].
  const TranscribedLanguage(this.tag);

  /// The tag as it was given.
  final String tag;

  /// The language without its script, region or variant: `uz` of `uz-Cyrl`.
  TranscribedLanguage get base =>
      TranscribedLanguage(_canonical.split('-').first);

  String get _canonical => tag.replaceAll('_', '-').toLowerCase();

  @override
  bool operator ==(Object other) =>
      other is TranscribedLanguage && other._canonical == _canonical;

  @override
  int get hashCode => _canonical.hashCode;

  @override
  String toString() => 'TranscribedLanguage($tag)';
}

/// A word of a transcript and when it is said.
@immutable
final class TranscribedWord {
  /// The characters [start] to [end] of the text, said from [from] on, up to
  /// [to] where that is known.
  const TranscribedWord({
    required this.start,
    required this.end,
    required this.from,
    this.to,
  });

  /// The word's first character in the transcript.
  final int start;

  /// The character after its last.
  final int end;

  /// Where in the recording it begins.
  final Duration from;

  /// Where in the recording it ends; null where the recogniser does not tell.
  final Duration? to;

  /// The index of the word being said at [position]: the last one begun, so
  /// a word stays the current one through the pause after it; null before
  /// the first. [words] are in the order they are said.
  static int? indexAt(List<TranscribedWord> words, Duration position) {
    var low = 0;
    var high = words.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (words[middle].from <= position) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low == 0 ? null : low - 1;
  }

  @override
  bool operator ==(Object other) =>
      other is TranscribedWord &&
      other.start == start &&
      other.end == end &&
      other.from == from &&
      other.to == to;

  @override
  int get hashCode => Object.hash(start, end, from, to);

  @override
  String toString() => 'TranscribedWord($start-$end from $from)';
}

/// Where one item's transcript stands: not asked, asked, waiting for a model,
/// heard in part, done, or failed for a typed reason.
///
/// | From | To |
/// | --- | --- |
/// | [none], [TranscriptionState.failed] | [pending], or [TranscriptionState.failed] |
/// | [pending], [TranscriptionState.downloading], [TranscriptionState.partial] | each other, [TranscriptionState.done], [TranscriptionState.failed]; [none] when cancelled |
/// | [TranscriptionState.done] | stays, unless it is asked for in another language: then as from [none], and back to it when that is cancelled |
@immutable
sealed class TranscriptionState {
  /// The model it needs is being fetched: [received] of [total] bytes, for
  /// [language] once that is known.
  const factory TranscriptionState.downloading({
    required int received,
    required int total,
    TranscribedLanguage? language,
  }) = TranscriptionState$Downloading;

  /// Heard so far: [text] is the whole of it, and the next state's text
  /// replaces it, with its [words].
  const factory TranscriptionState.partial(
    String text, {
    List<TranscribedWord> words,
  }) = TranscriptionState$Partial;

  /// The whole transcript. An empty [text] means nothing was recognised.
  /// [words] are for a recogniser that knows when each word is said,
  /// [language] for one that tells what it heard.
  const factory TranscriptionState.done(
    String text, {
    List<TranscribedWord> words,
    TranscribedLanguage? language,
  }) = TranscriptionState$Done;

  /// No transcript, because of [reason], which is about [language] where it
  /// names one. It can be asked for again.
  const factory TranscriptionState.failed(
    TranscriptionFailure reason, {
    TranscribedLanguage? language,
  }) = TranscriptionState$Failed;

  const TranscriptionState._();

  /// Not asked for.
  static const TranscriptionState none = TranscriptionState$None();

  /// Asked for, nothing heard yet.
  static const TranscriptionState pending = TranscriptionState$Pending();

  /// Whether a request runs: [pending], [TranscriptionState.downloading] or
  /// [TranscriptionState.partial].
  bool get isRunning;
}

bool _sameWords(List<TranscribedWord> a, List<TranscribedWord> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var index = 0; index < a.length; index++) {
    if (a[index] != b[index]) return false;
  }
  return true;
}

/// [TranscriptionState.none].
final class TranscriptionState$None extends TranscriptionState {
  /// See [TranscriptionState.none].
  const TranscriptionState$None() : super._();

  @override
  bool get isRunning => false;

  @override
  bool operator ==(Object other) => other is TranscriptionState$None;

  @override
  int get hashCode => (TranscriptionState$None).hashCode;

  @override
  String toString() => 'TranscriptionState.none';
}

/// [TranscriptionState.pending].
final class TranscriptionState$Pending extends TranscriptionState {
  /// See [TranscriptionState.pending].
  const TranscriptionState$Pending() : super._();

  @override
  bool get isRunning => true;

  @override
  bool operator ==(Object other) => other is TranscriptionState$Pending;

  @override
  int get hashCode => (TranscriptionState$Pending).hashCode;

  @override
  String toString() => 'TranscriptionState.pending';
}

/// [TranscriptionState.downloading].
final class TranscriptionState$Downloading extends TranscriptionState {
  /// See [TranscriptionState.downloading].
  const TranscriptionState$Downloading({
    required this.received,
    required this.total,
    this.language,
  }) : super._();

  /// The bytes that are here.
  final int received;

  /// The bytes there will be.
  final int total;

  /// The language it is fetched for; null while none is known.
  final TranscribedLanguage? language;

  @override
  bool get isRunning => true;

  @override
  bool operator ==(Object other) =>
      other is TranscriptionState$Downloading &&
      other.received == received &&
      other.total == total &&
      other.language == language;

  @override
  int get hashCode =>
      Object.hash(TranscriptionState$Downloading, received, total, language);

  @override
  String toString() =>
      'TranscriptionState.downloading($received of $total, $language)';
}

/// [TranscriptionState.partial].
final class TranscriptionState$Partial extends TranscriptionState {
  /// See [TranscriptionState.partial].
  const TranscriptionState$Partial(this.text, {this.words = const []})
    : super._();

  /// Everything heard so far.
  final String text;

  /// When its words are said, in that order; empty when the recogniser does
  /// not tell. The next state may change them.
  final List<TranscribedWord> words;

  @override
  bool get isRunning => true;

  @override
  bool operator ==(Object other) =>
      other is TranscriptionState$Partial &&
      other.text == text &&
      _sameWords(other.words, words);

  @override
  int get hashCode =>
      Object.hash(TranscriptionState$Partial, text, Object.hashAll(words));

  // The words are user content: they stay out of logs.
  @override
  String toString() => 'TranscriptionState.partial(${text.length} long)';
}

/// [TranscriptionState.done].
final class TranscriptionState$Done extends TranscriptionState {
  /// See [TranscriptionState.done].
  const TranscriptionState$Done(
    this.text, {
    this.words = const [],
    this.language,
  }) : super._();

  /// The transcript; empty when nothing was recognised.
  final String text;

  /// When its words are said, in that order; empty when the recogniser does
  /// not tell.
  final List<TranscribedWord> words;

  /// The language it was heard in; null when the recogniser does not tell.
  final TranscribedLanguage? language;

  @override
  bool get isRunning => false;

  @override
  bool operator ==(Object other) =>
      other is TranscriptionState$Done &&
      other.text == text &&
      other.language == language &&
      _sameWords(other.words, words);

  @override
  int get hashCode => Object.hash(
    TranscriptionState$Done,
    text,
    language,
    Object.hashAll(words),
  );

  // The words are user content: they stay out of logs.
  @override
  String toString() => 'TranscriptionState.done(${text.length} long)';
}

/// [TranscriptionState.failed].
final class TranscriptionState$Failed extends TranscriptionState {
  /// See [TranscriptionState.failed].
  const TranscriptionState$Failed(this.reason, {this.language}) : super._();

  /// Why there is no transcript.
  final TranscriptionFailure reason;

  /// The language [reason] is about: the one without a model. Null where it
  /// is about none, or none is known.
  final TranscribedLanguage? language;

  @override
  bool get isRunning => false;

  @override
  bool operator ==(Object other) =>
      other is TranscriptionState$Failed &&
      other.reason == reason &&
      other.language == language;

  @override
  int get hashCode => Object.hash(TranscriptionState$Failed, reason, language);

  @override
  String toString() => switch (language) {
    null => 'TranscriptionState.failed(${reason.name})',
    final language => 'TranscriptionState.failed(${reason.name}, $language)',
  };
}
