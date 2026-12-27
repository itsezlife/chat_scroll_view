import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatDeliveryMark, ChatListRow;
import 'package:chat_ui/src/chat_list/chat_avatar.dart';
import 'package:chat_ui/src/chat_list/chat_list_cell.dart';
import 'package:chat_ui/src/chat_list/chat_list_cell_style.dart';
import 'package:chat_ui/src/chat_list/chat_list_check.dart';
import 'package:chat_ui/src/chat_list/chat_list_date.dart';
import 'package:chat_ui/src/chat_list/chat_list_online_dot.dart';
import 'package:chat_ui/src/chat_list/chat_list_preview_line.dart';
import 'package:chat_ui/src/chat_list/chat_list_preview_text.dart';
import 'package:chat_ui/src/presence/chat_activity_text.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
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
    this.dropTarget = false,
    this.saved = false,
    this.namesViewOnce = true,
    this.activity,
    this.online,
    super.key,
  });

  /// Whether a voice message or a round video that can be opened once is
  /// named as such.
  final bool namesViewOnce;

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

  /// The present, for the date's form and for what stays for some seconds
  /// once it was opened.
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

  /// Whether the row is lit for the files dragged over it.
  final bool dropTarget;

  Widget _withOnline(Widget picture) => switch (online) {
    final online? => ChatListOnlineDot(online: online, child: picture),
    null => picture,
  };

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.chatListOf(context);
    final tokens = ChromeThemeScope.chatListOf(context);
    final summary = row.summary;
    final previewStyle = style.previewStyle(
      ChromeTypography.of(context),
      tokens.preview,
    );
    final line = ChatListPreviewLine.of(
      row,
      strings,
      now: now,
      namesViewOnce: namesViewOnce,
    );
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
      // The online dot belongs to the picture; the selection's check is
      // drawn over both.
      avatar: ChatListSelectedCheck(
        selected: selected,
        child: _withOnline(switch (avatarBuilder) {
          final build? when !saved => build(
            context,
            summary.chat,
            summary.avatarVersion,
            placeholder,
          ),
          _ => placeholder,
        }),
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
      date: date,
      pinned: row.pinned,
      reordering: reordering,
      dropTarget: dropTarget,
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
