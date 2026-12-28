import 'dart:async';

import 'package:chat_ui/src/media_viewer/chat_media_gallery.dart';
import 'package:chat_ui/src/media_viewer/chat_media_history.dart';
import 'package:chat_ui/src/media_viewer/chat_viewer_icons.dart';
import 'package:chat_ui/src/media_viewer/chat_viewer_menu.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show
        AnimatedChromeGlyph,
        ChromeGlyphTiming,
        ChromeIcon,
        ChromeIconId,
        ChromeInk,
        ChromePlayPauseGlyph,
        ChromePlayPauseGlyphState;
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

  /// Close the viewer and show the message the item is in, in the chat.
  showInChat,

  /// Close the viewer and answer the message the item is in.
  reply;

  /// Whether the action leaves the viewer: it closes before the host's
  /// handler runs, so what the action does in the chat is seen.
  bool get closesViewer => this == showInChat || this == reply;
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
  /// The viewer's icons are chrome icons (back, more, settings and each
  /// action's), so the chrome icon registry in scope draws them in the
  /// viewer's foreground colour at the size the viewer gives each, and a
  /// host restyles them with the chat's other icons. The video's play
  /// button morphs between play and pause ([playPauseGlyph]); the settings
  /// button carries the speed playing in a badge that rolls as it changes
  /// ([ChatViewerSettingsIcon]).
  ///
  /// The overflow menu and the video settings open in [presentMenu]: the
  /// classic dark popup ([ChatViewerMenu.present]) unless a host gives its
  /// own. The top bar's buttons press with [barButton]: the platform's
  /// press feedback in a light circle ([inkBarButton]) unless a host gives
  /// its own.
  static ViewerChrome of(
    ChatMediaGallery gallery, {
    String Function(DateTime date)? dateOf,
    List<ViewerAction> Function(ChatMediaEntry entry)? actionsOf,
    ViewerMenuPresenter presentMenu = ChatViewerMenu.present,
    ViewerBarButtonBuilder barButton = inkBarButton,
  }) => ViewerChrome(
    presentMenu: presentMenu,
    barButton: barButton,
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
    settingsIconOf: (context, speed) => ChatViewerSettingsIcon(speed: speed),
    playIcon: const ChromeIcon(ChromeIconId.play),
    pauseIcon: const ChromeIcon(ChromeIconId.pause),
    playPauseIcon: (context, {required playing}) => AnimatedChromeGlyph(
      glyph: playPauseGlyph,
      state: playing
          ? ChromePlayPauseGlyphState.pause
          : ChromePlayPauseGlyphState.play,
    ),
  );

  /// The colour of a top bar button's press: white at a quarter, which
  /// reads on the dark bar.
  static const Color barButtonInk = Color(0x40FFFFFF);

  /// The radius of the circle a top bar button's press fills, around the
  /// button's centre: 40 across in the bar's 56 square.
  static const double barButtonInkRadius = 20;

  /// A top bar button that answers a press with the platform's feedback
  /// ([ChromeInk]) in a circle of [barButtonInkRadius] in [barButtonInk];
  /// the viewer's [ViewerChrome.barButton] seam.
  static Widget inkBarButton(BuildContext context, ViewerBarButton button) =>
      ChromeInk(
        color: barButtonInk,
        circleRadius: barButtonInkRadius,
        onTap: button.onTap,
        child: SizedBox.square(dimension: button.extent, child: button.child),
      );

  /// The play button's glyph: the play triangle turning into the pause bars
  /// and back over 200 ms.
  static const ChromePlayPauseGlyph playPauseGlyph = ChromePlayPauseGlyph(
    motion: ChromeGlyphTiming.playPauseQuick,
  );

  /// The icon of [action]: a chrome icon, or the viewer's own glyph where
  /// the stock icons have none ([ChatViewerGlyph]).
  static Widget iconOf(ChatViewerAction action) => switch (action) {
    ChatViewerAction.forward => const ChromeIcon(ChromeIconId.forward),
    ChatViewerAction.delete => const ChromeIcon(ChromeIconId.delete),
    ChatViewerAction.save => const ChromeIcon(ChromeIconId.save),
    ChatViewerAction.share => const ChromeIcon(ChromeIconId.share),
    ChatViewerAction.reply => const ChromeIcon(ChromeIconId.reply),
    ChatViewerAction.showInChat => ChatViewerGlyph.message.icon,
  };

  /// The viewer's actions on [item], as the media viewer of a chat has
  /// them: Forward in the bar where the chat allows it ([canForward]); in
  /// the menu the save entry saying [saveLabel] (none when null: protection
  /// denies the save), a gap, then Show in chat ([canShowInChat]), Reply
  /// ([canReply]: the chat lets the user write), Edit saying [editLabel] where
  /// the item may be edited ([onEdit]), Share where [allowed] (the
  /// item's `MediaItemAction.allowedItemActions`) has it, and Delete where
  /// the chat allows it ([canDelete]). Each reaches [onAction] with the
  /// item; Show in chat and Reply close the viewer first
  /// ([ChatViewerAction.closesViewer]). Edit reaches [onEdit] with the open
  /// viewer: the host edits over it, and closes it (`closeViewer`) once the
  /// item is another one.
  static List<ViewerAction> actionsFor(
    MediaItem item, {
    required Set<MediaItemAction> allowed,
    required bool canForward,
    required bool canDelete,
    required void Function(MediaItem item, ChatViewerAction action) onAction,
    String? saveLabel,
    String editLabel = 'Edit',
    FutureOr<void> Function(MediaItem item, ViewerActionRequest request)?
    onEdit,
    bool canShowInChat = false,
    bool canReply = false,
  }) {
    ViewerAction of(
      ChatViewerAction action,
      String label, {
      bool endsGroup = false,
    }) => ViewerAction(
      label: label,
      icon: iconOf(action),
      inBar: action == ChatViewerAction.forward,
      endsGroup: endsGroup,
      onSelected: (request) async {
        if (action.closesViewer) await request.closeViewer();
        onAction(item, action);
      },
    );
    return [
      if (canForward) of(ChatViewerAction.forward, 'Forward'),
      if (saveLabel case final label?)
        of(ChatViewerAction.save, label, endsGroup: true),
      if (canShowInChat) of(ChatViewerAction.showInChat, 'Show in chat'),
      if (canReply) of(ChatViewerAction.reply, 'Reply'),
      if (onEdit != null)
        ViewerAction(
          label: editLabel,
          icon: const ChromeIcon(ChromeIconId.edit),
          onSelected: (request) => onEdit(item, request),
        ),
      if (allowed.contains(MediaItemAction.share))
        of(ChatViewerAction.share, 'Share'),
      if (canDelete) of(ChatViewerAction.delete, 'Delete'),
    ];
  }
}
