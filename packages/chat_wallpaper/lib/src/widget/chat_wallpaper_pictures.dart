import 'package:chat_wallpaper/src/model/chat_wallpaper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Registry of the pictures behind [ChatWallpaper$Picture] for the
/// `ChatWallpaperView`s below it.
///
/// Maps each [ChatWallpaper$Picture.id] the host has to its image. The engine
/// reads no files: without this scope, or for an id it doesn't list, a picture
/// wallpaper paints its colour alone.
///
/// A provider is decoded at the size it asks for, so a host keeps its pictures
/// about as large as a display. Equal providers share one image.
///
/// Dependents rebuild only when the mapping changes by content.
class ChatWallpaperPictures extends InheritedWidget {
  /// Provides [pictures] to [child] and its descendants.
  const ChatWallpaperPictures({
    required this.pictures,
    required super.child,
    super.key,
  });

  /// The image per picture id.
  final Map<String, ImageProvider> pictures;

  /// The image of [id] from the nearest scope, or `null` when there is no
  /// scope or it doesn't list [id]. Registers [context] as a dependent.
  static ImageProvider? pictureOf(BuildContext context, String id) => context
      .dependOnInheritedWidgetOfExactType<ChatWallpaperPictures>()
      ?.pictures[id];

  @override
  bool updateShouldNotify(ChatWallpaperPictures oldWidget) =>
      !mapEquals(pictures, oldWidget.pictures);
}
