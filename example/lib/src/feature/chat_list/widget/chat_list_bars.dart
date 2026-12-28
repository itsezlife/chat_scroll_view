import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatListScope;
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/widget/glass_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/controller/chat_list_session.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_ui/chat_ui.dart' show ConnectionStatusLine;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show ChatFolder;
import 'package:flutter/widgets.dart';

/// The chat list's bar with chats selected: the close, how many, and the
/// commands on them in the form that applies to all of them.
class ChatListSelectionBar extends StatelessWidget {
  /// The bar of [session]'s selection, moved by [motion]; what a command
  /// came to goes to [onOutcome].
  const ChatListSelectionBar({
    required this.session,
    required this.motion,
    required this.onOutcome,
    super.key,
  });

  /// The page whose chats are selected.
  final ChatListSession session;

  /// The header over time.
  final ChatListHeaderMotion motion;

  /// Shows what a command came to.
  final ValueChanged<ChatListOutcome> onOutcome;

  // The commands grow in from a tenth of their height as the selection
  // starts.
  Widget _grown(Widget cell) => Transform(
    alignment: Alignment.center,
    transform: Matrix4.diagonal3Values(1, motion.selectionCells, 1),
    child: cell,
  );

  @override
  Widget build(BuildContext context) {
    final controller = session.controller;
    final commands = session.actions;
    final ChatListStrings(actions: strings, :header) =
        ChromeStringsScope.chatListOf(context);
    final offered = commands.offered;
    return ChatListHeaderBar(
      leading: ChatListHeaderCell(
        label: strings.clearSelection,
        icon: const ChromeIcon(ChromeIconId.close),
        extent: ChatListHeaderMetrics.backExtent,
        // The same as the system's back: the list's back ends the selection.
        onPressed: controller.back,
      ),
      // The count rolls digit by digit as it changes, down as it grows and
      // up as it shrinks; it shows still as the selection starts (this bar
      // is built anew then).
      title: ChromeNumberText(
        key: ChatListScreen.selectedCountKey,
        number: controller.selected.length,
        style: ChatListHeaderBar.titleStyleOf(
          context,
          ChatListHeaderMetrics.countSize,
        ),
      ),
      actions: [
        _grown(
          ChatListHeaderCell(
            key: ChatListScreen.actionKey('pin'),
            label: offered.pin ? strings.pin : strings.unpin,
            icon: const ChromeIcon(ChromeIconId.pin),
            onPressed: () => onOutcome(commands.pinSelected()),
          ),
        ),
        _grown(
          ChatListHeaderCell(
            key: ChatListScreen.actionKey('mute'),
            label: offered.mute ? strings.mute : strings.unmute,
            icon: ChromeIcon(
              offered.mute ? ChromeIconId.mute : ChromeIconId.unmute,
            ),
            onPressed: () => onOutcome(commands.muteSelected()),
          ),
        ),
        _grown(
          ChatListHeaderCell(
            key: ChatListScreen.actionKey('delete'),
            label: strings.delete,
            icon: const ChromeIcon(ChromeIconId.delete),
            onPressed: () => onOutcome(commands.deleteSelected()),
          ),
        ),
        ChromeMenuAnchor(
          look: const GlassMenuLook(),
          entries: () => _more(context),
          child: ChromeMenuTrigger(
            child: Builder(
              builder: (context) => _grown(
                ChatListHeaderCell(
                  key: ChatListScreen.actionKey('more'),
                  label: header.moreOptions,
                  icon: const ChromeIcon(ChromeIconId.more),
                  onPressed: () =>
                      unawaited(ChromeMenuAnchor.of(context).open()),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<ChromeMenuEntry> _more(BuildContext context) {
    final commands = session.actions;
    final offered = commands.offered;
    final ChatListStrings(actions: strings, :folders) =
        ChromeStringsScope.chatListOf(context);
    return [
      if (offered.archive case final archive?)
        ChromeMenuEntry.action(
          id: 'archive',
          icon: ChromeIcon(
            archive ? ChromeIconId.archive : ChromeIconId.unarchive,
          ),
          label: archive ? strings.archive : strings.unarchive,
          onSelected: () => onOutcome(commands.archiveSelected()),
        ),
      if (session.hasFolders)
        ChromeMenuEntry.page(
          id: 'add-to-folder',
          icon: const ChromeIcon(ChromeIconId.folder),
          label: folders.addToFolder,
          backLabel: context.l10n.actionBack,
          entries: [
            for (final folder in session.data.filters.all)
              ChromeMenuEntry.action(
                id: 'folder-${folder.id.value}',
                label: folder.title,
                onSelected: () => onOutcome(commands.addSelectedTo(folder)),
              ),
          ],
        ),
      ChromeMenuEntry.action(
        id: 'read',
        icon: ChromeIcon(
          offered.markRead ? ChromeIconId.markRead : ChromeIconId.markUnread,
        ),
        label: offered.markRead ? strings.markAsRead : strings.markAsUnread,
        onSelected: () => onOutcome(commands.markSelected()),
      ),
    ];
  }
}

/// The chat list's bar with its title: a back on the archive's page, the
/// title (or the connection's state in its place), a tap on it scrolling the
/// list to the top; at the end the search cell once the field has gone, the
/// settings and the hidden archive's menu. The tabs' edit mode trades them
/// for "Done".
class ChatListTitleBar extends StatelessWidget {
  /// The bar of [session]'s page, moved by [motion].
  const ChatListTitleBar({
    required this.session,
    required this.motion,
    required this.archivePulls,
    this.onSettings,
    super.key,
  });

  /// The page.
  final ChatListSession session;

  /// The header over time.
  final ChatListHeaderMotion motion;

  /// Whether a hidden archive comes back with a pull here; else it is in
  /// the bar's menu.
  final bool archivePulls;

  /// Opens the settings; no button when null.
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.chatListOf(context);
    final style = ChatListHeaderBar.titleStyleOf(
      context,
      ChatListHeaderMetrics.titleSize,
    );
    final title = Text(
      session.isArchive ? strings.archivedChats : strings.header.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final header = motion;
    final menu = header.cells > 0 ? _menu(context) : null;
    return ChatListHeaderBar(
      leading: session.isArchive
          ? ChatListHeaderCell(
              key: ChatListScreen.archiveBackKey,
              label: context.l10n.actionBack,
              icon: const HeaderBackArrow(),
              extent: ChatListHeaderMetrics.backExtent,
              onPressed: () => unawaited(AppNavigator.back(context)),
            )
          : null,
      title: ChatListTitleTap(
        onTap: session.controller.scrollToTop,
        child: DefaultTextStyle.merge(
          style: style,
          child: ConnectionStatusLine(
            status: session.dependencies.connection,
            // The title's style, for the status as for the title.
            style: style,
            child: title,
          ),
        ),
      ),
      actions: [
        if (header.searchCell > 0)
          ChatListHeaderCell(
            key: ChatListScreen.searchKey,
            label: strings.header.search,
            icon: const ChromeIcon(ChromeIconId.search),
            shown: header.searchCell,
            // No chat search yet: the cell holds its place, inert.
            onPressed: null,
          ),
        if (onSettings case final onSettings? when header.cells > 0)
          ChatListHeaderCell(
            key: ChatListScreen.settingsKey,
            label: strings.header.settings,
            icon: const ChromeIcon(ChromeIconId.settings),
            shown: header.cells,
            onPressed: onSettings,
          ),
        // The overflow is the bar's last cell.
        ?menu,
      ],
      overlay: header.done > 0
          ? ChatListHeaderDone(
              key: ChatListScreen.doneKey,
              label: strings.folders.done,
              opacity: header.done,
              onPressed: session.endEditing,
            )
          : null,
    );
  }

  // The header's menu while a hidden archive has moved into it (no pull
  // here): the archive, with its unread chats.
  Widget? _menu(BuildContext context) {
    final controller = session.pages.controllerOf(ChatListScope.main);
    if (controller == null || !session.archiveRow.isHidden || archivePulls) {
      return null;
    }
    final archived = session.data.chatsIn(ChatFolder.archive);
    if (archived.isEmpty) return null;
    final unread = archived
        .where((chat) => chat.unreadCount > 0 || chat.markedUnread)
        .length;
    final strings = ChromeStringsScope.chatListOf(context);
    return ChromeMenuAnchor(
      look: const GlassMenuLook(),
      entries: () => [
        ChromeMenuEntry.action(
          id: 'archive',
          icon: const ChromeIcon(ChromeIconId.archive),
          label: strings.archivedChats,
          detail: unread > 0 ? '$unread' : null,
          onSelected: controller.openArchive,
        ),
        ChromeMenuEntry.action(
          id: 'archive-pin',
          icon: const ChromeIcon(ChromeIconId.pin),
          label: strings.archive.pin,
          onSelected: controller.pinArchive,
        ),
      ],
      child: ChromeMenuTrigger(
        child: Builder(
          builder: (context) => ChatListHeaderCell(
            key: ChatListScreen.headerMenuKey,
            label: strings.header.moreOptions,
            icon: const ChromeIcon(ChromeIconId.more),
            shown: motion.cells,
            onPressed: () => unawaited(ChromeMenuAnchor.of(context).open()),
          ),
        ),
      ),
    );
  }
}

/// A tap on the header's title, which scrolls the chat list to the top.
class ChatListTitleTap extends StatelessWidget {
  /// [child], calling [onTap] on a tap.
  const ChatListTitleTap({required this.child, this.onTap, super.key});

  /// The header.
  final Widget child;

  /// What the tap does.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onTap: onTap,
    child: child,
  );
}
