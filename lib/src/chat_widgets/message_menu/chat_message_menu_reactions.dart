import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view/src/chat_widgets/chat_scroll_theme.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_viewport_cue.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_actions.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_picker.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_slots.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_frame.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_layout.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_pull.dart';
import 'package:content_model/content_model.dart'
    show Reaction, Reaction$Custom, Reaction$Emoji;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Horizontal reactions strip above the action card.
///
/// The first press on a slot chooses; another within [guardWindow] is
/// dropped, on whichever slot it lands.
///
/// With [onExpand] the strip shows as many as its width takes and ends in the
/// control that opens the full picker. A phone's can also be pulled towards
/// its start ([ChatMessageMenuStripPull]): the next reaction comes out, the
/// strip grows above and below, and a lift far enough opens it.
class ChatMessageMenuReactions extends StatefulWidget {
  /// Creates a reactions strip.
  const ChatMessageMenuReactions({
    required this.reactions,
    required this.onReaction,
    this.layout = ChatMessageMenuStripLayout.sheet,
    this.maxWidth,
    this.reactionBuilder,
    this.surfaceBuilder,
    this.chosen = const {},
    this.expandBuilder,
    this.onExpand,
    this.grown,
    super.key,
  }) : assert(
         onExpand == null || expandBuilder != null,
         'a strip that expands needs its control',
       );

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

  /// The user's own of [reactions]: a phone marks them with a disc.
  final Set<Reaction> chosen;

  /// Builds the control of a strip with [onExpand].
  final ChatMessageMenuExpandBuilder? expandBuilder;

  /// Opens the full picker, given where the strip and its slots are. Null for
  /// a strip that does not expand: it scrolls to what does not fit. Needs an
  /// [expandBuilder].
  final ValueChanged<ChatMessageMenuStripSlots>? onExpand;

  /// Told how much a pull has the strip grown below itself, for what is
  /// under it to make room.
  final ValueNotifier<double>? grown;

  /// How long a phone's slot takes to come in.
  static const Duration appearDuration = Duration(milliseconds: 150);

  /// The most a slot waits before it comes in. The one at four fifths of the
  /// strip leads, the others follow by their distance from it.
  static const Duration appearSpread = Duration(milliseconds: 200);

  /// How long after a choice another press is dropped.
  static const Duration guardWindow = Duration(milliseconds: 300);

  /// How long a phone's menu stays after a reaction is chosen: the picture
  /// leaves its slot as the menu begins to go.
  static const Duration stay = Duration(milliseconds: 50);

  @override
  State<ChatMessageMenuReactions> createState() =>
      _ChatMessageMenuReactionsState();
}

class _ChatMessageMenuReactionsState extends State<ChatMessageMenuReactions>
    with TickerProviderStateMixin {
  late final AnimationController _appear = AnimationController(
    vsync: this,
    duration:
        ChatMessageMenuReactions.appearDuration +
        ChatMessageMenuReactions.appearSpread,
  );

  // The strip's pull, in parts of its way: back to 0 by itself.
  late final AnimationController _pull = AnimationController.unbounded(
    vsync: this,
  )..addListener(_onPulled);

  // A pointer's shown slots, by reaction, and its control's.
  final Map<Reaction, GlobalKey> _slotKeys = {};
  final GlobalKey _controlKey = GlobalKey();

  // What a phone's strip that expands shows, as built last.
  _Shown? _shown;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_appear.isDismissed && !_appear.isAnimating) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _appear.value = 1;
      } else {
        _appear.forward();
      }
    }
  }

  void _expand() {
    if (_$guard?.isActive ?? false) return;
    final slots = _slotsNow();
    if (slots == null) return;
    _$guard = Timer(ChatMessageMenuReactions.guardWindow, () {});
    widget.onExpand?.call(slots);
  }

  // Where everything is: as the pull has it, and without it.
  ChatMessageMenuStripSlots? _slotsNow() {
    final box = context.findRenderObject();
    if (box is! RenderBox) return null;
    final layout = widget.layout.expanding;
    final pull = _pull.value;
    ChatMessageMenuStripControl? controlAt(Rect slot, {double pull = 0}) =>
        switch (widget.expandBuilder) {
          final builder? => (
            slot: slot,
            pull: pull,
            picture: (context, pull) => builder(
              context,
              ChatMessageMenuExpandSlot(
                layout: layout,
                pull: AlwaysStoppedAnimation(pull),
                onExpand: () {},
              ),
            ),
          ),
          null => null,
        };

    if (_shown case final shown?) {
      final place = box.getTransformTo(null);
      Rect global(Rect rect) => MatrixUtils.transformRect(place, rect);
      ChatMessageMenuStripSlots slotsAt(
        double pull, {
        ChatMessageMenuStripSlots? atRest,
      }) {
        final frame = shown.frameAt(pull);
        return ChatMessageMenuStripSlots(
          strip: global(frame.surface),
          slots: {
            for (final (i, slot) in frame.slots.indexed)
              shown.reactions[i]: global(slot),
            if ((shown.next, frame.next) case (final next?, final slot?))
              next: global(slot),
          },
          control: controlAt(global(frame.control), pull: pull),
          atRest: atRest,
        );
      }

      final rest = slotsAt(0);
      return pull == 0 ? rest : slotsAt(pull, atRest: rest);
    }
    return ChatMessageMenuStripSlots(
      strip: _globalRectOf(box),
      slots: {
        for (final MapEntry(:key, :value) in _slotKeys.entries)
          if (value.currentContext?.findRenderObject()
              case final RenderBox slot)
            key: _globalRectOf(slot),
      },
      control: switch (_controlKey.currentContext?.findRenderObject()) {
        final RenderBox slot => controlAt(_globalRectOf(slot)),
        _ => null,
      },
    );
  }

  // Which way the strip runs across the screen.
  double get _startSign => switch (Directionality.of(context)) {
    TextDirection.ltr => 1,
    TextDirection.rtl => -1,
  };

  static Rect _globalRectOf(RenderBox box) => MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );

  void _onPulled() {
    final how = widget.layout.pull;
    if (how == null) return;
    widget.grown?.value = how.grownBy(_pull.value);
  }

  void _onPull(DragUpdateDetails details, ChatMessageMenuStripPull how) {
    final was = _pull.value;
    final now = how.after(was, -_startSign * details.delta.dx);
    _pull.value = now;
    if ((was > 1) != (now > 1)) {
      ChatViewportCues.play(ChatViewportCue.reactionStripTurned);
    }
  }

  void _onPullEnd(ChatMessageMenuStripPull how, {required bool lifted}) {
    if (lifted && how.opens(_pull.value)) _expand();
    if (_pull.value == 0) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pull.value = 0;
    } else {
      _pull.animateTo(0, duration: how.back, curve: how.backCurve);
    }
  }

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
    _appear.dispose();
    _pull.dispose();
    super.dispose();
  }

  Widget _controlOf(ChatMessageMenuStripLayout layout) {
    final slot = ChatMessageMenuExpandSlot(
      layout: layout,
      pull: _pull,
      onExpand: _expand,
    );
    return Builder(builder: (context) => widget.expandBuilder!(context, slot));
  }

  // A pointer's: the first [shown] of [reactions] and the control at the end.
  Widget _expanding(
    List<Reaction> reactions,
    int shown,
    ChatMessageMenuStripLayout layout,
    Widget Function(int index) slotOf,
  ) {
    final shownNow = reactions.take(shown).toList();
    _slotKeys
      ..removeWhere((reaction, _) => !shownNow.contains(reaction))
      ..addAll({
        for (final reaction in shownNow)
          if (!_slotKeys.containsKey(reaction)) reaction: GlobalKey(),
      });
    return Padding(
      padding: layout.padding,
      child: Row(
        children: [
          for (var i = 0; i < shown; i++) slotOf(i),
          const Spacer(),
          KeyedSubtree(key: _controlKey, child: _controlOf(layout)),
        ],
      ),
    );
  }

  // A phone's, which follows a pull: everything is where its frame says.
  Widget _pulled(
    _Shown shown,
    ChatMessageMenuStripPull how,
    Widget Function(int index, double width) slotOf,
    Widget Function(int index, double width, Widget child) appearing,
  ) {
    final layout = shown.layout;
    final width = shown.frameAt(0).size.width;
    final count = shown.reactions.length;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) => _pull.stop(),
      onHorizontalDragUpdate: (details) => _onPull(details, how),
      onHorizontalDragEnd: (_) => _onPullEnd(how, lifted: true),
      onHorizontalDragCancel: () => _onPullEnd(how, lifted: false),
      child: CustomMultiChildLayout(
        delegate: _StripFrameDelegate(shown, _pull),
        children: [
          for (final (i, reaction) in shown.reactions.indexed)
            LayoutId(
              // The strip's own key: a chip under the menu is keyed by its
              // reaction alone.
              key: ValueKey(('strip', reaction)),
              id: i,
              child: slotOf(i, width),
            ),
          if (shown.next case final next?)
            LayoutId(
              id: _StripFrameDelegate.next,
              child: AnimatedBuilder(
                animation: _pull,
                // Made anew for each pull: it comes in as a slot does.
                builder: (context, _) => _pull.value <= 0
                    ? const SizedBox.shrink()
                    : IgnorePointer(
                        child: ExcludeSemantics(
                          child: Transform.scale(
                            scale: shown.frameAt(_pull.value).nextScale,
                            child: _ReactionSlot(
                              reaction: next,
                              chosen: widget.chosen.contains(next),
                              frame: (child) => child,
                              builder: widget.reactionBuilder,
                              layout: layout,
                              onSelect: _onSelect,
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          LayoutId(
            id: _StripFrameDelegate.control,
            child: appearing(count, width, _controlOf(layout)),
          ),
        ],
      ),
    );
  }

  // All of [reactions], scrolled to where they do not fit.
  Widget _scrolling(
    BuildContext context,
    List<Reaction> reactions,
    ChatMessageMenuStripLayout layout,
    Widget Function(int index, double width) slotOf,
  ) {
    final contentWidth = layout.widthFor(reactions.length);
    // Sized from the screen, not from the room it is given, so the strip
    // reports its width to a menu that shrink-wraps its rows.
    final maxAvailable = math.max<double>(
      0,
      math.min(
        widget.maxWidth ?? ChatMessageMenuCard.defaultMaxWidth,
        MediaQuery.widthOf(context) - 12,
      ),
    );
    final width = math.min(contentWidth, maxAvailable);
    final scrolled = ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: layout.padding,
      itemCount: reactions.length,
      separatorBuilder: (_, _) => SizedBox(width: layout.spacing),
      itemBuilder: (context, index) => slotOf(index, width),
    );
    return switch (layout) {
      ChatMessageMenuStripLayout$Popup(:final shownAtRest) => _FillsMenu(
        size: Size(
          math.min(
            layout.widthFor(math.min(reactions.length, shownAtRest)),
            maxAvailable,
          ),
          layout.height,
        ),
        child: scrolled,
      ),
      ChatMessageMenuStripLayout$Sheet() => SizedBox(
        width: width,
        height: layout.height,
        child: contentWidth <= maxAvailable
            ? Padding(
                padding: layout.padding,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: layout.spacing,
                  children: [
                    for (var i = 0; i < reactions.length; i++) slotOf(i, width),
                  ],
                ),
              )
            : scrolled,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final reactions = [
      for (final reaction in widget.reactions)
        if (switch (reaction) {
          Reaction$Emoji() => true,
          Reaction$Custom() => widget.reactionBuilder != null,
        })
          reaction,
    ];
    if (reactions.isEmpty) return const SizedBox.shrink();

    final menuTheme = ChatScrollTheme.menuOf(context);
    final radius = BorderRadius.all(
      Radius.circular(menuTheme.reactionsRadius ?? widget.layout.height / 2),
    );

    final expands = widget.onExpand != null;
    final layout = expands ? widget.layout.expanding : widget.layout;
    // A phone's slot comes in by where it is in a strip of [width].
    Widget appearing(int index, double width, Widget child) {
      if (!layout.hasSlotAppear) return child;
      final center =
          layout.padding.left +
          index * (layout.slot.width + layout.spacing) +
          layout.slot.width / 2;
      final delay =
          (center / width - 0.8).abs().clamp(0.0, 1.0) *
          ChatMessageMenuReactions.appearSpread.inMilliseconds;
      final total = _appear.duration!.inMilliseconds;
      final scale = _appear.drive(
        CurveTween(
          curve: Interval(
            delay / total,
            (delay + ChatMessageMenuReactions.appearDuration.inMilliseconds) /
                total,
            curve: Curves.easeOutQuint,
          ),
        ),
      );
      // A slot takes its press where it will be.
      return AnimatedBuilder(
        animation: scale,
        child: child,
        builder: (context, child) => Transform.scale(
          scale: scale.value,
          transformHitTests: false,
          child: child,
        ),
      );
    }

    Widget slotOf(int index, double width) => _HoverSlot(
      layout: layout,
      child: _ReactionSlot(
        key: _slotKeys[reactions[index]],
        chosen: widget.chosen.contains(reactions[index]),
        frame: (child) => appearing(index, width, child),
        reaction: reactions[index],
        builder: widget.reactionBuilder,
        layout: layout,
        onSelect: _onSelect,
      ),
    );
    _shown = null;
    if (!expands) {
      return _surface(
        context,
        radius: radius,
        content: _scrolling(context, reactions, layout, slotOf),
      );
    }
    switch (layout) {
      case ChatMessageMenuStripLayout$Sheet(:final pull):
        final count = layout.shownBesideControl(
          reactions.length,
          width: MediaQuery.widthOf(context),
        );
        final shown = _shown = _Shown(
          layout: layout,
          reactions: reactions.take(count).toList(growable: false),
          next: reactions.elementAtOrNull(count),
          direction: Directionality.of(context),
        );
        return _StripBox(
          pull: _pull,
          shown: shown,
          child: _surface(
            context,
            radius: radius,
            content: _pulled(shown, pull, slotOf, appearing),
          ),
        );
      case ChatMessageMenuStripLayout$Popup(:final shownAtRest):
        final room = math.max<double>(0, MediaQuery.widthOf(context) - 12);
        return _surface(
          context,
          radius: radius,
          content: _FillsMenu(
            size: Size(
              math.min(
                layout.widthFor(math.min(reactions.length + 1, shownAtRest)),
                room,
              ),
              layout.height,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) => _expanding(
                reactions,
                layout.shownBesideControl(
                  reactions.length,
                  width: constraints.maxWidth,
                ),
                layout,
                (index) => slotOf(index, constraints.maxWidth),
              ),
            ),
          ),
        );
    }
  }

  Widget _surface(
    BuildContext context, {
    required BorderRadius radius,
    required Widget content,
  }) {
    if (widget.surfaceBuilder case final builder?) {
      return builder(
        context,
        ChatMessageMenuSurface.reactions(cornerRadius: radius.topLeft.x),
        Material(type: MaterialType.transparency, child: content),
      );
    }
    final menuTheme = ChatScrollTheme.menuOf(context);
    final colorScheme = Theme.of(context).colorScheme;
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

/// What a phone's strip that expands shows.
@immutable
final class _Shown {
  const _Shown({
    required this.layout,
    required this.reactions,
    required this.next,
    required this.direction,
  });

  final ChatMessageMenuStripLayout layout;

  /// Those with a slot at rest.
  final List<Reaction> reactions;

  /// The one a pull brings out.
  final Reaction? next;

  final TextDirection direction;

  ChatMessageMenuStripFrame frameAt(double pull) {
    final frame = ChatMessageMenuStripFrame.of(
      layout,
      shown: reactions.length,
      pull: pull,
      hasNext: next != null,
    );
    return switch (direction) {
      TextDirection.ltr => frame,
      TextDirection.rtl => frame.mirrored,
    };
  }

  bool sameFramesAs(_Shown other) =>
      other.layout == layout &&
      other.reactions.length == reactions.length &&
      (other.next == null) == (next == null) &&
      other.direction == direction;
}

/// Puts a strip's slots where its frame has them, in its surface.
class _StripFrameDelegate extends MultiChildLayoutDelegate {
  _StripFrameDelegate(this.shown, this.pull) : super(relayout: pull);

  /// The reaction a pull brings out.
  static const Object next = 'next';

  /// The control.
  static const Object control = 'control';

  final _Shown shown;
  final ValueListenable<double> pull;

  @override
  void performLayout(Size size) {
    final frame = shown.frameAt(pull.value);
    void place(Object id, Rect? slot) {
      if (!hasChild(id)) return;
      if (slot == null) {
        layoutChild(id, BoxConstraints.tight(Size.zero));
        positionChild(id, Offset.zero);
        return;
      }
      layoutChild(id, BoxConstraints.tight(slot.size));
      positionChild(id, slot.topLeft - frame.surface.topLeft);
    }

    for (final (i, slot) in frame.slots.indexed) {
      place(i, slot);
    }
    place(next, frame.next);
    place(control, frame.control);
  }

  @override
  bool shouldRelayout(_StripFrameDelegate oldDelegate) =>
      !identical(oldDelegate.pull, pull) ||
      !oldDelegate.shown.sameFramesAs(shown);
}

/// The box of a phone's strip: what lays it out sees it as it is at rest, and
/// its surface, [child], has the rect of the frame.
class _StripBox extends SingleChildRenderObjectWidget {
  const _StripBox({
    required this.pull,
    required this.shown,
    required super.child,
  });

  final ValueListenable<double> pull;
  final _Shown shown;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderStripBox(pull, shown);

  @override
  void updateRenderObject(BuildContext context, _RenderStripBox renderObject) {
    renderObject.shown = shown;
  }
}

class _RenderStripBox extends RenderShiftedBox {
  _RenderStripBox(this._pull, this._shown) : super(null);

  final ValueListenable<double> _pull;

  _Shown _shown;
  set shown(_Shown value) {
    final same = value.sameFramesAs(_shown);
    _shown = value;
    if (!same) markNeedsLayout();
  }

  Size get _rest => _shown.frameAt(0).size;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _pull.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _pull.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  double computeMinIntrinsicWidth(double height) => _rest.width;

  @override
  double computeMaxIntrinsicWidth(double height) => _rest.width;

  @override
  double computeMinIntrinsicHeight(double width) => _rest.height;

  @override
  double computeMaxIntrinsicHeight(double width) => _rest.height;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_rest);

  @override
  void performLayout() {
    size = constraints.constrain(_rest);
    final child = this.child;
    if (child == null) return;
    final surface = _shown.frameAt(_pull.value).surface;
    child.layout(BoxConstraints.tight(surface.size));
    (child.parentData! as BoxParentData).offset = surface.topLeft;
  }
}

class _ReactionSlot extends StatelessWidget {
  const _ReactionSlot({
    required this.reaction,
    required this.chosen,
    required this.frame,
    required this.builder,
    required this.layout,
    required this.onSelect,
    super.key,
  });

  final Reaction reaction;
  final bool chosen;

  /// What the slot's content is shown through; the slot is measured around it.
  final Widget Function(Widget child) frame;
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

    final content = switch ((builder, reaction)) {
      (final builder?, _) => builder(context, reaction, select),
      (null, Reaction$Emoji(:final emoji)) => _EmojiSlot(
        emoji: emoji,
        layout: layout,
        onTap: select,
      ),
      (null, Reaction$Custom()) => const SizedBox.shrink(),
    };
    if (!chosen) return frame(content);
    final marked = layout.chosenScale == 1
        ? content
        : Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.square(
                dimension: layout.slot.width - 2,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.1),
                    shape: const CircleBorder(),
                  ),
                ),
              ),
              Transform.scale(
                scale: layout.chosenScale,
                transformHitTests: false,
                child: content,
              ),
            ],
          );
    return Semantics(selected: true, child: frame(marked));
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
    type: MaterialType.transparency,
    child: InkResponse(
      onTap: onTap,
      // The feedback sits on the picture, not on the taller slot.
      radius: layout.pressRadius,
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
