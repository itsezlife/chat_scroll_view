import 'package:chat_scroll_view_example/src/feature/outbox/data/local_content_source.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:content_model/content_model.dart' show ContentKey;
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:mpx_core/mpx_core.dart'
    show ClipFile, FetchedBytes, FetchedFile;

/// The whole file of a sound in a message: what the device holds of the
/// user's own, everything else from the account's server.
final class MessageSoundBytes {
  /// Asks each of [local] first, in order, then [server]; a file of this
  /// device is read with [readFile].
  const MessageSoundBytes({
    required List<LocalContentSource> local,
    required Future<Uint8List?> Function(ContentKey key) server,
    required Future<Uint8List> Function(String path) readFile,
  }) : _local = local,
       _server = server,
       _readFile = readFile;

  final List<LocalContentSource> _local;
  final Future<Uint8List?> Function(ContentKey key) _server;
  final Future<Uint8List> Function(String path) _readFile;

  /// The bytes of [key]; null when there is no such file. Throws when the
  /// server is not reached.
  Future<Uint8List?> of(ContentKey key) async {
    final file = await _find(key);
    try {
      return await file?.read();
    } finally {
      await file?.release();
    }
  }

  /// The file of [key], held on this device until it is released; fetched
  /// whole where it is not here. Throws when there is none, and when the server
  /// is not reached.
  Future<ClipFile> lend(ContentKey key) async =>
      await _find(key) ??
      (throw StateError('There is no file of ${key.encoded}'));

  Future<ClipFile?> _find(ContentKey key) async {
    for (final source in _local) {
      final content = await source.localContentOf(key.mediaKey);
      switch (content) {
        case null:
          continue;
        case FetchedBytes(:final bytes):
          content.release();
          return ClipFile.bytes(bytes);
        case FetchedFile(:final path):
          return ClipFile(
            path: path,
            read: () => _readFile(path),
            onRelease: () async => content.release(),
          );
        default:
          // Read as it plays: nothing here is whole.
          content.release();
      }
    }
    final bytes = await _server(key);
    return bytes == null ? null : ClipFile.bytes(bytes);
  }
}
