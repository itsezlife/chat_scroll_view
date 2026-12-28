import 'package:chat_scroll_view/src/chat_widgets/chat_markdown_body.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_message_change_params.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_selectable_message.dart';
import 'package:chat_scroll_view/src/chat_widgets/render_chat_message_change_transition.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

export 'package:chat_scroll_view/src/chat_widgets/chat_message_change_params.dart';
export 'package:chat_scroll_view/src/chat_widgets/render_chat_message_change_transition.dart'
    show RenderChatMessageChangeTransition, ChatMessageChangePaintSample;

/// Slots for [ChatMessageChangeTransition].
enum ChatMessageChangeSlot {
  /// Optional band above content (sender name).
  header,

  /// Incoming body text.
  content,

  /// Incoming meta (time / edited / status) — laid out at final width.
  meta,

  /// Outgoing body text retained for crossfade.
  outgoingContent,

  /// Outgoing meta retained for crossfade.
  outgoingMeta,
}

/// Builds the meta row; [editedOpacity] is the **visual** fade for “edited”.
///
/// Hosts must **reserve** edited-label width even when [editedOpacity] is 0
/// so bubble layout stays final for the whole change animation. Collapsing
/// the label out of the tree mid-flight changes layout size while deltas are
/// frozen.
typedef ChatMessageChangeMetaBuilder =
    Widget Function(BuildContext context, double editedOpacity);

/// Message change transition (edit morph).
///
/// Layout size jumps to the **incoming** settled bubble immediately. Background
/// bounds animate via paint deltas; old/new text crossfade inside a clip of
/// that painted background (250ms list-item cubic).
class ChatMessageChangeTransition extends StatefulWidget {
  /// Creates a change-transition bubble host.
  const ChatMessageChangeTransition({
    required this.contentIdentity,
    required this.content,
    required this.metaBuilder,
    required this.color,
    required this.borderRadius,
    required this.outgoing,
    this.selectedColor,
    this.header,
    this.boundsIdentity,
    this.edited = false,
    this.spacing = 8,
    this.padding = EdgeInsets.zero,
    this.boxShadow,
    super.key,
  });

  /// Changes when the body text (or other morph identity) changes.
  final Object contentIdentity;

  /// Changes when the message changes size with its text the same (its
  /// reactions): the bubble and the time move to their new place, and
  /// nothing crossfades. A change that moves neither is not animated, and
  /// one told while another is on its way to the same place leaves that one
  /// its pace.
  final Object? boundsIdentity;

  /// Optional sender / forward band.
  final Widget? header;

  /// Incoming body.
  final Widget content;

  /// Meta row; rebuilds with [editedOpacity] during edited-enter.
  final ChatMessageChangeMetaBuilder metaBuilder;

  /// When true, meta includes an “edited” label (drives edited-enter).
  final bool edited;

  /// Outgoing bubble — width deltas prefer the leading edge.
  final bool outgoing;

  /// Bubble fill.
  final Color color;

  /// Optional bubble fill when this message row is selected.
  ///
  /// When non-null, [ChatSelectionStateScope] reports that this message is
  /// selected, and the active [ChatSelectionPolicy.appliesSelectedColorToBubble]
  /// is true, this color replaces [color].
  final Color? selectedColor;

  /// Bubble corners.
  final BorderRadiusGeometry borderRadius;

  /// Insets around header + content + meta.
  final EdgeInsetsGeometry padding;

  /// Last-line packing gap for content + meta.
  final double spacing;

  /// Optional drop shadow under the painted bubble.
  final List<BoxShadow>? boxShadow;

  @override
  State<ChatMessageChangeTransition> createState() =>
      _ChatMessageChangeTransitionState();
}

class _ChatMessageChangeTransitionState
    extends State<ChatMessageChangeTransition>
    with SingleTickerProviderStateMixin {
  /// Made by the first change: most messages are never edited while shown,
  /// and every row would otherwise build a controller and its ticker.
  AnimationController? _controller;

  ChatMessageChangeParams _params = ChatMessageChangeParams.settled;

  /// Where the change on its way ends: the bubble and the time in it.
  ({Rect background, Offset meta})? _end;

  Widget? _outgoingContent;
  Widget? _outgoingMeta;

  AnimationController get _animation => _controller ??=
      AnimationController(
          vsync: this,
          duration: ChatMessageChangeParams.duration,
        )
        ..addListener(_onTick)
        ..addStatusListener(_onStatus);

  /// This transition's render object. The state reads the laid-out bubble
  /// and meta from it rather than through global keys, which every row
  /// would register and drop as it enters and leaves the list.
  RenderChatMessageChangeTransition? get _render {
    final render = context.findRenderObject();
    return render is RenderChatMessageChangeTransition ? render : null;
  }

  @override
  void didUpdateWidget(covariant ChatMessageChangeTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    final textChanged = oldWidget.contentIdentity != widget.contentIdentity;
    final editedEnter = !oldWidget.edited && widget.edited;
    final boundsChanged = oldWidget.boundsIdentity != widget.boundsIdentity;
    if (textChanged || editedEnter || boundsChanged) {
      _beginChange(
        outgoingContent: oldWidget.content,
        outgoingIdentity: oldWidget.contentIdentity,
        textChanged: textChanged,
        editedEnter: editedEnter,
      );
    }
  }

  @override
  void dispose() {
    _controller
      ?..removeListener(_onTick)
      ..removeStatusListener(_onStatus)
      ..dispose();
    super.dispose();
  }

  void _onTick() {
    final curved = ChatMessageChangeParams.curve.transform(
      _animation.value.clamp(0.0, 1.0),
    );
    setState(() {
      _params = _params.atProgress(curved);
    });
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (!mounted) return;
    setState(() {
      _outgoingContent = null;
      _outgoingMeta = null;
      _params = ChatMessageChangeParams.settled;
    });
  }

  void _beginChange({
    required Widget outgoingContent,
    required Object outgoingIdentity,
    required bool textChanged,
    required bool editedEnter,
  }) {
    // Read before the change lays out: the old bubble and meta.
    final ro = _render;
    final oldBackground = ro != null && ro.hasSize
        ? (ro.lastPaintedBackground == Rect.zero
              ? ro.finalBackgroundRect
              : ro.lastPaintedBackground)
        : null;

    final oldMetaWidth = ro?.metaWidth ?? 0.0;
    final oldMetaOffset = ro?.metaOffset;

    // What the change ends at is known once it is laid out. Until then one
    // that only moves the bounds leaves the running change as it is.
    if (!textChanged && !editedEnter) {
      if ((_controller, _end, oldBackground) case (
        AnimationController(isAnimating: true),
        final end?,
        final painted?,
      )) {
        setState(
          () =>
              _params = _params.toldAgain(painted: painted, to: end.background),
        );
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (_render case final render?
              when render.hasSize &&
                  render.finalBackgroundRect == end.background &&
                  render.metaOffset == end.meta) {
            setState(() => _params = _params.released());
            return;
          }
          _controller?.stop();
          _run(
            oldBackground: painted,
            oldMetaOffset: oldMetaOffset,
            oldMetaWidth: oldMetaWidth,
            textChanged: false,
            editedEnter: false,
          );
        });
        return;
      }
    }

    _controller?.stop();
    setState(() {
      _outgoingContent = textChanged || editedEnter ? outgoingContent : null;
      // Meta is not dual-crossfaded — only body text is.
      // Incoming meta handles edited-enter via opacity + meta paint offset.
      _outgoingMeta = null;
      // Hold painted bg at the previous rect until post-frame installs deltas.
      // Without this, the first layout/paint draws the full final bubble.
      _params = ChatMessageChangeParams(
        progress: 0,
        deltas: ChatMessageChangeDeltas.zero,
        animateMessageText: textChanged,
        animateBackgroundBounds: false,
        animateEditedEnter: editedEnter,
        editedWidthDiff: 0,
        holdPaintedBackground: oldBackground,
        animateFromMetaOffset: oldMetaOffset,
        animateFromMetaWidth: oldMetaWidth,
        shouldAnimateMetaX: editedEnter || oldMetaOffset != null,
      );
    });

    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _run(
        oldBackground: oldBackground,
        oldMetaOffset: oldMetaOffset,
        oldMetaWidth: oldMetaWidth,
        textChanged: textChanged,
        editedEnter: editedEnter,
      );
    });
  }

  /// Starts the change from the old bubble and time to where the message is
  /// laid out now.
  void _run({
    required Rect? oldBackground,
    required Offset? oldMetaOffset,
    required double oldMetaWidth,
    required bool textChanged,
    required bool editedEnter,
  }) {
    final render = _render;
    if (render == null || !render.hasSize) {
      _end = null;
      _animation.forward(from: 0);
      return;
    }
    final newBackground = render.finalBackgroundRect;
    final oldBg = oldBackground ?? newBackground;
    final newMetaWidth = render.metaWidth;

    final editedWidthDiff = editedEnter ? (newMetaWidth - oldMetaWidth) : 0.0;
    final settledMeta = render.metaOffset;

    if (!textChanged &&
        !editedEnter &&
        oldBg == newBackground &&
        oldMetaOffset == settledMeta) {
      setState(() {
        _outgoingContent = null;
        _params = ChatMessageChangeParams.settled;
      });
      return;
    }

    _end = (background: newBackground, meta: settledMeta);
    setState(() {
      if (!textChanged && !editedEnter) _outgoingContent = null;
      _params = ChatMessageChangeParams.begin(
        oldBackground: oldBg,
        newBackground: newBackground,
        textChanged: textChanged,
        editedEnter: editedEnter,
        editedWidthDiff: editedWidthDiff,
        animateFromMetaOffset: oldMetaOffset,
        animateFromMetaWidth: oldMetaWidth,
        settledMetaOffset: settledMeta,
      );
    });
    _animation
      ..duration = ChatMessageChangeParams.duration
      ..forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final editedOpacity = _params.animateEditedEnter
        ? _params.editedLabelOpacity
        : (widget.edited ? 1.0 : 0.0);

    final incomingMeta = _MetaHost(
      builder: widget.metaBuilder,
      editedOpacity: editedOpacity,
      showEdited: widget.edited || _params.animateEditedEnter,
    );

    final selection = ChatSelectionStateScope.maybeOf(context);
    final isSelected = selection?.isSelected ?? false;
    final appliesSelectedColor =
        selection?.policy.appliesSelectedColorToBubble ?? true;
    final effectiveColor =
        (isSelected && appliesSelectedColor && widget.selectedColor != null)
        ? widget.selectedColor!
        : widget.color;

    return _ChatMessageChangeTransition(
      params: _params,
      color: effectiveColor,
      borderRadius: widget.borderRadius,
      padding: widget.padding,
      spacing: widget.spacing,
      boxShadow: widget.boxShadow,
      header: widget.header,
      content: widget.content,
      meta: incomingMeta,
      outgoingContent: _outgoingContent,
      outgoingMeta: _outgoingMeta,
    );
  }
}

class _MetaHost extends StatelessWidget {
  const _MetaHost({
    required this.builder,
    required this.editedOpacity,
    required this.showEdited,
  });

  final ChatMessageChangeMetaBuilder builder;
  final double editedOpacity;
  final bool showEdited;

  @override
  Widget build(BuildContext context) =>
      builder(context, showEdited ? editedOpacity : 0);
}

class _ChatMessageChangeTransition
    extends
        SlottedMultiChildRenderObjectWidget<ChatMessageChangeSlot, RenderBox> {
  const _ChatMessageChangeTransition({
    required this.params,
    required this.color,
    required this.borderRadius,
    required this.padding,
    required this.spacing,
    required this.meta,
    required this.content,
    this.header,
    this.outgoingContent,
    this.outgoingMeta,
    this.boxShadow,
  });

  final ChatMessageChangeParams params;
  final Color color;
  final BorderRadiusGeometry borderRadius;
  final EdgeInsetsGeometry padding;
  final double spacing;
  final List<BoxShadow>? boxShadow;
  final Widget? header;
  final Widget content;
  final Widget meta;
  final Widget? outgoingContent;
  final Widget? outgoingMeta;

  @override
  Iterable<ChatMessageChangeSlot> get slots => ChatMessageChangeSlot.values;

  @override
  Widget? childForSlot(ChatMessageChangeSlot slot) => switch (slot) {
    ChatMessageChangeSlot.header => header,
    ChatMessageChangeSlot.content => content,
    ChatMessageChangeSlot.meta => meta,
    // Outgoing twin is paint-only: must not putBody / attach a selection
    // surface for the same messageId (would orphan the live body's hits).
    ChatMessageChangeSlot.outgoingContent => switch (outgoingContent) {
      final child? => ChatMarkdownBodyRegistration(
        registers: false,
        child: child,
      ),
      null => null,
    },
    ChatMessageChangeSlot.outgoingMeta => outgoingMeta,
  };

  @override
  SlottedContainerRenderObjectMixin<ChatMessageChangeSlot, RenderBox>
  createRenderObject(BuildContext context) => RenderChatMessageChangeTransition(
    params: params,
    color: color,
    borderRadius: borderRadius,
    padding: padding,
    spacing: spacing,
    boxShadow: boxShadow,
    textDirection: Directionality.of(context),
  );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderChatMessageChangeTransition renderObject,
  ) {
    renderObject
      ..params = params
      ..color = color
      ..borderRadius = borderRadius
      ..padding = padding
      ..spacing = spacing
      ..boxShadow = boxShadow
      ..textDirection = Directionality.of(context);
  }
}
