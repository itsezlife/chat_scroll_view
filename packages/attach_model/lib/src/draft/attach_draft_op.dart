import 'package:content_model/content_model.dart';

/// The operations of the `attach` diagnostics events the attach draft store
/// emits, each with the draft's key as the chat id. No event carries user
/// content or a file name.
enum AttachDraftOp implements DiagnosticOp {
  /// A stored draft could not be read and counts as none (warning):
  /// `reason`, the field at fault.
  draftDecodeFailed,

  /// The file of an item's recipe is gone, so the item is read without its
  /// edits (warning).
  recipeMissing,

  /// A file no draft names any more could not be deleted (warning, with the
  /// error). The host's sweep takes it later.
  fileNotReleased,
}
