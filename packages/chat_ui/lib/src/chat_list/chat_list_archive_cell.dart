import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatListArchiveSummary;
import 'package:chat_ui/src/chat_list/chat_list_cell.dart';
import 'package:chat_ui/src/chat_list/chat_list_cell_style.dart';
import 'package:chat_ui/src/chat_list/chat_list_marks.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The archive row: the archived chats summed up in one [ChatListCell], by
/// [ChatListArchiveSummary]'s rules.
///
/// Its title is the archive's, its preview the archived chats' titles in
/// order (the unread ones bold), its badge the number of unread archived
/// chats (grey, or in the mention style), and it has no date. Its avatar is
/// the archive glyph on blue under a grey circle that grows to fill it
/// while the archive is pinned and shrinks away while it is [hidden].
class ChatListArchiveCell extends StatelessWidget {
  /// The row of [summary].
  const ChatListArchiveCell({
    required this.summary,
    this.style = ChatListCellStyle.$Android,
    this.growth,
    this.hidden = false,
    this.onTap,
    super.key,
  });

  /// What the row shows of the archived chats.
  final ChatListArchiveSummary summary;

  /// The look.
  final ChatListCellStyle style;

  /// The lines' growth under the text scale; null to measure it.
  final ChatListLineGrowth? growth;

  /// Whether the user hid the archive above the list: the avatar is blue.
  final bool hidden;

  /// What a tap does.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.chatListOf(context);
    final tokens = ChromeThemeScope.chatListOf(context);
    final titles = summary.titles;
    return ChatListCell(
      style: style,
      growth: growth,
      avatar: ChatListArchiveAvatar(hidden: hidden),
      title: strings.archivedChats,
      preview: Text.rich(
        TextSpan(
          children: [
            for (final (i, title) in titles.indexed)
              TextSpan(
                text: i == 0 ? title.title : ', ${title.title}',
                style: title.unread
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
      badges: ChatListBadges(
        unread: summary.unreadChats,
        muted: !summary.mentionStyle,
      ),
      onTap: onTap,
      semanticLabel: [
        strings.archivedChats,
        summary.line,
      ].where((part) => part.isNotEmpty).join(', '),
    );
  }
}

/// The archive row's avatar: the archive glyph on
/// [ChatListTokens.archiveAvatarHidden] under a circle of
/// [ChatListTokens.archiveAvatar] that fills it while pinned and is gone
/// while [hidden], growing or shrinking between them
/// ([ChromeArchiveTiming.avatar]).
class ChatListArchiveAvatar extends StatelessWidget {
  /// The avatar of an archive [hidden] or pinned.
  const ChatListArchiveAvatar({required this.hidden, super.key});

  /// Whether the archive is hidden.
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.chatListOf(context);
    final speed = ChromeMotionScope.of(context).speed;
    const timing = ChromeArchiveTiming.avatar;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: hidden ? 0 : 1),
      duration: speed.scale(timing.duration),
      curve: timing.curve,
      builder: (context, pinned, glyph) => CustomPaint(
        painter: _ArchiveAvatarPainter(
          hidden: tokens.archiveAvatarHidden,
          pinned: tokens.archiveAvatar,
          share: pinned,
        ),
        child: glyph,
      ),
      child: Center(
        child: ChromeIcon(
          ChromeIconId.archive,
          size: ChatListMarks.archive,
          color: tokens.onAvatar,
        ),
      ),
    );
  }
}

// The blue disc, and over it the grey one [share] of its radius.
final class _ArchiveAvatarPainter extends CustomPainter {
  const _ArchiveAvatarPainter({
    required this.hidden,
    required this.pinned,
    required this.share,
  });

  final Color hidden;
  final Color pinned;
  final double share;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    if (share < 1) {
      canvas.drawCircle(centre, radius, Paint()..color = hidden);
    }
    if (share > 0) {
      canvas.drawCircle(centre, radius * share, Paint()..color = pinned);
    }
  }

  @override
  bool shouldRepaint(_ArchiveAvatarPainter old) =>
      old.hidden != hidden || old.pinned != pinned || old.share != share;
}
