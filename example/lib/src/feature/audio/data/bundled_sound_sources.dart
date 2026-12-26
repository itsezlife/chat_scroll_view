import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/feature/audio/platform/bundled_sound_files.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart'
    show ContentDescriptor, ContentKey;
import 'package:flutter/services.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey;
import 'package:mpx_player/mpx_player.dart';

/// Where a player reads the voices, music and round videos of the app bundle.
///
/// They stand in for the files of a server, which a player streams.
final class BundledSoundSources {
  /// The files [itemOf] knows, read from [bundle] (the root one unless given)
  /// and, where a player needs a file, copied into [folder] once.
  BundledSoundSources({
    required BundledItem? Function(ContentKey key) itemOf,
    AssetBundle? bundle,
    String Function()? folder,
  }) : _itemOf = itemOf,
       _bundle = bundle,
       _folder = folder;

  final BundledItem? Function(ContentKey key) _itemOf;
  final AssetBundle? _bundle;
  final String Function()? _folder;
  final Map<MediaKey, Future<PlayerSource>> _$sources = {};

  // Only what plays in the chat; the bundle's pictures and clips are others'.
  static const Set<String> _types = {'audio/ogg', 'audio/mpeg', 'video/mp4'};

  /// The bundle's files first, everything else as [otherwise] says.
  PlayerSourcesOf route(PlayerSourcesOf otherwise) =>
      (key) => switch (key.contentKey) {
        final content? => switch (_itemOf(content)) {
          BundledItem(
            :final assetPath,
            descriptor: ContentDescriptor(:final mimeType?),
          )
              when _types.contains(mimeType) =>
            _sourceOf(key, assetPath, mimeType),
          _ => otherwise(key),
        },
        null => otherwise(key),
      };

  Future<List<PlayerSource>> _sourceOf(
    MediaKey key,
    String assetPath,
    String mimeType,
  ) async {
    final source = _$sources[key] ??= $bundledSource(
      assetPath,
      mimeType: mimeType,
      bundle: _bundle ?? rootBundle,
      folder: _folder?.call(),
    );
    try {
      return [await source];
    } on Object {
      // A full disk now may have room at the next play.
      _$sources.remove(key)?.ignore();
      rethrow;
    }
  }
}
