import 'package:content_model/content_model.dart';

/// The operations of the `attach` diagnostics events about edited items and
/// the files of the attach flow.
enum AttachEditOp implements DiagnosticOp {
  /// An item was edited, or its edit taken back (debug): `result` (`edited`,
  /// `untouched`), `selected` (whether it was selected before).
  itemEdited,

  /// The sweep at start deleted the files nothing names (debug): `files`.
  filesSwept,

  /// A file nothing names any more could not be deleted (warning), with the
  /// error. The next sweep takes it.
  fileNotDeleted,

  /// The attach draft could not be written, read or dropped (warning), with
  /// the error.
  draftNotKept,

  /// Items a stored draft holds were left out of the picker (debug): `lost`
  /// (their source is gone), `unedited` (their edit could not be read, so
  /// they came back as they were picked).
  draftRestored,
}
