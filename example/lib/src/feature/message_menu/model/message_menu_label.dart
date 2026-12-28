import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';

/// What a row of the message menu says. Platforms word some rows their own
/// way, so an entry can have several labels; which one it takes is
/// `MessageMenuCatalog`'s.
enum MessageMenuLabel {
  /// "Retry".
  retry,

  /// "Reply".
  reply,

  /// "Copy".
  copy,

  /// "Copy Selected as Text".
  copySelectedMessages,

  /// "Copy Selected Text".
  copySelectedText,

  /// "Copy link".
  copyLink,

  /// "Copy code".
  copyCode,

  /// "Add to Favorites".
  addFavourite,

  /// "Delete from Favorites".
  deleteFavourite,

  /// "Remove from Favorites".
  removeFavourite,

  /// "Add to Stickers".
  addToStickers,

  /// "Add stickers".
  addStickers,

  /// "View sticker set".
  viewStickerSet,

  /// "View Pack".
  viewPack,

  /// "Save to GIFs".
  saveToGifs,

  /// "Save GIF".
  saveGif,

  /// "Save for Notifications".
  saveTone,

  /// "Edit".
  edit,

  /// "Pin".
  pin,

  /// "Forward".
  forward,

  /// "Forward Selected".
  forwardSelected,

  /// "Cancel sending".
  cancelSending,

  /// "Cancel Sending" (as a title).
  cancelSendingTitled,

  /// "Cancel upload".
  cancelUpload,

  /// "Cancel editing".
  cancelEditing,

  /// "Cancel Editing" (as a title).
  cancelEditingTitled,

  /// "Delete".
  delete,

  /// "Delete Selected".
  deleteSelected,

  /// "Select".
  selectMessage,

  /// "Select up to this message".
  selectUpTo,

  /// "Clear Selection".
  clearSelection,

  /// "Logs of this message".
  messageLogs;

  /// The row's text in [l10n]'s language.
  String text(AppLocalizations l10n) => l10n.messageMenuLabel(name);
}
