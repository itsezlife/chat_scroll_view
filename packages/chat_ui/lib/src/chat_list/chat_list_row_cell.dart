import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatDeliveryMark, ChatListRow;
import 'package:chat_ui/src/chat_list/chat_avatar.dart';
import 'package:chat_ui/src/chat_list/chat_list_cell.dart';
import 'package:chat_ui/src/chat_list/chat_list_cell_style.dart';
import 'package:chat_ui/src/chat_list/chat_list_check.dart';
import 'package:chat_ui/src/chat_list/chat_list_date.dart';
import 'package:chat_ui/src/chat_list/chat_list_marks.dart';
import 'package:chat_ui/src/chat_list/chat_list_preview_line.dart';
import 'package:chat_ui/src/chat_list/chat_list_preview_text.dart';
import 'package:chat_ui/src/presence/chat_activity_text.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// How a row's date reads: [date] seen at [now], in [strings]' words.
/// [ChatListDateForm.text] is the default rule.
typedef ChatListDateText =
    String Function(
      ChatListStrings strings,
      DateTime date,
      DateTime now, {
      required bool use24h,
    });

/// The [ChatListCell] of one chat, from its [row]: the default look
/// and words.
///
/// Presence is read beside the row, not from it (it changes every few
/// seconds; the row does not): [activity] shows a send action in the
/// preview's place, in the activity colour, and is what assistive
/// technology reads instead of the preview; [online] shows the online dot
/// and adds the spoken "online" after the title.
class ChatListRowCell extends StatelessWidget {
  /// The cell of [row], dated at [now].
  const ChatListRowCell({
    required this.row,
    required this.now,
    this.style = ChatListCellStyle.$Android,
    this.growth,
    this.dateText = ChatListDateForm.text,
    this.avatarBuilder,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.reordering = false,
    this.saved = false,
    this.activity,
    this.online,
    super.key,
  });

  /// The send action shown in the preview's place; null for none.
  final ChatActivityLabel? activity;

  /// Whether the chat's user is online; null for a chat that never shows
  /// the dot.
  final bool? online;

  /// Whether the chat is the user's own saved chat: its avatar is the
  /// bookmark on the saved gradient, never the host's picture.
  final bool saved;

  /// What the row shows.
  final ChatListRow row;

  /// The present, for the date's form.
  final DateTime now;

  /// The look.
  final ChatListCellStyle style;

  /// The lines' growth under the text scale; null to measure it.
  final ChatListLineGrowth? growth;

  /// How the date reads.
  final ChatListDateText dateText;

  /// The host's picture over the placeholder; null for the placeholder.
  final ChatAvatarBuilder? avatarBuilder;

  /// What a tap does.
  final VoidCallback? onTap;

  /// What a long press does.
  final VoidCallback? onLongPress;

  /// Whether the chat is selected: the check over the avatar.
  final bool selected;

  /// Whether the list is selecting, so a pinned chat shows its reorder
  /// handle.
  final bool reordering;

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.chatListOf(context);
    final tokens = ChromeThemeScope.chatListOf(context);
    final summary = row.summary;
    final previewStyle = style.previewStyle(
      ChromeTypography.of(context),
      tokens.preview,
    );
    final line = ChatListPreviewLine.of(row, strings);
    final use24h = MediaQuery.alwaysUse24HourFormatOf(context);
    final date = switch (row.date) {
      final date? => dateText(strings, date, now, use24h: use24h),
      null => null,
    };
    final placeholder = ChatAvatar(
      chat: summary.chat,
      title: summary.title,
      size: style.avatarSize,
      textSize: style.avatarTextSize,
      saved: saved,
      avatarVersion: summary.avatarVersion,
      // The row's own builder, when given, draws the picture instead of
      // the scope's.
      picture: avatarBuilder == null,
    );
    final badges = ChatListBadges(
      unread: row.unreadCount,
      dot: row.markedUnread,
      mentioned: row.mentioned,
      // The user's own saved chat never shows the heart.
      reacted: row.reacted && !saved,
      failed: row.failed,
      muted: row.muted,
    );
    return ChatListCell(
      style: style,
      growth: growth,
      avatar: ChatListSelectedCheck(
        selected: selected,
        child: switch (avatarBuilder) {
          final build? when !saved => build(
            context,
            summary.chat,
            summary.avatarVersion,
            placeholder,
          ),
          _ => placeholder,
        },
      ),
      title: summary.title,
      muted: row.muted,
      preview: ChatListPreviewText(line: line, style: previewStyle),
      activity: switch (activity) {
        final label? => ChatActivityText(
          label: label,
          color: tokens.activity,
          style: previewStyle,
          placement: ChatActivityPlacement.row,
        ),
        null => null,
      },
      message: summary.topMessage?.id,
      online: online,
      date: date,
      pinned: row.pinned,
      reordering: reordering,
      delivery: row.delivery,
      badges: badges,
      subject: summary.chat,
      onTap: onTap,
      onLongPress: onLongPress,
      semanticLabel: [
        summary.title,
        if (online ?? false) ChromeStringsScope.presenceOf(context).onlineLabel,
        if (row.muted) strings.muted,
        if (row.pinned && style.pinnedMark) strings.pinned,
        activity?.text ?? line.plainText(),
        ?date,
        if (style.deliveryMarks)
          ?switch (row.delivery) {
            ChatDeliveryMark.sending => strings.sending,
            ChatDeliveryMark.sent => strings.sent,
            ChatDeliveryMark.read => strings.read,
            ChatDeliveryMark.failed => strings.failed,
            ChatDeliveryMark.none => null,
          },
        if (style.badges && badges.unread > 0) strings.unread(badges.unread),
        if (style.badges && badges.dot) strings.markedUnread,
        if (style.badges && badges.mentioned) strings.mentioned,
        if (style.badges && badges.reacted) strings.reacted,
      ].where((part) => part.isNotEmpty).join(', '),
    );
  }
}

/// The archive row: the archived chats summed up in one [ChatListCell].
///
/// Its title is the archive's, its preview the archived chats' titles in
/// order (the unread ones bold), its date the newest of theirs, and its
/// badge their unread count summed, always grey.
class ChatListArchiveCell extends StatelessWidget {
  /// The row of [chats], dated at [now].
  const ChatListArchiveCell({
    required this.chats,
    required this.now,
    this.style = ChatListCellStyle.$Android,
    this.growth,
    this.dateText = ChatListDateForm.text,
    this.onTap,
    super.key,
  });

  /// The archived chats, in order.
  final List<ChatSummary> chats;

  /// The present, for the date's form.
  final DateTime now;

  /// The look.
  final ChatListCellStyle style;

  /// The lines' growth under the text scale; null to measure it.
  final ChatListLineGrowth? growth;

  /// How the date reads.
  final ChatListDateText dateText;

  /// What a tap does.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.chatListOf(context);
    final tokens = ChromeThemeScope.chatListOf(context);
    final unread = chats.fold(0, (sum, chat) => sum + chat.unreadCount);
    final newest = [
      for (final chat in chats) ?ChatListRow.of(chat).date,
    ].fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    final date = switch (newest) {
      final date? => dateText(
        strings,
        date,
        now,
        use24h: MediaQuery.alwaysUse24HourFormatOf(context),
      ),
      null => null,
    };
    // The titles past what one line can hold never show: stop early.
    final shown = chats.take(20).toList();
    return ChatListCell(
      style: style,
      growth: growth,
      avatar: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: tokens.archiveAvatar,
        ),
        child: Center(
          child: ChromeIcon(
            ChromeIconId.archive,
            size: ChatListMarks.archive,
            color: tokens.onAvatar,
          ),
        ),
      ),
      title: strings.archivedChats,
      preview: Text.rich(
        TextSpan(
          children: [
            for (var i = 0; i < shown.length; i++)
              TextSpan(
                text: i == 0 ? shown[i].title : ', ${shown[i].title}',
                style: shown[i].unreadCount > 0 || shown[i].markedUnread
                    ? TextStyle(
                        color: tokens.title,
                        fontWeight: FontWeight.w500,
                      )
                    : null,
              ),
          ],
        ),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style.previewStyle(ChromeTypography.of(context), tokens.preview),
      ),
      date: date,
      badges: ChatListBadges(unread: unread, muted: true),
      onTap: onTap,
      semanticLabel: [
        strings.archivedChats,
        shown.map((chat) => chat.title).join(', '),
        ?date,
        if (unread > 0) strings.unread(unread),
      ].join(', '),
    );
  }
}
