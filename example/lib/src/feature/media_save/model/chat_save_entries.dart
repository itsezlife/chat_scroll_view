import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/chat_save_strings.dart';
import 'package:content_model/content_model.dart' show MediaItemKind;
import 'package:flutter/foundation.dart';
import 'package:mpx_library/mpx_library.dart' show SaveDestination;

/// One save entry of a menu: what it says and where it saves.
@immutable
final class ChatSaveEntry {
  /// An entry saying [label] that saves to [destination].
  const ChatSaveEntry(this.label, this.destination);

  /// What the row says; worded where it shows ([ChatSaveLabel.text]).
  final ChatSaveLabel label;

  /// Where the save goes.
  final SaveDestination destination;

  @override
  bool operator ==(Object other) =>
      other is ChatSaveEntry &&
      other.label == label &&
      other.destination == destination;

  @override
  int get hashCode => Object.hash(label, destination);

  @override
  String toString() => 'ChatSaveEntry(${label.name}, ${destination.name})';
}

/// The platform family whose save entries a chat offers.
enum ChatSavePlatform {
  /// An Android phone.
  android,

  /// An iPhone.
  iOS,

  /// A desktop app.
  desktop,

  /// A browser.
  web,
}

/// Which save entries the example's menus offer on a platform: one per
/// media kind, and the entry of a message selection where the platform has
/// one.
///
/// The defaults of the media-save spec's per-item table, held here because
/// menus are the host's: the message media package says only which actions
/// protection allows and cannot name a save destination. A host changes an
/// entry by building its own value. A row names its text by a
/// [ChatSaveLabel]; the menu words it.
///
/// | Kind | Android | iOS | Desktop, web |
/// | --- | --- | --- | --- |
/// | Photo | Save to Gallery (gallery) | Save Image (gallery) | Save Image As… (ask) |
/// | Video | Save to Gallery (gallery) | Save Video (gallery) | Save As (ask) |
/// | Animation | Save to Downloads (downloads) | Save GIF (gallery) | Save GIF (ask) |
/// | File | Save to Downloads (downloads) | Save to Files (downloads) | Save As (ask) |
///
/// The Android gallery files into the example's sub-folder
/// (`Pictures/<subfolder>`), which needs nothing more there; the Apple
/// gallery takes no album, which would need read and write access to the
/// library.
@immutable
final class ChatSaveEntries {
  /// Entries per kind; [selection] is the entry of a message selection of
  /// files, null where a selection offers none.
  const ChatSaveEntries({
    required this.platform,
    required this.photo,
    required this.video,
    required this.animation,
    required this.file,
    this.selection,
  });

  /// The defaults of [platform].
  factory ChatSaveEntries.of(ChatSavePlatform platform) {
    switch (platform) {
      case ChatSavePlatform.android:
        // A selection of files saves to Downloads.
        const gallery = ChatSaveEntry(
          ChatSaveLabel.saveToGallery,
          SaveDestination.gallery(album: ChatSaveWiring.subfolder),
        );
        const downloads = ChatSaveEntry(
          ChatSaveLabel.saveToDownloads,
          ChatSaveWiring.downloads,
        );
        return ChatSaveEntries(
          platform: platform,
          photo: gallery,
          video: gallery,
          animation: downloads,
          file: downloads,
          selection: downloads,
        );
      case ChatSavePlatform.iOS:
        // A selection saves through its share sheet, which is not a save
        // entry.
        return ChatSaveEntries(
          platform: platform,
          photo: const ChatSaveEntry(
            ChatSaveLabel.saveImage,
            SaveDestination.gallery(),
          ),
          video: const ChatSaveEntry(
            ChatSaveLabel.saveVideo,
            SaveDestination.gallery(),
          ),
          animation: const ChatSaveEntry(
            ChatSaveLabel.saveGif,
            SaveDestination.gallery(),
          ),
          file: const ChatSaveEntry(
            ChatSaveLabel.saveToFiles,
            ChatSaveWiring.downloads,
          ),
        );
      // Every save asks where; on the web the dialog is the browser's
      // picker or a download.
      case ChatSavePlatform.desktop || ChatSavePlatform.web:
        const ask = SaveDestination.ask();
        const saveAs = ChatSaveEntry(ChatSaveLabel.saveAs, ask);
        return ChatSaveEntries(
          platform: platform,
          photo: const ChatSaveEntry(ChatSaveLabel.saveImageAs, ask),
          video: saveAs,
          animation: const ChatSaveEntry(ChatSaveLabel.saveGif, ask),
          file: saveAs,
        );
    }
  }

  /// The entries of [policy]'s platform family.
  factory ChatSaveEntries.forPlatform(AppPlatformPolicy policy) =>
      switch (policy) {
        AppPlatformPolicy$Mobile(android: true) => android,
        AppPlatformPolicy$Mobile() => iOS,
        AppPlatformPolicy$Desktop(web: false) => desktop,
        AppPlatformPolicy$Desktop() => web,
      };

  /// The entries of the running app.
  factory ChatSaveEntries.current() =>
      ChatSaveEntries.forPlatform(AppPlatformPolicy.current());

  /// An Android phone's.
  static final android = ChatSaveEntries.of(ChatSavePlatform.android);

  /// An iPhone's.
  static final iOS = ChatSaveEntries.of(ChatSavePlatform.iOS);

  /// A desktop app's.
  static final desktop = ChatSaveEntries.of(ChatSavePlatform.desktop);

  /// A browser's.
  static final web = ChatSaveEntries.of(ChatSavePlatform.web);

  /// The platform family, by its name in diagnostics.
  final ChatSavePlatform platform;

  /// The entry of a photo.
  final ChatSaveEntry photo;

  /// The entry of a video.
  final ChatSaveEntry video;

  /// The entry of an animation (a GIF).
  final ChatSaveEntry animation;

  /// The entry of a file, and of a kind the example does not name.
  final ChatSaveEntry file;

  /// The entry of a message selection whose every item is a file; null
  /// offers none.
  final ChatSaveEntry? selection;

  /// The entry of an item of [kind].
  ChatSaveEntry entryOf(MediaItemKind kind) => switch (kind) {
    MediaItemKind.photo => photo,
    MediaItemKind.video => video,
    MediaItemKind.animation => animation,
    _ => file,
  };

  /// The entry every one of [kinds] has, which saves them as one batch (an
  /// album); null when they differ or there are none.
  ChatSaveEntry? sharedEntryOf(Iterable<MediaItemKind> kinds) {
    final entries = kinds.map(entryOf).toSet();
    return entries.length == 1 ? entries.single : null;
  }

  @override
  bool operator ==(Object other) =>
      other is ChatSaveEntries &&
      other.platform == platform &&
      other.photo == photo &&
      other.video == video &&
      other.animation == animation &&
      other.file == file &&
      other.selection == selection;

  @override
  int get hashCode =>
      Object.hash(platform, photo, video, animation, file, selection);
}
