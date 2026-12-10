import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDeliveryMark;
import 'package:chat_ui/src/chat_list/chat_list_cell_style.dart';
import 'package:chat_ui/src/chat_list/chat_list_marks.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The badges at a chat list row's end, as they show.
@immutable
final class ChatListBadges {
  /// Badges of [unread] messages (0 for none), a [dot] for a chat marked
  /// unread, an "@" while [mentioned], the [failed] mark in their place,
  /// all grey while [muted].
  const ChatListBadges({
    this.unread = 0,
    this.dot = false,
    this.mentioned = false,
    this.failed = false,
    this.muted = false,
  });

  /// No badge.
  static const ChatListBadges none = ChatListBadges();

  /// The unread count; 0 for none.
  final int unread;

  /// Whether a dot shows (marked unread, nothing counted).
  final bool dot;

  /// Whether the "@" badge shows.
  final bool mentioned;

  /// Whether the failed mark stands in the badges' place.
  final bool failed;

  /// Whether the badges are grey.
  final bool muted;

  /// Whether the unread badge shows, a count or a dot: the date then reads
  /// bold.
  bool get counted => !failed && (unread > 0 || dot);

  /// Whether any badge shows.
  bool get any => failed || counted || mentioned;
}

/// One chat list row, from its parts: the avatar, the title (with the muted
/// mark), the date (with the pinned mark), the delivery mark, the preview
/// and the badges, laid out by [style] in the chat list tokens' colours.
///
/// The row is opaque in the list's background and shows the pressed
/// overlay while held. Assistive technology reads it as one button labelled
/// [semanticLabel].
///
/// [ChatListRowCell] and [ChatListArchiveCell] fill it from a chat and from
/// the archive; a host's cell builder may fill it from its own parts.
class ChatListCell extends StatefulWidget {
  /// A row of the given parts.
  const ChatListCell({
    required this.avatar,
    required this.title,
    required this.preview,
    required this.semanticLabel,
    this.style = ChatListCellStyle.$Android,
    this.growth,
    this.muted = false,
    this.date,
    this.pinned = false,
    this.reordering = false,
    this.delivery = ChatDeliveryMark.none,
    this.badges = ChatListBadges.none,
    this.onTap,
    this.onLongPress,
    super.key,
  });

  /// The look.
  final ChatListCellStyle style;

  /// How the text scale grew the lines; null to measure it under the
  /// ambient scale (a list measures once for all its rows).
  final ChatListLineGrowth? growth;

  /// The picture at the start.
  final Widget avatar;

  /// The title.
  final String title;

  /// Whether the muted mark follows the title.
  final bool muted;

  /// The preview line, its prefix included, on one line in its own style
  /// (`ChatListCellStyle.previewStyle`).
  final Widget preview;

  /// The date, or null for none.
  final String? date;

  /// Whether the pin marks the date.
  final bool pinned;

  /// Whether the row shows its reorder handle in place of its badges: a
  /// pinned chat while the list is selecting. The handle fades in over
  /// [reorderFade] as the badges fade out, and back.
  final bool reordering;

  /// How long the reorder handle takes to fade in or out: 170 ms.
  static const Duration reorderFade = Duration(milliseconds: 170);

  /// The mark before the date.
  final ChatDeliveryMark delivery;

  /// The badges at the end of the preview line.
  final ChatListBadges badges;

  /// What a tap does; null for a row that does not open.
  final VoidCallback? onTap;

  /// What a long press does (selection); null for none.
  final VoidCallback? onLongPress;

  /// What assistive technology reads.
  final String semanticLabel;

  @override
  State<ChatListCell> createState() => _ChatListCellState();
}

class _ChatListCellState extends State<ChatListCell>
    with SingleTickerProviderStateMixin {
  // The reorder handle's progress: 0 with the badges, 1 with the handle,
  // linear both ways.
  late final AnimationController _reorder = AnimationController(
    vsync: this,
    duration: ChatListCell.reorderFade,
    value: _reordering ? 1 : 0,
  );

  bool get _reordering => widget.reordering && widget.pinned;

  @override
  void didUpdateWidget(ChatListCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_reordering) {
      _reorder.forward();
    } else {
      _reorder.reverse();
    }
  }

  @override
  void dispose() {
    _reorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style;
    final reorder = _reorder;
    final tokens = ChromeThemeScope.chatListOf(context);
    final base = ChromeTypography.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final growth = widget.growth ?? style.growthFor(scaler, base);
    final extent = style.extentWith(growth);
    final badges = style.badges ? widget.badges : ChatListBadges.none;
    final dateColor = switch ((badges.counted, badges.muted)) {
      (true, false) => tokens.dateCounted,
      (true, true) => tokens.dateCountedMuted,
      (false, _) => tokens.date,
    };
    final pinned = style.pinnedMark && widget.pinned;
    final hairline = 1 / MediaQuery.devicePixelRatioOf(context);

    Widget? date = switch (widget.date) {
      final text? => Text(
        text,
        maxLines: 1,
        softWrap: false,
        style: style.dateStyle(base, dateColor, bold: badges.counted),
      ),
      null => null,
    };
    if (pinned) {
      date = _PinnedPill(
        color: dateColor,
        icon: badges.counted && !badges.muted
            ? tokens.dateCounted
            : tokens.pinnedIcon,
        child: date ?? const SizedBox(),
      );
    }

    final mark = switch (style.deliveryMarks ? widget.delivery : null) {
      ChatDeliveryMark.sending => ChromeIcon(
        ChromeIconId.sending,
        size: ChatListMarks.clock,
        color: tokens.sendingClock,
      ),
      ChatDeliveryMark.sent => ChromeIcon(
        ChromeIconId.sent,
        size: ChatListMarks.check,
        color: tokens.sentCheck,
      ),
      ChatDeliveryMark.read => ChromeIcon(
        ChromeIconId.read,
        size: ChatListMarks.check,
        color: tokens.sentCheck,
      ),
      _ => null,
    };

    final badgeText = base.copyWith(
      fontSize: style.badgeTextSize,
      fontWeight: FontWeight.w500,
      color: tokens.onBadge,
      height: 1.2,
    );
    final fill = badges.muted ? tokens.badgeMuted : tokens.badge;
    ChatListBadge badge(String text, Color color) => ChatListBadge(
      text: text,
      fill: color,
      textStyle: badgeText,
      height: style.badgeHeight,
      padding: style.badgePadding,
      minTextWidth: style.badgeMinTextWidth,
    );
    final badgeRow = <Widget>[
      if (badges.failed)
        badge('!', tokens.failed)
      else ...[
        if (badges.mentioned) badge('@', fill),
        if (badges.mentioned && badges.counted) SizedBox(width: style.badgeGap),
        if (badges.counted) badge(badges.dot ? '' : '${badges.unread}', fill),
      ],
    ];

    return Semantics(
      button: widget.onTap != null,
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: ColoredBox(
        color: tokens.background,
        // The platform's press feedback, under the row's content; a long
        // press beside it, for selection.
        child: GestureDetector(
          onLongPress: widget.onLongPress,
          child: ChromeInk(
            color: tokens.pressed,
            onTap: widget.onTap,
            behindChild: true,
            child: SizedBox(
              height: extent,
              child: Stack(
                children: [
                  PositionedDirectional(
                    start: style.avatarStart,
                    top: (extent - 1 - style.avatarSize) / 2,
                    width: style.avatarSize,
                    height: style.avatarSize,
                    child: widget.avatar,
                  ),
                  PositionedDirectional(
                    start: style.textStart,
                    // The pinned pill reaches 2 past the date's inset.
                    end: pinned ? style.endInset - 2 : style.endInset,
                    top: style.titleTop,
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  widget.title,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                  style: style.titleStyle(base, tokens.title),
                                ),
                              ),
                              if (widget.muted) ...[
                                // 6 after the title to the mark's 12 square,
                                // the glyph's box 1 wider each side.
                                const SizedBox(width: 5),
                                ChromeIcon(
                                  ChromeIconId.muted,
                                  size: ChatListMarks.muted,
                                  color: tokens.mutedIcon,
                                ),
                              ],
                            ],
                          ),
                        ),
                        // The title stops 7 before the date's side.
                        const SizedBox(width: 7),
                        // 5 between the mark's drawn square and the date.
                        if (mark != null) ...[mark, const SizedBox(width: 4)],
                        ?date,
                      ],
                    ),
                  ),
                  PositionedDirectional(
                    start: style.textStart,
                    end: badgeRow.isEmpty
                        ? style.previewEndInset
                        : style.badgeEndInset,
                    top: style.previewTop + growth.title,
                    // The preview's start and baseline never move with the
                    // badges: it sits at the line's top whatever their
                    // height, and the badges keep their own top. Only its
                    // width (where it is cut) gives way to them. Centred
                    // in one row, a badge taller than the line pushed the
                    // line down as a chat was marked unread.
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: widget.preview),
                        if (badgeRow.isNotEmpty) ...[
                          // The preview stops 7.33 before the first badge.
                          const SizedBox(width: 7.333),
                          Transform.translate(
                            // The badges' top, centred on what the text
                            // scale grew the line by.
                            offset: Offset(
                              0,
                              style.badgeTop -
                                  style.previewTop +
                                  growth.preview / 2,
                            ),
                            child: _FadingOut(
                              progress: reorder,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: badgeRow,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (widget.pinned && style.badges)
                    PositionedDirectional(
                      // The fade runs to the end edge; the handle's square
                      // stands 14 from it.
                      end: 0,
                      top:
                          style.badgeTop +
                          1 +
                          growth.title +
                          growth.preview / 2,
                      child: _ReorderHandle(
                        progress: reorder,
                        color: tokens.pinnedIcon,
                        background: tokens.background,
                      ),
                    ),
                  if (style.separator)
                    PositionedDirectional(
                      start: style.separatorStart,
                      end: 0,
                      bottom: 0,
                      height: hairline,
                      child: ColoredBox(color: tokens.separator),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// The pinned mark around the date: a pill in the date's colour at a tenth
// of its strength, the pin at its start.
class _PinnedPill extends StatelessWidget {
  const _PinnedPill({
    required this.color,
    required this.icon,
    required this.child,
  });

  final Color color;
  final Color icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 17),
    padding: const EdgeInsetsDirectional.only(start: 20, end: 6),
    decoration: BoxDecoration(
      color: color.withAlpha(27),
      borderRadius: BorderRadius.circular(8.5),
    ),
    child: Stack(
      clipBehavior: Clip.none,
      alignment: AlignmentDirectional.centerStart,
      children: [
        // The pin's 14 square 4 in from the pill's start.
        PositionedDirectional(
          start: -16,
          child: ChromeIcon(
            ChromeIconId.pinned,
            size: ChatListMarks.pin,
            color: icon,
          ),
        ),
        child,
      ],
    ),
  );
}

// The badges, fading out as the reorder handle fades in.
class _FadingOut extends StatelessWidget {
  const _FadingOut({required this.progress, required this.child});

  final Animation<double> progress;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: ReverseAnimation(progress), child: child);
}

// The reorder handle at the end of the preview line: its 23 square in the
// pinned mark's colour, 14 from the end edge, over a 24 tall band of the
// row's background that fades in over 24 before the handle and runs to the
// end edge, so the preview under it fades out rather than being cut.
class _ReorderHandle extends StatelessWidget {
  const _ReorderHandle({
    required this.progress,
    required this.color,
    required this.background,
  });

  final Animation<double> progress;
  final Color color;
  final Color background;

  static const double _fade = 24;
  static const double _end = 14;
  static const double _band = 24;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    const width = _fade + ChatListMarks.reorder + _end;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: progress,
        builder: (context, child) => progress.value == 0
            ? const SizedBox.shrink()
            : FadeTransition(opacity: progress, child: child),
        child: SizedBox(
          width: width,
          height: _band,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: rtl ? Alignment.centerRight : Alignment.centerLeft,
                end: rtl ? Alignment.centerLeft : Alignment.centerRight,
                colors: [background.withAlpha(0), background],
                stops: const [0, _fade / width],
              ),
            ),
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: _fade),
                child: ChromeIcon(
                  ChromeIconId.reorder,
                  size: ChatListMarks.reorder,
                  color: color,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
