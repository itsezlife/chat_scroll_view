import 'package:chat_scroll_view_example/src/feature/outbox/data/local_content_source.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:content_model/content_model.dart' show ContentKey;
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:mpx_core/mpx_core.dart' show FetchedBytes, FetchedFile;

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
    for (final source in _local) {
      final content = await source.localContentOf(key.mediaKey);
      if (content == null) continue;
      try {
        switch (content) {
          case FetchedBytes(:final bytes):
            return bytes;
          case FetchedFile(:final path):
            return await _readFile(path);
          default:
            // Read as it plays: nothing here is whole.
            break;
        }
      } finally {
        content.release();
      }
    }
    return _server(key);
  }
}
