import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_action_id.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_icons.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_label.dart';
import 'package:chat_ui/chat_ui.dart'
    show
        MessageMenuContent,
        MessageMenuContent$Sticker,
        MessageMenuEntry,
        MessageMenuPolicy,
        MessageMenuPolicy$Android,
        MessageMenuPolicy$Desktop,
        MessageMenuPolicy$IOS,
        MessageMenuPolicy$Web;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The rows of the message menu's entries: each [MessageMenuEntry] as the
/// platform labels it. Which entries a menu has, and in which order, is
/// [MessageMenuPolicy]'s.
abstract final class MessageMenuCatalog {
  /// Default reaction glyphs for the reaction row.
  static const List<String> mobileReactions = <String>[
    '👍',
    '❤️',
    '🔥',
    '🥰',
    '👏',
    '😁',
    '🤔',
    '🎉',
  ];

  /// The id of [entry]; null for [MessageMenuEntry.media], which the
  /// per-item rows fill ([MessageMenuMediaRows]).
  static String? idOf(MessageMenuEntry entry) => switch (entry) {
    MessageMenuEntry.retry => MessageMenuActionId.retry,
    MessageMenuEntry.reply => MessageMenuActionId.reply,
    MessageMenuEntry.copy ||
    MessageMenuEntry.copySelectedMessages => MessageMenuActionId.copy,
    MessageMenuEntry.copySelectedText => MessageMenuActionId.copySelected,
    MessageMenuEntry.copyLink => MessageMenuActionId.copyLink,
    MessageMenuEntry.copyCode => MessageMenuActionId.copyCode,
    MessageMenuEntry.addFavourite => MessageMenuActionId.addFavourite,
    MessageMenuEntry.removeFavourite => MessageMenuActionId.removeFavourite,
    MessageMenuEntry.viewPack => MessageMenuActionId.viewPack,
    MessageMenuEntry.saveGif => MessageMenuActionId.saveGif,
    MessageMenuEntry.media => null,
    MessageMenuEntry.edit => MessageMenuActionId.edit,
    MessageMenuEntry.pin => MessageMenuActionId.pin,
    MessageMenuEntry.forward ||
    MessageMenuEntry.forwardSelected => MessageMenuActionId.forward,
    MessageMenuEntry.forwardItem => MessageMenuActionId.forwardItem,
    MessageMenuEntry.deleteItem => MessageMenuActionId.deleteItem,
    MessageMenuEntry.cancelSending => MessageMenuActionId.cancelSendingMessage,
    MessageMenuEntry.cancelSendingItem => MessageMenuActionId.cancelSending,
    MessageMenuEntry.cancelEditing => MessageMenuActionId.cancelEditing,
    MessageMenuEntry.deleteUnsent => MessageMenuActionId.deleteUnsent,
    MessageMenuEntry.delete ||
    MessageMenuEntry.deleteSelected => MessageMenuActionId.delete,
    MessageMenuEntry.select => MessageMenuActionId.select,
    MessageMenuEntry.selectUpTo => MessageMenuActionId.selectUpTo,
    MessageMenuEntry.clearSelection => MessageMenuActionId.clearSelection,
    MessageMenuEntry.logs => MessageMenuActionId.messageLogs,
    MessageMenuEntry.emojiPacks => MessageMenuActionId.emojiPacks,
  };

  /// The row of [entry] under [policy] in [l10n]'s language, [content] the
  /// message's sticker (whose pack row reads by whether it is installed);
  /// null for [MessageMenuEntry.media] and [MessageMenuEntry.emojiPacks], which
  /// are drawn on their own.
  static ChatMessageMenuItem? rowOf(
    MessageMenuEntry entry,
    MessageMenuPolicy policy, {
    required AppLocalizations l10n,
    MessageMenuContent? content,
  }) {
    final id = idOf(entry);
    if (id == null || entry == MessageMenuEntry.emojiPacks) return null;
    final (label, icon) = _lookOf(entry, policy, content);
    return ChatMessageMenuItem(id: id, label: label.text(l10n), icon: icon);
  }

  static (MessageMenuLabel, IconData) _lookOf(
    MessageMenuEntry entry,
    MessageMenuPolicy policy,
    MessageMenuContent? content,
  ) => switch (entry) {
    MessageMenuEntry.retry => (
      MessageMenuLabel.retry,
      MessageMenuIcons.of(ChromeIconId.retry),
    ),
    MessageMenuEntry.reply => (
      MessageMenuLabel.reply,
      MessageMenuIcons.of(ChromeIconId.reply),
    ),
    MessageMenuEntry.copy => (
      MessageMenuLabel.copy,
      MessageMenuIcons.of(ChromeIconId.copy),
    ),
    MessageMenuEntry.copySelectedMessages => (
      MessageMenuLabel.copySelectedMessages,
      MessageMenuIcons.of(ChromeIconId.copy),
    ),
    MessageMenuEntry.copySelectedText => (
      MessageMenuLabel.copySelectedText,
      MessageMenuIcons.of(ChromeIconId.copy),
    ),
    MessageMenuEntry.copyLink => (
      MessageMenuLabel.copyLink,
      MessageMenuIcons.of(ChromeIconId.link),
    ),
    MessageMenuEntry.copyCode => (
      MessageMenuLabel.copyCode,
      MessageMenuIcons.of(ChromeIconId.code),
    ),
    MessageMenuEntry.addFavourite => (
      MessageMenuLabel.addFavourite,
      MessageMenuIcons.of(ChromeIconId.favourite),
    ),
    MessageMenuEntry.removeFavourite => (
      switch (policy) {
        MessageMenuPolicy$Android() ||
        MessageMenuPolicy$Web() => MessageMenuLabel.deleteFavourite,
        MessageMenuPolicy$IOS() ||
        MessageMenuPolicy$Desktop() => MessageMenuLabel.removeFavourite,
      },
      MessageMenuIcons.of(ChromeIconId.unfavourite),
    ),
    MessageMenuEntry.viewPack => (
      switch ((policy, content)) {
        (MessageMenuPolicy$Android(), _) => MessageMenuLabel.addToStickers,
        (
          MessageMenuPolicy$Desktop(),
          MessageMenuContent$Sticker(packInstalled: false),
        ) =>
          MessageMenuLabel.addStickers,
        (MessageMenuPolicy$Desktop(), _) => MessageMenuLabel.viewStickerSet,
        (MessageMenuPolicy$IOS() || MessageMenuPolicy$Web(), _) =>
          MessageMenuLabel.viewPack,
      },
      MessageMenuIcons.of(ChromeIconId.stickers),
    ),
    MessageMenuEntry.saveGif => (
      switch (policy) {
        MessageMenuPolicy$Android() ||
        MessageMenuPolicy$Web() => MessageMenuLabel.saveToGifs,
        MessageMenuPolicy$IOS() ||
        MessageMenuPolicy$Desktop() => MessageMenuLabel.saveGif,
      },
      MessageMenuIcons.of(ChromeIconId.gif),
    ),
    MessageMenuEntry.media ||
    MessageMenuEntry.emojiPacks => throw StateError('$entry has no plain row'),
    MessageMenuEntry.edit => (
      MessageMenuLabel.edit,
      MessageMenuIcons.of(ChromeIconId.edit),
    ),
    MessageMenuEntry.pin => (
      MessageMenuLabel.pin,
      MessageMenuIcons.of(ChromeIconId.pin),
    ),
    MessageMenuEntry.forward || MessageMenuEntry.forwardItem => (
      MessageMenuLabel.forward,
      MessageMenuIcons.of(ChromeIconId.forward),
    ),
    MessageMenuEntry.forwardSelected => (
      MessageMenuLabel.forwardSelected,
      MessageMenuIcons.of(ChromeIconId.forward),
    ),
    MessageMenuEntry.cancelSending || MessageMenuEntry.cancelSendingItem => (
      switch (policy) {
        MessageMenuPolicy$Android() ||
        MessageMenuPolicy$Web() => MessageMenuLabel.cancelSending,
        MessageMenuPolicy$IOS() => MessageMenuLabel.cancelSendingTitled,
        MessageMenuPolicy$Desktop() => MessageMenuLabel.cancelUpload,
      },
      MessageMenuIcons.of(ChromeIconId.delete),
    ),
    // Android names the cancel of an edit as the cancel of a send.
    MessageMenuEntry.cancelEditing => (
      switch (policy) {
        MessageMenuPolicy$Android() => MessageMenuLabel.cancelSending,
        MessageMenuPolicy$IOS() => MessageMenuLabel.cancelEditingTitled,
        MessageMenuPolicy$Desktop() ||
        MessageMenuPolicy$Web() => MessageMenuLabel.cancelEditing,
      },
      MessageMenuIcons.of(ChromeIconId.close),
    ),
    MessageMenuEntry.deleteUnsent ||
    MessageMenuEntry.delete ||
    MessageMenuEntry.deleteItem => (
      MessageMenuLabel.delete,
      MessageMenuIcons.of(ChromeIconId.delete),
    ),
    MessageMenuEntry.deleteSelected => (
      MessageMenuLabel.deleteSelected,
      MessageMenuIcons.of(ChromeIconId.delete),
    ),
    MessageMenuEntry.select => (
      MessageMenuLabel.selectMessage,
      MessageMenuIcons.of(ChromeIconId.select),
    ),
    MessageMenuEntry.selectUpTo => (
      MessageMenuLabel.selectUpTo,
      MessageMenuIcons.of(ChromeIconId.selectUpTo),
    ),
    MessageMenuEntry.clearSelection => (
      MessageMenuLabel.clearSelection,
      MessageMenuIcons.of(ChromeIconId.deselect),
    ),
    MessageMenuEntry.logs => (
      MessageMenuLabel.messageLogs,
      MessageMenuIcons.of(ChromeIconId.log),
    ),
  };

  /// Drops rows whose [ChatMessageMenuItem.id] is in [excludeActionIds].
  static List<ChatMessageMenuItem> excluding(
    List<ChatMessageMenuItem> items,
    Iterable<String>? excludeActionIds,
  ) {
    if (excludeActionIds == null) return items;
    final banned = excludeActionIds is Set<String>
        ? excludeActionIds
        : excludeActionIds.toSet();
    if (banned.isEmpty) return items;
    return [
      for (final item in items)
        if (item is! ChatMessageMenuAction || !banned.contains(item.id)) item,
    ];
  }
}
