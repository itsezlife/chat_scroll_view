import 'dart:async';

import 'package:chat_outbox/chat_outbox.dart'
    show OutgoingStatus, OutgoingStatus$Failed;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatDeliveryMark, ChatListController, SyncChatListDataSource;
import 'package:chat_scroll_view_example/src/common/models/chat_kind.dart';
import 'package:chat_scroll_view_example/src/common/widgets/glass_header.dart';
import 'package:chat_scroll_view_example/src/features/chat/capabilities/demo_chat_rights.dart';
import 'package:chat_scroll_view_example/src/features/chat/view/chat_page_route.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/widgets/chat_list_tile.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatListView, ConnectionStatusLine, HeldOpen;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:collection/collection.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatList, ChatSummary, ConnectionStatus;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

/// The page a chat is opened from: a list of chats, each pushing [chat] with
/// a [ChatPageRoute].
///
/// With account sync ([chatList]) the rows are the chat list's own skin
/// (`ChatListView` over a `SyncChatListDataSource` and a
/// `ChatListController`): the chats the sync keeps,
/// in their order, with their counters, drafts, pinned marks and the marks
/// of the user's own top message (the outbox's clock or failed mark while
/// it holds an unsent message of the chat, [unsentStatusOf]; else sent or
/// read by the others' read mark). A row opens the demo entry of its chat
/// (its kind and rights), or, for a chat the demo has no entry of (a
/// backend's), an entry made from its summary. Without account sync the
/// rows are the demo [entries] as they are.
///
/// Every row opens the same demo chat as its entry's [ChatListEntry.kind]
/// (private, saved messages, group, channel), which weighs what its media
/// download by themselves and the marks of the user's messages
/// follow, and with its entry's [ChatListEntry.rights] (a channel is
/// read only; one group bans some sends, another is in slow mode); the list
/// exists so that a chat opens
/// the way it does in a product, slid in over a page that keeps painting,
/// with the wallpaper and glass scopes above the navigator.
///
/// A chat opens held ([HeldOpen]): it is built at the tap and slides in
/// with its first rows, and taps while one opens open nothing more.
///
/// A long press selects chats; the header then shows how many, a pin that
/// pins or unpins them through [setPinned] (the host's command, which the
/// account's log carries to every device), and a close. A tap on the title
/// scrolls the list to the top.
class ChatListScreen extends StatefulWidget {
  /// Lists [entries]; a tap pushes [chat].
  const ChatListScreen({
    required this.chat,
    this.entries = demoEntries,
    this.connection,
    this.settings,
    this.chatList,
    this.unsentStatusOf,
    this.unsentChanges,
    this.isPinned,
    this.setPinned,
    super.key,
  });

  /// Whether a chat (by its id) is pinned, for the selection's pin action;
  /// null shows no pin action.
  final bool Function(String chatId)? isPinned;

  /// Pins or unpins a chat (by its id): the host's command over the
  /// account; null shows no pin action.
  final void Function(String chatId, {required bool pinned})? setPinned;

  /// The chats as account sync keeps them; null shows the [entries] as
  /// they are.
  final ChatList? chatList;

  /// The status of an unsent message the outbox holds for a chat (by its
  /// id), for the mark of the chat's own top message; null for none.
  final OutgoingStatus? Function(String chatId)? unsentStatusOf;

  /// Notifies when [unsentStatusOf] may answer otherwise.
  final Listenable? unsentChanges;

  /// Key of the settings button, for a test to tap.
  static const ValueKey<String> settingsKey = ValueKey<String>(
    'chat-list-settings',
  );

  /// The connection status the title gives way to while the app is not
  /// online; the title stays without one.
  final ValueListenable<ConnectionStatus>? connection;

  /// Makes the settings page the header's settings button opens; no button
  /// when null.
  final Route<void> Function()? settings;

  /// Builds the chat a row opens, for the row's entry.
  final Widget Function(BuildContext context, ChatListEntry entry) chat;

  /// The rows.
  final List<ChatListEntry> entries;

  /// Key of the row at [index], for a test to tap.
  static ValueKey<String> tileKey(int index) =>
      ValueKey<String>('chat-list-tile-$index');

  /// The rows the demo shows.
  static const List<ChatListEntry> demoEntries = [
    ChatListEntry(
      id: 'design-review',
      title: 'Design review',
      preview: 'The wallpaper moves on send now',
      time: '14:02',
      color: Color(0xFF5E9E8A),
    ),
    ChatListEntry(
      id: 'ada',
      title: 'Ada',
      preview: 'Sent a sticker',
      time: '13:47',
      color: Color(0xFF8A6AA6),
      kind: ChatKind.privateChat,
    ),
    ChatListEntry(
      id: 'saved',
      title: 'Saved Messages',
      preview: 'Notes to self',
      time: '13:31',
      color: Color(0xFF5A8FD6),
      kind: ChatKind.savedMessages,
    ),
    ChatListEntry(
      id: 'moderated',
      title: 'Moderated group',
      preview: 'Photos and stickers are off for you',
      time: '13:20',
      color: Color(0xFFA66A6A),
      rights: DemoChatRights.banned,
    ),
    ChatListEntry(
      id: 'slow-lane',
      title: 'Slow lane',
      preview: 'One message every 30 seconds',
      time: '12:41',
      color: Color(0xFF6A9EA6),
      rights: DemoChatRights.slowMode,
    ),
    ChatListEntry(
      id: 'release-train',
      title: 'Release train',
      preview: 'Profile build is up on the device',
      time: '12:10',
      color: Color(0xFFA6866A),
      kind: ChatKind.channel,
    ),
    ChatListEntry(
      id: 'grace',
      title: 'Grace',
      preview: 'See you tomorrow',
      time: 'Yesterday',
      color: Color(0xFF6A8AA6),
      kind: ChatKind.privateChat,
    ),
    ChatListEntry(
      id: 'perf-notes',
      title: 'Perf notes',
      preview: 'p99 raster under budget on open',
      time: 'Mon',
      color: Color(0xFF6AA67A),
      kind: ChatKind.channel,
    ),
  ];

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  /// The chats this list opens, one at a time.
  final HeldOpen _opens = HeldOpen();

  /// One page from the header at a time.
  final HeaderTapGuard _guard = HeaderTapGuard();

  /// The chat list's data and controller, with account sync.
  SyncChatListDataSource? _data;
  ChatListController? _controller;

  @override
  void initState() {
    super.initState();
    if (widget.chatList case final list?) {
      final data = _data = SyncChatListDataSource(list);
      _controller = ChatListController(
        onOpen: (summary) => _open(_entryOf(summary)),
      )..addSelectionListener(_onSelection);
      unawaited(data.load());
    }
  }

  void _onSelection(Set<CachedChatId> _) => setState(() {});

  @override
  void dispose() {
    _controller?.dispose();
    _data?.dispose();
    _opens.dispose();
    super.dispose();
  }

  Future<void>? _open(ChatListEntry entry) => _opens.push(
    Navigator.of(context),
    ChatPageRoute<void>(builder: (context) => widget.chat(context, entry)),
  );

  // The demo entry of [summary]'s chat, or one made from the summary.
  ChatListEntry _entryOf(ChatSummary summary) =>
      widget.entries.firstWhereOrNull(
        (entry) => entry.id == summary.chat.value,
      ) ??
      ChatListEntry.ofSummary(summary);

  EdgeInsets _padding(BuildContext context) => EdgeInsets.only(
    top: MediaQuery.viewPaddingOf(context).top + GlassHeaderMetrics.barHeight,
    bottom: MediaQuery.viewPaddingOf(context).bottom,
  );

  Widget _entries(BuildContext context) => ListView.builder(
    padding: _padding(context),
    itemCount: widget.entries.length,
    itemBuilder: (context, index) => ChatListTile(
      key: ChatListScreen.tileKey(index),
      entry: widget.entries[index],
      onTap: () => unawaited(_open(widget.entries[index])),
    ),
  );

  Widget _synced(
    BuildContext context,
    SyncChatListDataSource data,
    ChatListController controller,
  ) => ListenableBuilder(
    listenable: widget.unsentChanges ?? const _Silent(),
    builder: (context, _) => ChatListView(
      dataSource: data,
      controller: controller,
      padding: _padding(context),
      deliveryOf: switch (widget.unsentStatusOf) {
        final unsentOf? => (summary) => switch (unsentOf(summary.chat.value)) {
          OutgoingStatus$Failed() => ChatDeliveryMark.failed,
          null => null,
          _ => ChatDeliveryMark.sending,
        },
        null => null,
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    final titleStyle = base.copyWith(
      fontSize: 17.5,
      fontWeight: FontWeight.w600,
      color: palette.onSurface,
    );
    const title = Text('Chats');
    return Scaffold(
      body: ChromeTextRoot(
        child: Stack(
          children: [
            Positioned.fill(
              child: switch ((_data, _controller)) {
                (final data?, final controller?) => _synced(
                  context,
                  data,
                  controller,
                ),
                _ => _entries(context),
              },
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: switch (_controller) {
                final controller? when controller.selecting => _selectionBar(
                  controller,
                  titleStyle,
                ),
                _ => _titleBar(titleStyle, title),
              },
            ),
          ],
        ),
      ),
    );
  }

  // The header while chats are selected: their count, the pin, the close.
  Widget _selectionBar(ChatListController controller, TextStyle titleStyle) {
    final selected = controller.selected;
    final isPinned = widget.isPinned;
    final setPinned = widget.setPinned;
    // Pin unless every selected chat is pinned already: the action offered
    // is the one that applies to all of them.
    final pin = switch (isPinned) {
      final isPinned? => !selected.every((chat) => isPinned(chat.value)),
      null => true,
    };
    return GlassHeaderBar(
      leading: GlassHeaderButton(
        label: 'Cancel',
        icon: const ChromeIcon(ChromeIconId.close),
        onPressed: controller.clearSelection,
      ),
      title: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Text('${selected.length}', style: titleStyle),
      ),
      actions: [
        if (setPinned != null)
          GlassHeaderButton(
            label: pin ? 'Pin' : 'Unpin',
            lone: true,
            icon: const ChromeIcon(ChromeIconId.pin),
            onPressed: () {
              for (final chat in selected) {
                setPinned(chat.value, pinned: pin);
              }
              controller.clearSelection();
            },
          ),
      ],
    );
  }

  Widget _titleBar(TextStyle titleStyle, Widget title) => Builder(
    builder: (context) => ChatListTitleTap(
      onTap: _controller?.scrollToTop,
      child: GlassHeaderBar(
        title: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: DefaultTextStyle.merge(
            style: titleStyle,
            child: switch (widget.connection) {
              final status? => ConnectionStatusLine(
                status: status,
                // The title's style, for the status as for the
                // title.
                style: titleStyle,
                child: title,
              ),
              null => title,
            },
          ),
        ),
        actions: [
          if (widget.settings case final settings?)
            GlassHeaderButton(
              key: ChatListScreen.settingsKey,
              label: 'Settings',
              lone: true,
              icon: const ChromeIcon(ChromeIconId.settings),
              onPressed: () =>
                  _guard.run(() => Navigator.of(context).push(settings())),
            ),
        ],
      ),
    ),
  );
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

// A listenable that never notifies, for a list without an outbox to follow.
final class _Silent implements Listenable {
  const _Silent();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
