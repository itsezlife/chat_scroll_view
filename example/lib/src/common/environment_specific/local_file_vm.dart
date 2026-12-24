import 'dart:io';
import 'dart:typed_data';

/// The VM hook: whether a file is at [path]. A stat, quick enough to run
/// on the UI isolate, as the cell's own fetch does.
Future<bool> $isLocalFile(String path) async => File(path).existsSync();

/// The VM hook: the bytes of the file at [path]; fails when there is none.
Future<Uint8List> $readLocalFile(String path) => File(path).readAsBytes();

/// The VM hook: deletes the file at [path]; nothing when there is none.
Future<void> $deleteLocalFile(String path) async {
  final file = File(path);
  if (file.existsSync()) await file.delete();
}
