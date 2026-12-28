import 'dart:typed_data';

import 'package:attach_model/src/draft/draft_files.dart';
import 'package:attach_model/src/item/attach_item.dart';

/// An in-memory [DraftFiles] for tests, with a switch that makes the
/// directory fail.
final class FakeDraftFiles implements DraftFiles {
  final _files = <EditFile, Uint8List>{};
  int _minted = 0;

  /// When non-null, every call fails with this exception and changes
  /// nothing.
  Exception? failure;

  /// How many [write] calls succeeded.
  int writeCount = 0;

  /// The names of the files there are. A copy.
  Set<String> get names => {for (final file in _files.keys) file.name};

  /// The bytes of the file [name].
  Uint8List? bytesOf(String name) => _files[EditFile(name)];

  /// Puts a file called [name] there, as an editor would, and returns it.
  EditFile put(String name, [List<int> bytes = const [0]]) {
    final file = EditFile(name);
    _files[file] = Uint8List.fromList(bytes);
    return file;
  }

  @override
  Future<EditFile> write(Uint8List bytes) async {
    _check();
    writeCount++;
    return put('fake-${_minted++}', bytes);
  }

  @override
  Future<Uint8List?> read(EditFile file) async {
    _check();
    return switch (_files[file]) {
      final bytes? => Uint8List.fromList(bytes),
      null => null,
    };
  }

  @override
  Future<void> delete(EditFile file) async {
    _check();
    _files.remove(file);
  }

  void _check() {
    if (failure case final failure?) throw failure;
  }
}
