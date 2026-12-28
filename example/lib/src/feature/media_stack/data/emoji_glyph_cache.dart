import 'package:chat_scroll_view_example/src/common/platform/host_environment.dart'
    as environment_specific;
import 'package:glyph_atlas/glyph_atlas.dart';

/// Where the baked emoji pages are kept.
abstract final class EmojiGlyphCache {
  /// The app's persistent home for baked emoji pages.
  ///
  /// The directory is the platform's cache directory, resolved by `dart:io`
  /// without a plugin: enough here, as a cleared cache only costs a
  /// re-bake. A production app would use its application-support
  /// directory from its own path lookup.
  ///
  /// Which art the pages were baked from is the glyph probe's fingerprint of a
  /// few sentinel glyphs (see `EmojiGlyphProbe.wire`), which changes when the
  /// system's emoji art does, so `artVersion` is null here. A fixed text in its
  /// place is the configuration's (`AppConfig.emojiArtVersion`).
  /// docs/panel-catalog/qa-glyph-cache.md simulates an OS emoji update with it.
  static ({GlyphCacheStore cache, GlyphArtVersionSource? artVersion}) open() =>
      (
        cache: GlyphCacheStore.forPlatform(
          environment_specific.$glyphCacheDirectoryPath(),
        ),
        artVersion: null,
      );
}
