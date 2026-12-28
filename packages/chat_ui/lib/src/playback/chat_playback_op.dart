import 'package:content_model/content_model.dart' show DiagnosticOp;

/// Diagnostics operations of what a chat plays; ids are never in the fields.
enum ChatPlaybackOp implements DiagnosticOp {
  /// Messages that changed could not be read again: `messages`. The queue
  /// keeps what it knew until a page has them. Warning, with the error.
  changesUnread,
}
