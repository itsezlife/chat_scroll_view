import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view/src/chat_widgets/chat_scroll_theme.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_actions.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_picker.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_slots.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_layout.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_pull.dart';
import 'package:content_model/content_model.dart'
    show Reaction, Reaction$Custom, Reaction$Emoji;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show HapticFeedback;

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

  // The shown slots, by reaction, the control's, and the one a pull brings
  // out.
  final Map<Reaction, GlobalKey> _slotKeys = {};
  final GlobalKey _controlKey = GlobalKey();
  final GlobalKey _nextKey = GlobalKey();
  Reaction? _next;

  ChatMessageMenuExpandBuilder? get _control => widget.expandBuilder;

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
    final strip = _globalRectOf(box);
    final slots = {
      for (final MapEntry(:key, :value) in _slotKeys.entries)
        if (value.currentContext?.findRenderObject() case final RenderBox slot)
          key: _globalRectOf(slot),
    };
    final pull = _pull.value;
    final layout = widget.layout.expanding;
    final control = switch ((
      _controlKey.currentContext?.findRenderObject(),
      _control,
    )) {
      (final RenderBox slot, final builder?) => (
        slot: _globalRectOf(slot),
        picture: (BuildContext context) => builder(
          context,
          ChatMessageMenuExpandSlot(
            layout: layout,
            pull: AlwaysStoppedAnimation(pull),
            onExpand: () {},
          ),
        ),
      ),
      _ => null,
    };
    final how = layout.pull;
    if (how == null || pull == 0) {
      return ChatMessageMenuStripSlots(
        strip: strip,
        slots: slots,
        control: control,
      );
    }
    final grown = how.grownBy(pull);
    final next = _nextKey.currentContext?.findRenderObject();
    return ChatMessageMenuStripSlots(
      strip: Rect.fromLTRB(
        strip.left,
        strip.top - grown,
        strip.right,
        strip.bottom + grown,
      ),
      slots: {
        ...slots,
        if ((_next, next) case (final reaction?, final RenderBox slot))
          reaction: _globalRectOf(slot),
      },
      control: control,
      atRest: ChatMessageMenuStripSlots(
        strip: strip,
        slots: {
          for (final (index, MapEntry(:key, :value)) in slots.entries.indexed)
            key: value.shift(
              Offset(
                _startSign *
                    how.shiftOf(
                      _startOf(index, layout),
                      width: strip.width,
                      pull: pull,
                    ),
                0,
              ),
            ),
        },
        control: control,
      ),
    );
  }

  static double _startOf(int index, ChatMessageMenuStripLayout layout) =>
      layout.padding.left + index * (layout.slot.width + layout.spacing);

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
    if ((was > 1) != (now > 1)) HapticFeedback.selectionClick().ignore();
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

  // The first [shown] of [reactions] and the control at the end.
  Widget _expanding(
    List<Reaction> reactions,
    int shown,
    ChatMessageMenuStripLayout layout,
    Widget Function(int index) slotOf, {
    Widget Function(Widget control)? controlFrame,
  }) {
    final slot = ChatMessageMenuExpandSlot(
      layout: layout,
      pull: _pull,
      onExpand: _expand,
    );
    final Widget control = KeyedSubtree(
      key: _controlKey,
      child: Builder(
        builder: (context) => widget.expandBuilder!(context, slot),
      ),
    );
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
          if (layout.fillsMenu) const Spacer(),
          controlFrame?.call(control) ?? control,
        ],
      ),
    );
  }

  // A phone's strip, which follows a pull: its slots make room and the next
  // reaction comes out beside the control.
  Widget _pulled(
    List<Reaction> reactions,
    int shown,
    ChatMessageMenuStripLayout layout,
    ChatMessageMenuStripPull how,
    Widget Function(int index, double width) slotOf,
    Widget Function(int index, double width, Widget child) appearing,
  ) {
    final width = layout.widthFor(shown + 1);
    final sign = _startSign;
    _next = shown < reactions.length ? reactions[shown] : null;
    return GestureDetector(
      onHorizontalDragStart: (_) => _pull.stop(),
      onHorizontalDragUpdate: (details) => _onPull(details, how),
      onHorizontalDragEnd: (_) => _onPullEnd(how, lifted: true),
      onHorizontalDragCancel: () => _onPullEnd(how, lifted: false),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _expanding(
            reactions,
            shown,
            layout,
            (index) => AnimatedBuilder(
              animation: _pull,
              child: slotOf(index, width),
              builder: (context, child) => Transform.translate(
                offset: Offset(
                  -sign *
                      how.shiftOf(
                        _startOf(index, layout),
                        width: width,
                        pull: _pull.value,
                      ),
                  0,
                ),
                child: child,
              ),
            ),
            controlFrame: (control) => appearing(shown, width, control),
          ),
          if (_next case final next?)
            AnimatedBuilder(
              animation: _pull,
              // Made anew for each pull: it comes in as a slot does.
              builder: (context, _) => _pull.value <= 0
                  ? const SizedBox.shrink()
                  : PositionedDirectional(
                      // Its picture is where the pull says, the slot around.
                      start:
                          how.nextStart(
                            _startOf(shown - 1, layout),
                            width: width,
                            pull: _pull.value,
                          ) -
                          (layout.slot.width - layout.picture) / 2,
                      top: 0,
                      child: IgnorePointer(
                        child: ExcludeSemantics(
                          child: Transform.scale(
                            scale: how.nextScale(_pull.value),
                            child: _ReactionSlot(
                              key: _nextKey,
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
    final Widget content;
    if (expands) {
      final room = math.max<double>(0, MediaQuery.widthOf(context) - 12);
      content = switch (layout) {
        ChatMessageMenuStripLayout$Sheet() => switch (layout.shownBesideControl(
          reactions.length,
          width: MediaQuery.widthOf(context),
        )) {
          final shown => SizedBox(
            width: math.min(layout.widthFor(shown + 1), room),
            height: layout.height,
            child: _pulled(
              reactions,
              shown,
              layout,
              layout.pull,
              slotOf,
              appearing,
            ),
          ),
        },
        ChatMessageMenuStripLayout$Popup(:final shownAtRest) => _FillsMenu(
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
      };
    } else {
      content = _scrolling(context, reactions, layout, slotOf);
    }
    return switch (layout.pull) {
      final how? when expands => _Grown(
        pull: _pull,
        how: how,
        // The slots keep their height in the middle of a strip that grows.
        child: _surface(
          context,
          radius: radius,
          content: Align(widthFactor: 1, heightFactor: 1, child: content),
        ),
      ),
      _ => _surface(context, radius: radius, content: content),
    };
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

/// A strip's surface, [child], grown above and below by a pull; what lays the
/// strip out sees its own height.
class _Grown extends SingleChildRenderObjectWidget {
  const _Grown({required this.pull, required this.how, required super.child});

  final ValueListenable<double> pull;
  final ChatMessageMenuStripPull how;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGrown(pull, how);

  @override
  void updateRenderObject(BuildContext context, _RenderGrown renderObject) {
    renderObject.how = how;
  }
}

class _RenderGrown extends RenderShiftedBox {
  _RenderGrown(this._pull, this._how) : super(null);

  final ValueListenable<double> _pull;

  ChatMessageMenuStripPull _how;
  set how(ChatMessageMenuStripPull value) {
    if (value == _how) return;
    _how = value;
    markNeedsLayout();
  }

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
  Size computeDryLayout(BoxConstraints constraints) =>
      child?.getDryLayout(constraints) ?? constraints.smallest;

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    final own = child.getDryLayout(constraints);
    final grown = _how.grownBy(_pull.value);
    child.layout(BoxConstraints.tight(Size(own.width, own.height + grown * 2)));
    size = own;
    (child.parentData! as BoxParentData).offset = Offset(0, -grown);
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
