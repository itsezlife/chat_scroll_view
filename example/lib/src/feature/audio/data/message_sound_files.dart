import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/feature/audio/platform/page_objects.dart';
import 'package:content_assets/content_assets.dart' show MediaKeyContent;
import 'package:content_model/content_model.dart';
import 'package:mpx_player/mpx_player.dart';

/// Where a player reads the voices, music and round videos of the chats'
/// messages: the account's server, by what the message says each is.
///
/// | The build | A file |
/// | --- | --- |
/// | native | is streamed: the sources `sourcesOf` gives |
/// | web | is read whole, once, and played as an object of the page |
final class MessageSoundFiles {
  /// The files [sourcesOf] streams; on the web the ones [read] reads whole.
  MessageSoundFiles({
    required List<PlayerSource> Function(ContentDescriptor content) sourcesOf,
    Future<Uint8List?> Function(ContentKey key)? read,
  }) : _sourcesOf = sourcesOf,
       _read = read;

  final List<PlayerSource> Function(ContentDescriptor content) _sourcesOf;
  final Future<Uint8List?> Function(ContentKey key)? _read;

  final Map<ContentKey, ContentDescriptor> _$known = {};
  final Map<ContentKey, Future<PlayerSource?>> _$objects = {};
  bool _$disposed = false;

  /// A message has [item]: from now on it can play.
  void know(MediaItem item) {
    final MediaItem(:descriptor, :kind) = item;
    _$known[descriptor.key] = descriptor.mimeType != null
        ? descriptor
        : descriptor.copyWith(
            mimeType: switch (kind) {
              MediaItemKind.voice => 'audio/ogg',
              MediaItemKind.round => 'video/mp4',
              _ => 'audio/mpeg',
            },
          );
  }

  /// The messages' files first, everything else as [otherwise] says.
  PlayerSourcesOf route(PlayerSourcesOf otherwise) =>
      (key) => switch (_$known[key.contentKey]) {
        final content? => switch (_sourcesOf(content)) {
          [] when $hasPageObjects && _read != null => _objectOf(content),
          [] => otherwise(key),
          final sources => sources,
        },
        null => otherwise(key),
      };

  Future<List<PlayerSource>> _objectOf(ContentDescriptor content) async {
    final key = content.key;
    try {
      final source = await (_$objects[key] ??= _make(content));
      // The server may have it later.
      if (source == null) _$objects.remove(key)?.ignore();
      return [?source];
    } on Object {
      _$objects.remove(key)?.ignore();
      rethrow;
    }
  }

  Future<PlayerSource?> _make(ContentDescriptor content) async {
    final bytes = await _read!(content.key);
    if (bytes == null || _$disposed) return null;
    final mimeType = content.mimeType!;
    return PlayerSource.local(
      $pageObject(bytes, mimeType: mimeType),
      mimeType: mimeType,
    );
  }

  /// Lets go of the page's objects. Idempotent.
  void dispose() {
    _$disposed = true;
    for (final object in _$objects.values) {
      object.then((source) {
        if (source != null) $releasePageObject(source.request.url);
      }).ignore();
    }
    _$objects.clear();
  }
}
