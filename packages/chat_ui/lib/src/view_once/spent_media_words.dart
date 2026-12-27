import 'package:chrome_foundation/chrome_foundation.dart'
    show SpentMediaStrings, VeiledMediaStrings;
import 'package:content_model/content_model.dart'
    show MediaItemKind, MessagePreviewKind;

/// Which of the [SpentMediaStrings] a message whose media is gone reads, the
/// same in its chat, in the chat list and in a notification.
abstract final class SpentMediaWords {
  /// The word for an item of [kind].
  static String ofItem(MediaItemKind kind, SpentMediaStrings strings) =>
      switch (kind) {
        MediaItemKind.voice || MediaItemKind.audio => strings.voice,
        MediaItemKind.round => strings.round,
        MediaItemKind.video || MediaItemKind.animation => strings.video,
        _ => strings.photo,
      };

  /// The word for a preview of [kind].
  static String ofPreview(MessagePreviewKind kind, SpentMediaStrings strings) =>
      switch (kind) {
        MessagePreviewKind.voice || MessagePreviewKind.music => strings.voice,
        MessagePreviewKind.roundVideo => strings.round,
        MessagePreviewKind.video || MessagePreviewKind.gif => strings.video,
        _ => strings.photo,
      };
}

/// Which of the [VeiledMediaStrings] media not opened yet reads.
abstract final class VeiledMediaWords {
  /// The word for an item of [kind].
  static String ofItem(MediaItemKind kind, VeiledMediaStrings strings) =>
      switch (kind) {
        MediaItemKind.photo => strings.photo,
        MediaItemKind.voice => strings.voice,
        MediaItemKind.round => strings.round,
        _ => strings.video,
      };

  /// The word for a preview of [kind].
  static String ofPreview(
    MessagePreviewKind kind,
    VeiledMediaStrings strings,
  ) => switch (kind) {
    MessagePreviewKind.photo => strings.photo,
    MessagePreviewKind.voice => strings.voice,
    MessagePreviewKind.roundVideo => strings.round,
    _ => strings.video,
  };
}
