import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view/src/chat_widgets/chat_scroll_theme.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_actions.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_slots.dart';
import 'package:content_model/content_model.dart'
    show Reaction, Reaction$Custom, Reaction$Emoji;
import 'package:flutter/material.dart';

/// Horizontal reactions strip above the action card.
///
/// The first press on a slot chooses; another within [guardWindow] is
/// dropped, on whichever slot it lands.
class ChatMessageMenuReactions extends StatefulWidget {
  /// Creates a reactions strip.
  const ChatMessageMenuReactions({
    required this.reactions,
    required this.onReaction,
    this.maxWidth,
    this.reactionBuilder,
    this.surfaceBuilder,
    super.key,
  });

  /// The reactions to show, in order. A custom emoji shows only through
  /// [reactionBuilder]: the package has no picture for one.
  final List<Reaction> reactions;

  /// Called when a slot is chosen, with where it is on the screen.
  final ChatMessageMenuReactionSelect onReaction;

  /// Optional width cap. Defaults to [ChatMessageMenuCard.defaultMaxWidth].
  final double? maxWidth;

  /// Optional custom slot. Null uses the package emoji slot.
  final ChatMessageMenuReactionBuilder? reactionBuilder;

  /// The host's surface for the strip, or null for the package pill.
  final ChatMessageMenuSurfaceBuilder? surfaceBuilder;

  /// How long after a choice another press is dropped.
  static const Duration guardWindow = Duration(milliseconds: 300);

  /// How long a phone's menu stays after a reaction is chosen: the picture
  /// leaves its slot as the menu begins to go.
  static const Duration stay = Duration(milliseconds: 50);

  /// Slot size.
  static const double slot = 36;

  /// Horizontal padding inside the reactions pill.
  static const double pad = 4;

  /// Gap between emoji slots.
  static const double gapSlots = 2;

  /// Reactions strip height.
  static const double height = 44;

  /// Vertical padding inside the pill (`(height - slot) / 2`).
  static const double padVertical = 4;

  /// Gap between the reactions pill and the action card.
  static const double gap = 12;

  /// How far the reactions pill can extend past the action card on the start.
  static const double startOverhang = 24;

  /// How far the reactions pill can extend past the action card on the end.
  static const double endOverhang = 48;

  /// Content width for [count] emoji slots including padding.
  static double contentWidthForCount(int count) {
    if (count <= 0) return 0;
    return count * slot + (count - 1) * gapSlots + pad * 2;
  }

  @override
  State<ChatMessageMenuReactions> createState() =>
      _ChatMessageMenuReactionsState();
}

class _ChatMessageMenuReactionsState extends State<ChatMessageMenuReactions> {
  // Runs while a press is dropped.
  Timer? _$guard;

  void _onSelect(Reaction reaction, Rect slot) {
    if (_$guard?.isActive ?? false) return;
    _$guard = Timer(ChatMessageMenuReactions.guardWindow, () {});
    widget.onReaction(reaction, slot);
  }

  @override
  void dispose() {
    _$guard?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reactions = [
      for (final reaction in widget.reactions)
        if (reaction is Reaction$Emoji || widget.reactionBuilder != null)
          reaction,
    ];
    if (reactions.isEmpty) return const SizedBox.shrink();

    final menuTheme = ChatScrollTheme.menuOf(context);
    final colorScheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.all(
      Radius.circular(
        menuTheme.reactionsRadius ?? ChatMessageMenuReactions.height / 2,
      ),
    );

    // Sized from the screen, not from the room it is given, so the strip
    // reports its width to a menu that shrink-wraps its rows.
    final maxAvailable = math.max<double>(
      0,
      math.min(
        widget.maxWidth ?? ChatMessageMenuCard.defaultMaxWidth,
        MediaQuery.widthOf(context) - 12,
      ),
    );
    final contentWidth = ChatMessageMenuReactions.contentWidthForCount(
      reactions.length,
    );
    final width = math.min(contentWidth, maxAvailable);
    final fits = contentWidth <= maxAvailable;

    Widget slots;
    if (fits) {
      slots = Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var i = 0; i < reactions.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: ChatMessageMenuReactions.gapSlots),
            _ReactionSlot(
              reaction: reactions[i],
              builder: widget.reactionBuilder,
              onSelect: _onSelect,
            ),
          ],
        ],
      );
    } else {
      slots = ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: ChatMessageMenuReactions.pad,
          vertical: ChatMessageMenuReactions.padVertical,
        ),
        itemCount: reactions.length,
        separatorBuilder: (_, _) =>
            const SizedBox(width: ChatMessageMenuReactions.gapSlots),
        itemBuilder: (context, index) => _ReactionSlot(
          reaction: reactions[index],
          builder: widget.reactionBuilder,
          onSelect: _onSelect,
        ),
      );
    }

    final content = SizedBox(
      width: width,
      height: ChatMessageMenuReactions.height,
      child: Padding(
        padding: !fits
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(
                horizontal: ChatMessageMenuReactions.pad,
                vertical: ChatMessageMenuReactions.padVertical,
              ),
        child: slots,
      ),
    );
    if (widget.surfaceBuilder case final builder?) {
      return builder(
        context,
        ChatMessageMenuSurface.reactions(cornerRadius: radius.topLeft.x),
        Material(type: MaterialType.transparency, child: content),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.35),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        borderRadius: radius,
        color:
            menuTheme.reactionsColor ??
            Color.alphaBlend(
              colorScheme.onSurface.withValues(alpha: 0.08),
              colorScheme.surface,
            ),
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
  }
}

class _ReactionSlot extends StatelessWidget {
  const _ReactionSlot({
    required this.reaction,
    required this.builder,
    required this.onSelect,
  });

  final Reaction reaction;
  final ChatMessageMenuReactionBuilder? builder;
  final ChatMessageMenuReactionSelect onSelect;

  // The slot's rect is read at the press: a strip that scrolls or is still
  // appearing has moved since the build.
  @override
  Widget build(BuildContext context) {
    void select() {
      final box = context.findRenderObject()! as RenderBox;
      onSelect(
        reaction,
        MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        ),
      );
    }

    return switch ((builder, reaction)) {
      (final builder?, _) => builder(context, reaction, select),
      (null, Reaction$Emoji(:final emoji)) => _EmojiSlot(
        emoji: emoji,
        onTap: select,
      ),
      (null, Reaction$Custom()) => const SizedBox.shrink(),
    };
  }
}

class _EmojiSlot extends StatelessWidget {
  const _EmojiSlot({required this.emoji, required this.onTap});

  final String emoji;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    elevation: 0,
    shadowColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
    borderRadius: const BorderRadius.all(
      Radius.circular(ChatMessageMenuReactions.slot / 2),
    ),
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.all(
        Radius.circular(ChatMessageMenuReactions.slot / 2),
      ),
      child: SizedBox(
        width: ChatMessageMenuReactions.slot,
        height: ChatMessageMenuReactions.slot,
        child: Center(child: Text(emoji, style: const TextStyle(fontSize: 20))),
      ),
    ),
  );
}
