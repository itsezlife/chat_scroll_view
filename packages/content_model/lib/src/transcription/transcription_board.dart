import 'package:content_model/src/transcription/transcription.dart';
import 'package:content_model/src/transcription/transcription_state.dart';
import 'package:listen/listen.dart';

/// The states of a [Transcription]'s items and who may have them, for an
/// implementation of it: keeps the rules of the seam, so each host does not
/// write them again.
///
/// | Call | none, failed | pending, downloading, partial | done |
/// | --- | --- | --- | --- |
/// | [start] | pending, answers a run | nothing, null | nothing, null; in another language as from none |
/// | [refuse] | failed | nothing | nothing; of another language failed |
/// | [cancel] | nothing | none | nothing |
/// | [TranscriptionRun.wait] | — | pending; partial stays | — |
/// | [TranscriptionRun.download] | — | downloading | — |
/// | [TranscriptionRun.hear] | — | partial, or done when final | — |
/// | [TranscriptionRun.fail] | — | failed | — |
///
/// A transcript that is done and is asked for in another language is not
/// lost before the new one is there: it is back after a [cancel], and, once
/// the new one failed, with the next [start] or [refuse] that names none.
///
/// A run that was cancelled or has ended changes nothing more, so a late
/// answer of the recogniser needs no check.
final class TranscriptionBoard {
  final Map<TranscribedItem, ValueNotifier<TranscriptionState>> _$states = {};
  final Map<TranscribedItem, ValueNotifier<TranscriptionAccess>> _$access = {};
  final Map<TranscribedItem, TranscriptionRun> _$runs = {};
  // What was done before the item was asked for in another language.
  final Map<TranscribedItem, TranscriptionState$Done> _$before = {};

  /// The state of [item], to watch.
  WatchedTranscriptionState stateOf(TranscribedItem item) => _of(item);

  /// Whether [item] may be transcribed, to watch: as [now] says the first time
  /// it is asked for, and then as [readAccess] finds it.
  WatchedTranscriptionAccess accessTo(
    TranscribedItem item,
    TranscriptionAccess Function() now,
  ) => _$access.putIfAbsent(item, () => ValueNotifier(now()));

  /// The host's rules changed: [now] says what each item asked for has. One it
  /// has no answer for keeps what it had.
  void readAccess(TranscriptionAccess? Function(TranscribedItem item) now) {
    for (final MapEntry(key: item, value: access)
        in _$access.entries.toList()) {
      if (now(item) case final now?) access.value = now;
    }
  }

  /// Puts a transcript the host kept: [item] is done with [text], heard in
  /// [language] where that was kept too.
  void restore(
    TranscribedItem item,
    String text, {
    List<TranscribedWord> words = const [],
    TranscribedLanguage? language,
  }) {
    _$runs.remove(item);
    _$before.remove(item);
    _of(item).value = TranscriptionState.done(
      text,
      words: words,
      language: language,
    );
  }

  /// Begins a request for [item], in [language] when one is asked for, and
  /// answers its run; null when nothing is to be asked of the recogniser: one
  /// runs, or the transcript is there.
  TranscriptionRun? start(
    TranscribedItem item, {
    TranscribedLanguage? language,
  }) {
    if (_isSettled(item, language) || _isBack(item, language)) return null;
    _putAside(item);
    _of(item).value = TranscriptionState.pending;
    return _$runs[item] = TranscriptionRun._(this, item);
  }

  /// Fails [item] for [reason] without a request. [asked] is the language it
  /// was asked for in, [language] the one the reason is about.
  void refuse(
    TranscribedItem item,
    TranscriptionFailure reason, {
    TranscribedLanguage? asked,
    TranscribedLanguage? language,
  }) {
    if (_isSettled(item, asked) || _isBack(item, asked)) return;
    _putAside(item);
    _of(item).value = TranscriptionState.failed(reason, language: language);
  }

  /// Drops the run of [item]; whether there was one, so the caller stops its
  /// recogniser.
  bool cancel(TranscribedItem item) {
    if (_$runs.remove(item) == null) return false;
    _of(item).value = _$before.remove(item) ?? TranscriptionState.none;
    return true;
  }

  /// Drops every run, state and access.
  void dispose() {
    _$runs.clear();
    _$before.clear();
    for (final state in _$states.values) {
      state.dispose();
    }
    _$states.clear();
    for (final access in _$access.values) {
      access.dispose();
    }
    _$access.clear();
  }

  bool _isSettled(TranscribedItem item, TranscribedLanguage? asked) =>
      _$runs.containsKey(item) ||
      switch (_of(item).value) {
        TranscriptionState$Done(:final language) =>
          asked == null || asked == language,
        _ => false,
      };

  // Whether asking with no language brought back what was done before.
  bool _isBack(TranscribedItem item, TranscribedLanguage? asked) {
    final before = asked == null ? _$before.remove(item) : null;
    if (before == null) return false;
    _of(item).value = before;
    return true;
  }

  void _putAside(TranscribedItem item) {
    if (_of(item).value case final TranscriptionState$Done done) {
      _$before[item] = done;
    }
  }

  ValueNotifier<TranscriptionState> _of(TranscribedItem item) =>
      _$states.putIfAbsent(item, () => ValueNotifier(TranscriptionState.none));

  void _move(TranscriptionRun run, TranscriptionState next) {
    if (!identical(_$runs[run.item], run)) return;
    if (!next.isRunning) _$runs.remove(run.item);
    if (next is TranscriptionState$Done) _$before.remove(run.item);
    _of(run.item).value = next;
  }

  void _wait(TranscriptionRun run) {
    if (_of(run.item).value is TranscriptionState$Partial) return;
    _move(run, TranscriptionState.pending);
  }
}

/// One request of a [TranscriptionBoard], for the recogniser's answers.
final class TranscriptionRun {
  TranscriptionRun._(this._board, this.item);

  final TranscriptionBoard _board;

  /// The item transcribed.
  final TranscribedItem item;

  /// It waits for its turn, or has heard nothing yet. A text that is shown
  /// already stays until another replaces it: a recogniser that gave way to
  /// something more urgent begins anew.
  void wait() => _board._wait(this);

  /// The model it needs is being fetched: [received] of [total] bytes, for
  /// [language] once that is known.
  void download({
    required int received,
    required int total,
    TranscribedLanguage? language,
  }) => _board._move(
    this,
    TranscriptionState.downloading(
      received: received,
      total: total,
      language: language,
    ),
  );

  /// Heard [text], the whole of it so far, which replaces what was heard
  /// before, with its [words] where the recogniser knows when each is said.
  /// [isFinal] ends the run with it, heard in [language].
  void hear(
    String text, {
    bool isFinal = false,
    List<TranscribedWord> words = const [],
    TranscribedLanguage? language,
  }) => _board._move(
    this,
    isFinal
        ? TranscriptionState.done(text, words: words, language: language)
        : TranscriptionState.partial(text, words: words),
  );

  /// Ends the run for [reason], which is about [language] where it names one.
  void fail(TranscriptionFailure reason, {TranscribedLanguage? language}) =>
      _board._move(this, TranscriptionState.failed(reason, language: language));
}
