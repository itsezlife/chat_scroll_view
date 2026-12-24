import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view/src/chat_widgets/chat_scroll_theme.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_actions.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_slots.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_layout.dart';
import 'package:content_model/content_model.dart'
    show Reaction, Reaction$Custom, Reaction$Emoji;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Horizontal reactions strip above the action card.
///
/// The first press on a slot chooses; another within [guardWindow] is
/// dropped, on whichever slot it lands.
class ChatMessageMenuReactions extends StatefulWidget {
  /// Creates a reactions strip.
  const ChatMessageMenuReactions({
    required this.reactions,
    required this.onReaction,
    this.layout = ChatMessageMenuStripLayout.sheet,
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

  /// The strip's measures.
  final ChatMessageMenuStripLayout layout;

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
      Radius.circular(menuTheme.reactionsRadius ?? widget.layout.height / 2),
    );

    final layout = widget.layout;
    Widget slotOf(int index) => _HoverSlot(
      layout: layout,
      child: _ReactionSlot(
        reaction: reactions[index],
        builder: widget.reactionBuilder,
        layout: layout,
        onSelect: _onSelect,
      ),
    );
    final contentWidth = layout.widthFor(reactions.length);
    final scrolled = ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: layout.padding,
      itemCount: reactions.length,
      separatorBuilder: (_, _) => SizedBox(width: layout.spacing),
      itemBuilder: (context, index) => slotOf(index),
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
    final Widget content;
    if (layout.shownAtRest case final shown?) {
      content = _FillsMenu(
        size: Size(
          math.min(
            layout.widthFor(math.min(reactions.length, shown)),
            maxAvailable,
          ),
          layout.height,
        ),
        child: scrolled,
      );
    } else {
      content = SizedBox(
        width: math.min(contentWidth, maxAvailable),
        height: layout.height,
        child: contentWidth <= maxAvailable
            ? Padding(
                padding: layout.padding,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: layout.spacing,
                  children: [
                    for (var i = 0; i < reactions.length; i++) slotOf(i),
                  ],
                ),
              )
            : scrolled,
      );
    }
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
    required this.layout,
    required this.onSelect,
  });

  final Reaction reaction;
  final ChatMessageMenuReactionBuilder? builder;
  final ChatMessageMenuStripLayout layout;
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
        layout: layout,
        onTap: select,
      ),
      (null, Reaction$Custom()) => const SizedBox.shrink(),
    };
  }
}

class _EmojiSlot extends StatelessWidget {
  const _EmojiSlot({
    required this.emoji,
    required this.layout,
    required this.onTap,
  });

  final String emoji;
  final ChatMessageMenuStripLayout layout;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    elevation: 0,
    shadowColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
    borderRadius: BorderRadius.circular(layout.slot.width / 2),
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(layout.slot.width / 2),
      child: SizedBox.fromSize(
        size: layout.slot,
        child: Center(
          child: Text(
            emoji,
            textScaler: TextScaler.noScaling,
            style: TextStyle(fontSize: layout.picture * 0.8, height: 1),
          ),
        ),
      ),
    ),
  );
}

/// A slot that grows under the pointer where the strip's layout says so.
class _HoverSlot extends StatefulWidget {
  const _HoverSlot({required this.layout, required this.child});

  final ChatMessageMenuStripLayout layout;
  final Widget child;

  @override
  State<_HoverSlot> createState() => _HoverSlotState();
}

class _HoverSlotState extends State<_HoverSlot> {
  bool _hovered = false;

  void _hover({required bool on}) => setState(() => _hovered = on);

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    if (layout.hoverScale == 1) return widget.child;
    return MouseRegion(
      onEnter: (_) => _hover(on: true),
      onExit: (_) => _hover(on: false),
      child: AnimatedScale(
        scale: _hovered ? layout.hoverScale : 1,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : ChatMessageMenuStripLayout.hoverDuration,
        curve: Curves.easeInOutSine,
        child: widget.child,
      ),
    );
  }
}

/// Asks for [size] and takes the width the menu gives, so a scrolled strip,
/// which has no width of its own, sits in a menu that wraps its rows.
class _FillsMenu extends SingleChildRenderObjectWidget {
  const _FillsMenu({required this.size, required super.child});

  final Size size;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFillsMenu(size);

  @override
  void updateRenderObject(BuildContext context, _RenderFillsMenu renderObject) {
    renderObject.asked = size;
  }
}

class _RenderFillsMenu extends RenderProxyBox {
  _RenderFillsMenu(this._asked);

  Size _asked;
  set asked(Size value) {
    if (value == _asked) return;
    _asked = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicWidth(double height) => _asked.width;

  @override
  double computeMaxIntrinsicWidth(double height) => _asked.width;

  @override
  double computeMinIntrinsicHeight(double width) => _asked.height;

  @override
  double computeMaxIntrinsicHeight(double width) => _asked.height;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_asked);

  @override
  void performLayout() {
    size = constraints.constrain(_asked);
    child?.layout(BoxConstraints.tight(size));
  }
}
