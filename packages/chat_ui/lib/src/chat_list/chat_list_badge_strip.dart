import 'package:chat_ui/src/chat_list/chat_list_cell.dart';
import 'package:chat_ui/src/chat_list/chat_list_cell_style.dart';
import 'package:chat_ui/src/chat_list/chat_list_marks.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The badges at the end of a chat list row's preview line, start to end:
/// the reaction heart, the "@" mark, the unread count (or its dot); the
/// failed mark alone in their place.
///
/// | Badge | Look | Motion |
/// | --- | --- | --- |
/// | heart | the reaction mark in the reaction colour, grey when muted, a 24 glyph centred on the badge's square | scales in with overshoot, out ([ChromeCounterMotion.dialogRow]'s appear and disappear) |
/// | "@" | the mention mark in the badge colour, muted or not, no pill | none |
/// | count | a [ChromeCounterBadge] (the row's motion), grey when muted | rolls |
/// | failed | a "!" pill in the failed colour | none |
///
/// Each badge is the line's badge height square (the count its pill), the
/// next [ChatListCellStyle.badgeGap] on. Before them the preview stops
/// 7.333 short, and after them the strip reaches the row's badge inset
/// ([ChatListCellStyle.badgeEndInset]) from the preview's own
/// ([ChatListCellStyle.previewEndInset]). With nothing to show the strip
/// takes no room, once the last badge has gone.
class ChatListBadgeStrip extends StatefulWidget {
  /// The strip of [badges] in [style], its count's digits in [textStyle];
  /// [subject] is what the count is of (a chat): a new one shows its count
  /// at once.
  const ChatListBadgeStrip({
    required this.badges,
    required this.style,
    required this.textStyle,
    this.subject,
    super.key,
  });

  /// What shows.
  final ChatListBadges badges;

  /// The row's look.
  final ChatListCellStyle style;

  /// The digits' style.
  final TextStyle textStyle;

  /// What the count is of.
  final Object? subject;

  /// The room between the preview's end and the first badge.
  static const double lead = 7.333;

  /// The badges' motion.
  static const ChromeCounterMotion motion = ChromeCounterMotion.dialogRow;

  @override
  State<ChatListBadgeStrip> createState() => _ChatListBadgeStripState();
}

class _ChatListBadgeStripState extends State<ChatListBadgeStrip>
    with SingleTickerProviderStateMixin {
  // Keeps the strip's room while its last badge goes: 0 at rest, run over
  // the badges' scale out when the last one leaves.
  late final AnimationController _$linger;

  @override
  void initState() {
    super.initState();
    _$linger = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) setState(() {});
      });
  }

  @override
  void didUpdateWidget(ChatListBadgeStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    final speed = ChromeMotionScope.of(context).speed;
    if (oldWidget.badges.any && !widget.badges.any && !speed.isInstant) {
      _$linger
        ..duration = speed.scale(ChatListBadgeStrip.motion.disappear.duration)
        ..forward(from: 0);
    } else if (widget.badges.any) {
      _$linger.value = 0;
    }
  }

  @override
  void dispose() {
    _$linger.dispose();
    super.dispose();
  }

  bool get _lingering => _$linger.isAnimating;

  @override
  Widget build(BuildContext context) {
    final badges = widget.badges;
    final style = widget.style;
    final shown = badges.any || _lingering;
    final tokens = ChromeThemeScope.chatListOf(context);
    final fill = badges.muted ? tokens.badgeMuted : tokens.badge;
    final gap = SizedBox(width: style.badgeGap);
    final failed = badges.failed;
    final reacted = badges.reacted && !failed;
    final mentioned = badges.mentioned && !failed;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (shown) const SizedBox(width: ChatListBadgeStrip.lead),
        if (failed)
          ChatListBadge(
            text: '!',
            fill: tokens.failed,
            textStyle: widget.textStyle,
            height: style.badgeHeight,
            padding: style.badgePadding,
            minTextWidth: style.badgeMinTextWidth,
          )
        else ...[
          _ReactionMark(
            shown: reacted,
            size: style.badgeHeight,
            color: badges.muted ? tokens.reactionMuted : tokens.reaction,
          ),
          if (reacted && (mentioned || badges.counted)) gap,
          if (mentioned)
            SizedBox.square(
              dimension: style.badgeHeight,
              child: ChromeIcon(
                ChromeIconId.mention,
                size: style.badgeHeight,
                color: tokens.badge,
              ),
            ),
          if (mentioned && badges.counted) gap,
          ChromeCounterBadge(
            count: badges.unread,
            dot: badges.dot,
            fill: fill,
            textStyle: widget.textStyle,
            height: style.badgeHeight,
            padding: style.badgePadding,
            minTextWidth: style.badgeMinTextWidth,
            motion: ChatListBadgeStrip.motion,
            subject: widget.subject,
          ),
        ],
        if (shown) SizedBox(width: style.badgeEndInset - style.previewEndInset),
      ],
    );
  }
}

// The reaction heart: the line's badge square while it shows or scales
// out, no room once gone. The glyph is drawn at 24, centred on the square,
// past its edges.
class _ReactionMark extends StatefulWidget {
  const _ReactionMark({
    required this.shown,
    required this.size,
    required this.color,
  });

  final bool shown;
  final double size;
  final Color color;

  // The glyph's box.
  static const double glyph = 24;

  @override
  State<_ReactionMark> createState() => _ReactionMarkState();
}

class _ReactionMarkState extends State<_ReactionMark>
    with SingleTickerProviderStateMixin {
  // 0 gone, 1 shown; the curve is applied in paint, where the appear's
  // overshoot may pass 1.
  late final AnimationController _$presence = AnimationController(
    vsync: this,
    value: widget.shown ? 1 : 0,
  );

  @override
  void didUpdateWidget(_ReactionMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shown == widget.shown) return;
    const motion = ChatListBadgeStrip.motion;
    final speed = ChromeMotionScope.of(context).speed;
    final spec = widget.shown ? motion.appear : motion.disappear;
    _$presence.duration = speed.scale(spec.duration);
    if (speed.isInstant) {
      _$presence.value = widget.shown ? 1 : 0;
    } else if (widget.shown) {
      _$presence.forward(from: 0);
    } else {
      _$presence.reverse(from: 1);
    }
  }

  @override
  void dispose() {
    _$presence.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const motion = ChatListBadgeStrip.motion;
    return AnimatedBuilder(
      animation: _$presence,
      builder: (context, child) {
        final t = _$presence.value;
        if (!widget.shown && t == 0) return const SizedBox();
        // Out runs the time backwards: its curve is read forwards over the
        // time gone.
        final scale = widget.shown
            ? motion.appear.curve.transform(t)
            : 1 - motion.disappear.curve.transform(1 - t);
        return SizedBox.square(
          dimension: widget.size,
          child: OverflowBox(
            maxWidth: _ReactionMark.glyph,
            maxHeight: _ReactionMark.glyph,
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
      child: ChromeIcon(
        ChromeIconId.reaction,
        size: _ReactionMark.glyph,
        color: widget.color,
      ),
    );
  }
}
