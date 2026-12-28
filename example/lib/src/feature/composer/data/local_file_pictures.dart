import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:mpx_core/mpx_core.dart'
    show MediaDescriptor, MediaKey, MediaKind;
import 'package:mpx_library/mpx_library.dart';

/// The pictures of image files on the device, for the rows of the Files page.
///
/// A file has no key of its own, so each is known to the media as an outgoing
/// item is: under a key made here, its content read from the file. A key is
/// made when a row first asks and kept, so a list scrolled back shows the
/// picture it had.
final class LocalFilePictures {
  /// Pictures drawn through [media].
  LocalFilePictures(this._media);

  final OutgoingMedia _media;

  // By the file's state too: one written over at its place is another picture.
  final Map<({IntakeSource source, int size, DateTime? modified}), MediaKey>
  _$keys = {};

  /// The key of [file]'s picture; null for a file that is no still picture,
  /// or is not at a path.
  MediaKey? of(IntakeFile file) => switch ((file.source, _kindOf(file))) {
    (IntakeSource$Path(:final path), IntakeKind.photo) =>
      _$keys[(
        source: file.source,
        size: file.size,
        modified: file.modified,
      )] ??= _know(
        path,
        file.size,
      ),
    _ => null,
  };

  MediaKey _know(String path, int size) {
    final key = _media.mint();
    _media.know(
      key,
      OutgoingSource.file(path),
      descriptor: MediaDescriptor(
        key: key,
        kind: MediaKind.still,
        byteSize: size,
      ),
    );
    return key;
  }

  static IntakeKind _kindOf(IntakeFile file) =>
      IntakeKind.classify(mimeType: file.mimeType, name: file.name);
}
