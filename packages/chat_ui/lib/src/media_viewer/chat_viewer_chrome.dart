import 'package:chat_ui/src/media_viewer/chat_media_gallery.dart';
import 'package:chat_ui/src/media_viewer/chat_media_history.dart';
import 'package:chat_ui/src/media_viewer/chat_viewer_menu.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeIcon, ChromeIconId;
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart' show MediaItemAction;
import 'package:mpx_ui/mpx_ui.dart';

/// An action the chat's viewer offers on an item.
enum ChatViewerAction {
  /// Forward the message the item is in.
  forward,

  /// Delete the message the item is in.
  delete,

  /// Save the item where its kind's save entry saves.
  save,

  /// Share the item out of the chat.
  share,
}

/// The chat viewer's chrome over a [ChatMediaGallery]: what it says about
/// the entry at each index (its message's sender, date and caption), the
/// actions of that entry, and the strip of its message's pictures.
///
/// Each part reads the gallery when it builds, so a page that changes
/// message changes its chrome with it, and a gallery that grows or moves
/// is followed.
abstract final class ChatViewerChrome {
  /// The chrome over [gallery]: [dateOf] writes an entry's date under its
  /// sender (none when null), [actionsOf] gives an entry's actions (none
  /// when null).
  ///
  /// The strip shows the pictures of the message shown, not the whole
  /// chat's.
  ///
  /// Every icon of the viewer is a chrome icon (back, more, settings, the
  /// video's play and pause, and each action's), so the chrome icon
  /// registry in scope draws them in the viewer's foreground colour at the
  /// size the viewer gives each, and a host restyles them with the chat's
  /// other icons.
  ///
  /// The overflow menu and the video settings open in [presentMenu]: the
  /// classic dark popup ([ChatViewerMenu.present]) unless a host gives its
  /// own.
  static ViewerChrome of(
    ChatMediaGallery gallery, {
    String Function(DateTime date)? dateOf,
    List<ViewerAction> Function(ChatMediaEntry entry)? actionsOf,
    ViewerMenuPresenter presentMenu = ChatViewerMenu.present,
  }) => ViewerChrome(
    presentMenu: presentMenu,
    title: (context, index, item) => switch (gallery.entryAt(index)) {
      final entry? => Text(entry.sender),
      null => null,
    },
    subtitle: switch (dateOf) {
      final dateOf? => (context, index, item) => switch (gallery.entryAt(
        index,
      )) {
        final entry? => Text(dateOf(entry.date)),
        null => null,
      },
      null => null,
    },
    caption: (context, index, item) => switch (gallery.entryAt(index)) {
      ChatMediaEntry(caption: final caption?) when caption.isNotEmpty => Text(
        caption,
      ),
      _ => null,
    },
    thumbnails: true,
    groupOf: gallery.groupOf,
    // No counter while the list's count is not known.
    showsCounter: (_) => gallery.counted,
    actions: switch (actionsOf) {
      final actionsOf? => (index, item) => switch (gallery.entryAt(index)) {
        final entry? => actionsOf(entry),
        null => const [],
      },
      null => null,
    },
    backIcon: const ChromeIcon(ChromeIconId.back),
    moreIcon: const ChromeIcon(ChromeIconId.more),
    settingsIcon: const ChromeIcon(ChromeIconId.settings),
    playIcon: const ChromeIcon(ChromeIconId.play),
    pauseIcon: const ChromeIcon(ChromeIconId.pause),
  );

  /// The chrome icon of [action].
  static ChromeIconId iconOf(ChatViewerAction action) => switch (action) {
    ChatViewerAction.forward => ChromeIconId.forward,
    ChatViewerAction.delete => ChromeIconId.delete,
    ChatViewerAction.save => ChromeIconId.save,
    ChatViewerAction.share => ChromeIconId.share,
  };

  /// The viewer's actions on [item]: Forward and Delete in the bar where
  /// the chat allows them ([canForward], [canDelete]), then the save entry
  /// saying [saveLabel] (none when null: protection denies the save) and
  /// Share where [allowed] (the item's `MediaItemAction.allowedItemActions`)
  /// has it, in the menu. Each reaches [onAction] with the item.
  static List<ViewerAction> actionsFor(
    MediaItem item, {
    required Set<MediaItemAction> allowed,
    required bool canForward,
    required bool canDelete,
    required void Function(MediaItem item, ChatViewerAction action) onAction,
    String? saveLabel,
  }) {
    ViewerAction of(ChatViewerAction action, String label) => ViewerAction(
      label: label,
      icon: ChromeIcon(iconOf(action)),
      inBar:
          action == ChatViewerAction.forward ||
          action == ChatViewerAction.delete,
      onSelected: (_) => onAction(item, action),
    );
    return [
      if (canForward) of(ChatViewerAction.forward, 'Forward'),
      if (canDelete) of(ChatViewerAction.delete, 'Delete'),
      if (saveLabel case final label?) of(ChatViewerAction.save, label),
      if (allowed.contains(MediaItemAction.share))
        of(ChatViewerAction.share, 'Share'),
    ];
  }
}
