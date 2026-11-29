import 'dart:io';

/// The VM hook: whether a file is at [path]. A stat, quick enough to run
/// on the UI isolate, as the cell's own fetch does.
Future<bool> $isLocalFile(String path) async => File(path).existsSync();
