import 'package:content_model/src/transcription/transcription.dart';
import 'package:content_model/src/transcription/transcription_state.dart';
import 'package:listen/listen.dart';

/// The states of a [Transcription]'s items, for an implementation of it:
/// keeps the rules of the seam, so each host does not write them again.
///
/// | Call | none, failed | pending, partial | done |
/// | --- | --- | --- | --- |
/// | [start] | pending, answers a run | nothing, null | nothing, null |
/// | [refuse] | failed | nothing | nothing |
/// | [cancel] | nothing | none | nothing |
/// | [TranscriptionRun.hear] | — | partial, or done when final | — |
/// | [TranscriptionRun.fail] | — | failed | — |
///
/// A run that was cancelled or has ended changes nothing more, so a late
/// answer of the recogniser needs no check.
final class TranscriptionBoard {
  final Map<TranscribedItem, ValueNotifier<TranscriptionState>> _$states = {};
  final Map<TranscribedItem, TranscriptionRun> _$runs = {};

  /// The state of [item], to watch.
  ValueListenable<TranscriptionState> stateOf(TranscribedItem item) =>
      _of(item);

  /// Puts a transcript the host kept: [item] is done with [text].
  void restore(
    TranscribedItem item,
    String text, {
    List<TranscribedWord> words = const [],
  }) {
    _$runs.remove(item);
    _of(item).value = TranscriptionState.done(text, words: words);
  }

  /// Begins a request for [item] and answers its run, or null when one runs
  /// or the transcript is done.
  TranscriptionRun? start(TranscribedItem item) {
    if (_isSettled(item)) return null;
    _of(item).value = TranscriptionState.pending;
    return _$runs[item] = TranscriptionRun._(this, item);
  }

  /// Fails [item] for [reason] without a request.
  void refuse(TranscribedItem item, TranscriptionFailure reason) {
    if (_isSettled(item)) return;
    _of(item).value = TranscriptionState.failed(reason);
  }

  /// Drops the run of [item]; whether there was one, so the caller stops its
  /// recogniser.
  bool cancel(TranscribedItem item) {
    if (_$runs.remove(item) == null) return false;
    _of(item).value = TranscriptionState.none;
    return true;
  }

  /// Drops every run and state.
  void dispose() {
    _$runs.clear();
    for (final state in _$states.values) {
      state.dispose();
    }
    _$states.clear();
  }

  bool _isSettled(TranscribedItem item) =>
      _$runs.containsKey(item) || _of(item).value is TranscriptionState$Done;

  ValueNotifier<TranscriptionState> _of(TranscribedItem item) =>
      _$states.putIfAbsent(item, () => ValueNotifier(TranscriptionState.none));

  void _move(TranscriptionRun run, TranscriptionState next) {
    if (!identical(_$runs[run.item], run)) return;
    if (!next.isRunning) _$runs.remove(run.item);
    _of(run.item).value = next;
  }
}

/// One request of a [TranscriptionBoard], for the recogniser's answers.
final class TranscriptionRun {
  TranscriptionRun._(this._board, this.item);

  final TranscriptionBoard _board;

  /// The item transcribed.
  final TranscribedItem item;

  /// Heard [text], the whole of it so far, which replaces what was heard
  /// before; [isFinal] ends the run with it, and with its [words] where the
  /// recogniser knows when each is said.
  void hear(
    String text, {
    bool isFinal = false,
    List<TranscribedWord> words = const [],
  }) => _board._move(
    this,
    isFinal
        ? TranscriptionState.done(text, words: words)
        : TranscriptionState.partial(text),
  );

  /// Ends the run for [reason].
  void fail(TranscriptionFailure reason) =>
      _board._move(this, TranscriptionState.failed(reason));
}
