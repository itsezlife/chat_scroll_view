import 'package:meta/meta.dart';

/// Why an item has no transcript.
///
/// The words shown for a reason are the presentation's, in its language.
enum TranscriptionFailure {
  /// The user may not transcribe it now: the host's access says locked.
  locked,

  /// The user may not transcribe it at all: the host's access says hidden.
  hidden,

  /// It is longer than the host transcribes for this user.
  tooLong,

  /// The recogniser could not be reached.
  unreachable,

  /// Too much was asked in a short time.
  tooMany,

  /// The recording is gone, or cannot be read.
  mediaMissing,

  /// Anything else.
  other,
}

/// Where one item's transcript stands: not asked, asked, heard in part, done,
/// or failed for a typed reason.
///
/// | From | To |
/// | --- | --- |
/// | [none], [TranscriptionState.failed] | [pending], or [TranscriptionState.failed] |
/// | [pending], [TranscriptionState.partial] | [TranscriptionState.partial], [TranscriptionState.done], [TranscriptionState.failed]; [none] when cancelled |
/// | [TranscriptionState.done] | stays |
@immutable
sealed class TranscriptionState {
  /// Heard so far: [text] is the whole of it, and the next state's text
  /// replaces it.
  const factory TranscriptionState.partial(String text) =
      TranscriptionState$Partial;

  /// The whole transcript. An empty [text] means nothing was recognised.
  const factory TranscriptionState.done(String text) = TranscriptionState$Done;

  /// No transcript, because of [reason]. It can be asked for again.
  const factory TranscriptionState.failed(TranscriptionFailure reason) =
      TranscriptionState$Failed;

  const TranscriptionState._();

  /// Not asked for.
  static const TranscriptionState none = TranscriptionState$None();

  /// Asked for, nothing heard yet.
  static const TranscriptionState pending = TranscriptionState$Pending();

  /// Whether a request runs: [pending] or [TranscriptionState.partial].
  bool get isRunning;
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

/// [TranscriptionState.partial].
final class TranscriptionState$Partial extends TranscriptionState {
  /// See [TranscriptionState.partial].
  const TranscriptionState$Partial(this.text) : super._();

  /// Everything heard so far.
  final String text;

  @override
  bool get isRunning => true;

  @override
  bool operator ==(Object other) =>
      other is TranscriptionState$Partial && other.text == text;

  @override
  int get hashCode => Object.hash(TranscriptionState$Partial, text);

  // The words are user content: they stay out of logs.
  @override
  String toString() => 'TranscriptionState.partial(${text.length} long)';
}

/// [TranscriptionState.done].
final class TranscriptionState$Done extends TranscriptionState {
  /// See [TranscriptionState.done].
  const TranscriptionState$Done(this.text) : super._();

  /// The transcript; empty when nothing was recognised.
  final String text;

  @override
  bool get isRunning => false;

  @override
  bool operator ==(Object other) =>
      other is TranscriptionState$Done && other.text == text;

  @override
  int get hashCode => Object.hash(TranscriptionState$Done, text);

  // The words are user content: they stay out of logs.
  @override
  String toString() => 'TranscriptionState.done(${text.length} long)';
}

/// [TranscriptionState.failed].
final class TranscriptionState$Failed extends TranscriptionState {
  /// See [TranscriptionState.failed].
  const TranscriptionState$Failed(this.reason) : super._();

  /// Why there is no transcript.
  final TranscriptionFailure reason;

  @override
  bool get isRunning => false;

  @override
  bool operator ==(Object other) =>
      other is TranscriptionState$Failed && other.reason == reason;

  @override
  int get hashCode => Object.hash(TranscriptionState$Failed, reason);

  @override
  String toString() => 'TranscriptionState.failed(${reason.name})';
}
