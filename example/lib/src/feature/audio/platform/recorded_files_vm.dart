import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show MissingPluginException;
import 'package:path_provider/path_provider.dart';

/// The VM hook: whether a recording outlives the run that made it.
const bool $recordingsLast = true;

/// The VM hook: the folder of the recordings, which the system does not empty;
/// null where the platform names none.
Future<String?> $recordingsFolder() async {
  try {
    final base = await getApplicationSupportDirectory();
    final folder = Directory('${base.path}${Platform.pathSeparator}recordings');
    await folder.create(recursive: true);
    return folder.path;
  } on MissingPluginException {
    return null;
  } on MissingPlatformDirectoryException {
    return null;
  }
}

/// The VM hook: the file [name] in [folder], in the system's temporary one
/// when there is none.
String $recordingPath(String? folder, String name) =>
    '${folder ?? Directory.systemTemp.path}${Platform.pathSeparator}$name';

/// The VM hook: how many bytes the recording at [path] has; 0 when there is
/// none.
Future<int> $recordingSize(String path) async {
  final file = File(path);
  return file.existsSync() ? file.length() : 0;
}

/// The native hook: a recording is a file here, never an object of a page.
Future<Uint8List?> $recordingBytes(Uri page) async => null;
