import 'package:content_model/content_model.dart';
import 'package:listen/listen.dart';

/// An in-memory [Transcription] for tests, whose recogniser is the test:
/// [hear] and [fail] are its answers.
final class FakeTranscription implements Transcription {
  final TranscriptionBoard _board = TranscriptionBoard();
  final Map<TranscribedItem, ValueNotifier<TranscriptionAccess>> _$access = {};
  final Map<TranscribedItem, TranscriptionRun> _$runs = {};

  /// Every item asked of the recogniser, in order.
  final List<TranscribedItem> requests = [];

  /// Every running request dropped, in order.
  final List<TranscribedItem> cancelled = [];

  /// Sets the host's answer for [item]; allowed until then.
  void setAccess(TranscribedItem item, TranscriptionAccess access) =>
      _accessOf(item).value = access;

  /// A transcript kept from an earlier launch.
  void restore(
    TranscribedItem item,
    String text, {
    List<TranscribedWord> words = const [],
  }) => _board.restore(item, text, words: words);

  /// The recogniser heard [text] so far in [item], or in all with [isFinal].
  /// Says nothing when it was never asked; a dropped request stays dropped.
  void hear(
    TranscribedItem item,
    String text, {
    bool isFinal = false,
    List<TranscribedWord> words = const [],
  }) => _$runs[item]?.hear(text, isFinal: isFinal, words: words);

  /// The recogniser gave up on [item].
  void fail(TranscribedItem item, TranscriptionFailure reason) =>
      _$runs[item]?.fail(reason);

  @override
  ValueListenable<TranscriptionAccess> accessTo(TranscribedItem item) =>
      _accessOf(item);

  @override
  ValueListenable<TranscriptionState> stateOf(TranscribedItem item) =>
      _board.stateOf(item);

  @override
  void transcribe(TranscribedItem item) {
    if (_accessOf(item).value.refusal case final reason?) {
      _board.refuse(item, reason);
      return;
    }
    if (_board.start(item) case final run?) {
      requests.add(item);
      _$runs[item] = run;
    }
  }

  @override
  void cancel(TranscribedItem item) {
    if (_board.cancel(item)) cancelled.add(item);
  }

  /// Releases the states.
  void dispose() {
    _board.dispose();
    for (final access in _$access.values) {
      access.dispose();
    }
    _$access.clear();
  }

  ValueNotifier<TranscriptionAccess> _accessOf(TranscribedItem item) => _$access
      .putIfAbsent(item, () => ValueNotifier(TranscriptionAccess.allowed));
}
