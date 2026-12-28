import 'dart:typed_data';

import 'package:attach_model/src/item/attach_item.dart';

/// The directory an editor's results keep their files in, as the attach
/// draft store sees it: it puts long recipes there and deletes the files of
/// results that are gone.
///
/// The host owns the directory and gives the editor the same one, so an
/// `ItemEdits.files` name means the same file on both sides. It has to
/// outlive the process, as the drafts do: not a cache the system may empty.
///
/// ## Failure
///
/// A future fails when the directory cannot be reached. A file that is not
/// there is no failure: [read] answers null and [delete] does nothing.
abstract interface class DraftFiles {
  /// Writes [bytes] to a new file and returns its name, one no other file
  /// has or had. The file is whole on disk when the future completes; a
  /// failed write leaves none.
  Future<EditFile> write(Uint8List bytes);

  /// The bytes of [file], or null when there is no such file.
  Future<Uint8List?> read(EditFile file);

  /// Deletes [file].
  Future<void> delete(EditFile file);
}
