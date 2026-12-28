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

/// The VM hook: writes [bytes] to the file at [path], whose folder is there.
Future<void> $writeLocalFile(String path, Uint8List bytes) async {
  await File(path).writeAsBytes(bytes, flush: true);
}

/// The VM hook: the size of the file at [path] in bytes; 0 when there is none.
Future<int> $localFileSize(String path) async {
  final file = File(path);
  return file.existsSync() ? file.length() : 0;
}

/// The VM hook: copies the file at [from] to [to], whose folder is there.
Future<void> $copyLocalFile(String from, String to) async {
  await File(from).copy(to);
}

/// The VM hook: no handle of [bytes] in memory; they go to a file.
Object? $fileHandle(
  Uint8List bytes, {
  required String name,
  required String mimeType,
}) => null;
