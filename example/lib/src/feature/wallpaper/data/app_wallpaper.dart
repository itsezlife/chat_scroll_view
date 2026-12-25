import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/kept_edits.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/data/downloaded_pattern.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/model/wallpaper_tokens.dart';
import 'package:chat_wallpaper/chat_wallpaper.dart';
import 'package:flutter/services.dart';
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:vector_graphics/vector_graphics.dart';

/// The wallpaper the demo's chats show, and its artwork.
///
/// The app is dark, so this is the dark default of the product the demo
/// mirrors: a four-point freeform gradient seen through the doodle pattern as
/// a mask, the heaviest kind to composite. Every on-device wallpaper suite
/// measures this value unless it picks another.
abstract final class AppWallpaper {
  /// Slug of the doodle pattern.
  static const String careerPattern = 'career';

  /// Artwork per slug, compiled from SVG at build time.
  static const Map<String, BytesLoader> artwork = {
    careerPattern: AssetBytesLoader('assets/chat_wallpaper/career.svg'),
  };

  /// Artwork per slug as [choice] says: the bundled [artwork], or
  /// the pattern downloaded as gzipped SVG at run time, kept compiled in
  /// [compiled]. The download reads the bundled `career.tgv`, standing in
  /// for the server the demo does not have.
  static Map<String, BytesLoader> artworkOf(
    WallpaperArtwork choice, {
    required IBytesCache compiled,
  }) => switch (choice) {
    WallpaperArtwork.downloaded => {
      careerPattern: DownloadedPattern(
        slug: careerPattern,
        download: () async {
          final data = await rootBundle.load(
            'assets/chat_wallpaper/career.tgv',
          );
          return data.buffer.asUint8List(
            data.offsetInBytes,
            data.lengthInBytes,
          );
        },
        compiled: compiled,
      ),
    },
    WallpaperArtwork.bundled => artwork,
  };

  /// The four colour points of [dark].
  static const ChatWallpaper$Freeform darkFill = ChatWallpaper$Freeform(
    WallpaperTokens.first,
    WallpaperTokens.second,
    WallpaperTokens.third,
    WallpaperTokens.fourth,
  );

  /// The chats' wallpaper.
  static const ChatWallpaper dark = ChatWallpaper.patterned(
    darkFill,
    WallpaperPattern(
      careerPattern,
      intensity: 57,
      blend: WallpaperPatternBlend.mask,
    ),
  );

  /// The wallpaper [choice] names, or the user's own [picture] in its place;
  /// `null` for none, whatever picture was chosen.
  static ChatWallpaper? of(WallpaperChoice choice, [KeptPicture? picture]) =>
      switch ((choice, picture)) {
        (WallpaperChoice.none, _) => null,
        (_, KeptPicture(:final file, :final color?)) => ChatWallpaper.picture(
          file.name,
          color,
        ),
        (WallpaperChoice.solid, _) => const ChatWallpaper.solid(
          WallpaperTokens.second,
        ),
        (WallpaperChoice.linear, _) => const ChatWallpaper.linear(
          WallpaperTokens.first,
          WallpaperTokens.fourth,
        ),
        (WallpaperChoice.freeform, _) => darkFill,
        (WallpaperChoice.softLight, _) => const ChatWallpaper.patterned(
          darkFill,
          WallpaperPattern(careerPattern),
        ),
        (WallpaperChoice.mask, _) => dark,
      };
}
