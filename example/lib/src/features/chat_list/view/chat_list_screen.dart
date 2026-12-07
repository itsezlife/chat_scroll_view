import 'dart:async';

import 'package:chat_scroll_view_example/src/common/models/chat_kind.dart';
import 'package:chat_scroll_view_example/src/common/widgets/glass_header.dart';
import 'package:chat_scroll_view_example/src/features/chat/capabilities/demo_chat_rights.dart';
import 'package:chat_scroll_view_example/src/features/chat/view/chat_page_route.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/widgets/chat_list_tile.dart';
import 'package:chat_ui/chat_ui.dart' show ConnectionStatusLine, HeldOpen;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show ChatSummary, ConnectionStatus;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

/// The page a chat is opened from: a list of chats, each pushing [chat] with
/// a [ChatPageRoute].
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
class ChatListScreen extends StatefulWidget {
  /// Lists [entries]; a tap pushes [chat].
  const ChatListScreen({
    required this.chat,
    this.entries = demoEntries,
    this.connection,
    this.settings,
    this.summaries,
    super.key,
  });

  /// The chats as account sync keeps them: a row whose entry has a summary
  /// here shows its newest message, its time and its unread count. The
  /// rows keep the entries' order. Null shows the entries as they are.
  final ValueListenable<List<ChatSummary>>? summaries;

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

  @override
  void dispose() {
    _opens.dispose();
    super.dispose();
  }

  void _open(ChatListEntry entry) => unawaited(
    _opens.push(
      Navigator.of(context),
      ChatPageRoute<void>(builder: (context) => widget.chat(context, entry)),
    ),
  );

  Widget _list(
    BuildContext context,
    Map<String, ChatSummary> summaries,
  ) => ListView.builder(
    padding: EdgeInsets.only(
      top: MediaQuery.viewPaddingOf(context).top + GlassHeaderMetrics.barHeight,
      bottom: MediaQuery.viewPaddingOf(context).bottom,
    ),
    itemCount: widget.entries.length,
    itemBuilder: (context, index) => ChatListTile(
      key: ChatListScreen.tileKey(index),
      entry: widget.entries[index],
      summary: summaries[widget.entries[index].id],
      onTap: () => _open(widget.entries[index]),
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
              child: switch (widget.summaries) {
                final summaries? => ValueListenableBuilder(
                  valueListenable: summaries,
                  builder: (context, chats, _) => _list(context, {
                    for (final summary in chats) summary.chat.value: summary,
                  }),
                ),
                null => _list(context, const {}),
              },
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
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
                      icon: const Icon(Icons.settings_outlined),
                      onPressed: () => _guard.run(
                        () => Navigator.of(context).push(settings()),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
