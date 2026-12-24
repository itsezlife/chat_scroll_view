import 'dart:typed_data';

/// The web hook: a browser has no file at any path.
Future<bool> $isLocalFile(String path) async => false;

/// The web hook: a browser reads no file by its path.
Future<Uint8List> $readLocalFile(String path) async =>
    throw UnsupportedError('No files by path here');

/// The web hook: a browser has no file at any path.
Future<void> $deleteLocalFile(String path) async {}

/// The web hook: a browser writes no file by its path.
Future<void> $writeLocalFile(String path, Uint8List bytes) async =>
    throw UnsupportedError('No files by path here');

/// The web hook: a browser has no file at any path.
Future<int> $localFileSize(String path) async => 0;

/// The web hook: a browser copies no file by its path.
Future<void> $copyLocalFile(String from, String to) async =>
    throw UnsupportedError('No files by path here');
