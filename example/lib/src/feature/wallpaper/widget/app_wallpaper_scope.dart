import 'package:chat_scroll_view_example/src/feature/wallpaper/data/app_wallpaper.dart';
import 'package:chat_wallpaper/chat_wallpaper.dart';
import 'package:flutter/widgets.dart';
import 'package:vector_graphics/vector_graphics.dart';

/// The wallpaper scopes of the app, above the navigator as a product mounts
/// them: one motion timeline for every chat, the pattern registry, and the
/// warm-up that keeps [wallpaper]'s pattern raster, freeform keyframes and
/// last composite alive between chats.
///
/// Mounted above the navigator, a chat pushed later paints the wallpaper on
/// its first frame instead of its average colour, and reopening a chat takes
/// no new composite. Needs a [MediaQuery] above it.
class AppWallpaperScope extends StatelessWidget {
  /// Scopes [child] for [wallpaper].
  const AppWallpaperScope({
    required this.child,
    this.wallpaper,
    this.artwork = AppWallpaper.artwork,
    this.pictures = const {},
    super.key,
  });

  /// The patterns' artwork by slug.
  final Map<String, BytesLoader> artwork;

  /// The user's pictures by id.
  final Map<String, ImageProvider> pictures;

  /// The wallpaper the chats below show; none when `null`.
  final ChatWallpaper? wallpaper;

  /// The app.
  final Widget child;

  @override
  Widget build(BuildContext context) => ChatWallpaperMotionScope(
    child: switch (wallpaper) {
      final wallpaper? => ChatWallpaperPatterns(
        artwork: artwork,
        child: ChatWallpaperPictures(
          pictures: pictures,
          child: ChatWallpaperTheme(
            wallpaper: wallpaper,
            child: ChatWallpaperWarmUp(wallpapers: [wallpaper], child: child),
          ),
        ),
      ),
      null => child,
    },
  );
}

/// The box a chat's wallpaper covers: lends the scoped wallpaper's gradient
/// to the service fills in [child], moving with the app's motion scope. Just
/// [child] when no wallpaper is scoped.
class ChatSurface extends StatelessWidget {
  /// Lends the scoped wallpaper to [child].
  const ChatSurface({required this.child, super.key});

  /// The chat, everything over it and the [ChatWallpaperLayer] under it.
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      switch (ChatWallpaperTheme.maybeOf(context)) {
        final wallpaper? => ChatWallpaperSurface(
          wallpaper: wallpaper,
          darkTheme: true,
          motion: ChatWallpaperMotionScope.maybeOf(context),
          child: child,
        ),
        null => child,
      };
}

/// [child] over the scoped wallpaper, filling the box; just [child] when no
/// wallpaper is scoped.
///
/// The chat puts it inside its glass source, so the composer and the side
/// controls frost the wallpaper under the messages, as they do in a product.
class ChatWallpaperLayer extends StatelessWidget {
  /// Paints the scoped wallpaper under [child].
  const ChatWallpaperLayer({required this.child, super.key});

  /// What is drawn over the wallpaper.
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      switch (ChatWallpaperTheme.maybeOf(context)) {
        final wallpaper? => Stack(
          fit: StackFit.expand,
          children: [
            ChatWallpaperView(
              wallpaper: wallpaper,
              motion: ChatWallpaperMotionScope.maybeOf(context),
            ),
            child,
          ],
        ),
        null => child,
      };
}
