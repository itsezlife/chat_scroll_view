import 'package:content_model/content_model.dart' show DiagnosticOp;

/// Diagnostics operations of a `ClipTranscription`; neither ids nor a word of
/// what was said are in the fields.
enum ClipTranscriptionOp implements DiagnosticOp {
  /// A recording was not written down: `place`, `reason`. Warning, with the
  /// error where there is one.
  notHeard,

  /// The store did not give what it keeps; the recording is heard. Warning,
  /// with the error.
  keptUnread,

  /// The store did not keep a transcript; it is there until the app ends.
  /// Warning, with the error.
  notKept,
}
