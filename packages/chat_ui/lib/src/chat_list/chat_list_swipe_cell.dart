import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatListController,
        ChatListSwipe,
        ChatListSwipeBlock,
        ChatListSwipeEffect,
        ChatListSwipePhase,
        ChatListSwipePolicy,
        ChatSwipeForm,
        ChatSwipeOffer;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// The geometry of what a chat list row swiped aside shows under it, in
/// logical pixels from the row's end edge.
@immutable
final class ChatListSwipeStyle {
  /// A style; the defaults are Android's.
  const ChatListSwipeStyle({
    this.iconEnd = 43,
    this.iconBox = 36,
    this.glyph = 24,
    this.iconBand = 52,
    this.labelSize = 13,
    this.labelMaxWidth = 80,
    this.wrappedLabelSize = 11,
    this.wrappedLabelMaxWidth = 82,
    this.wrappedLabelLift = 4,
    this.lead = 8,
    this.cornerRadius = 8,
  });

  /// Android's look.
  static const ChatListSwipeStyle $Android = ChatListSwipeStyle();

  /// How far the glyph's centre is from the row's end edge; the label
  /// centres under it.
  final double iconEnd;

  /// The glyph's box, square.
  final double iconBox;

  /// The glyph drawn in [iconBox].
  final double glyph;

  /// The glyph's box and the label's line together, centred in the row:
  /// the box's top is half the rest of the row's height down.
  final double iconBand;

  /// The label's size on one line.
  final double labelSize;

  /// The widest the label is on one line.
  final double labelMaxWidth;

  /// The label's size when it does not fit one line.
  final double wrappedLabelSize;

  /// The widest a wrapped label is.
  final double wrappedLabelMaxWidth;

  /// How far a wrapped label sits higher.
  final double wrappedLabelLift;

  /// How far the fill reaches under the row's moving edge, so its rounded
  /// corners show no gap.
  final double lead;

  /// The radius the row's trailing corners round to while it is aside.
  final double cornerRadius;
}

/// A chat list row that swipes aside from its end edge to show its one
/// swipe action under it ([ChatListSwipe] runs each touch; this draws).
///
/// The row follows the finger. Under it, from the row's moving edge to the
/// list's edge, is the action's fill, its glyph centred
/// [ChatListSwipeStyle.iconEnd] from the edge and its words under the
/// glyph. Past the threshold a circle of the reveal colour grows from the
/// glyph to the row's far corner and the glyph bounces, each crossing
/// felt; back under it the circle shrinks. The row's trailing corners
/// round while it is aside.
///
/// A release past the threshold (or a fling) commits: a spring-back action
/// runs at once and the row comes back, still showing the action it ran;
/// a fly-out action flies the row out of the list and runs when it is
/// out ([onFlownOut] then tells the list to keep the row's slot empty). A
/// row that is still listed [ChromeSwipeTiming.flyOutHold] later (its
/// action refused) comes back.
///
/// The swipe is the [controller]'s: one row at a time
/// ([ChatListController.startSwipe]), refused while chats are selected or
/// an open runs, and dropped (the row coming back without a commit) when
/// selection turns on meanwhile. [blocks] adds the list's own reasons,
/// asked at each down (the rows sliding, a preview up). [offer] is asked
/// at each down too, so a changed setting or chat takes the next touch; a
/// row it answers null for does not swipe.
///
/// Wants a `ChromeThemeScope` (chat list tokens), a `ChromeStringsScope`
/// (chat list strings) and a `ChromeTextRoot` above it.
class ChatListSwipeCell extends StatefulWidget {
  /// [child] swiping aside to offer [offer] for [chat] (null: the archive
  /// row) under [controller].
  const ChatListSwipeCell({
    required this.controller,
    required this.chat,
    required this.offer,
    required this.child,
    this.policy = ChatListSwipePolicy.$Android,
    this.style = ChatListSwipeStyle.$Android,
    this.blocks,
    this.onFlownOut,
    this.onReturned,
    super.key,
  });

  /// The list's controller: the one swipe at a time, the commit.
  final ChatListController controller;

  /// The row's chat; null for the archive row.
  final CachedChatId? chat;

  /// What the row offers now; null for no swipe.
  final ValueGetter<ChatSwipeOffer?> offer;

  /// The gesture rules.
  final ChatListSwipePolicy policy;

  /// The geometry under the row.
  final ChatListSwipeStyle style;

  /// The list's own reasons the row may not swipe now, asked at each down.
  final Set<ChatListSwipeBlock> Function()? blocks;

  /// The row flew out and its action ran.
  final VoidCallback? onFlownOut;

  /// A row that flew out came back (its action left it listed).
  final VoidCallback? onReturned;

  /// The row.
  final Widget child;

  @override
  State<ChatListSwipeCell> createState() => _ChatListSwipeCellState();
}

class _ChatListSwipeCellState extends State<ChatListSwipeCell>
    with TickerProviderStateMixin {
  // How far the row is aside, in pixels toward its start.
  late final AnimationController _slide = AnimationController.unbounded(
    vsync: this,
  )..addListener(_onSlide);
  late final AnimationController _reveal = AnimationController(vsync: this);
  late final AnimationController _bounce = AnimationController(vsync: this);
  late final AnimationController _corners = AnimationController(vsync: this);

  ChatListSwipe? _session;
  // What the row shows under it: the session's offer while one runs, so a
  // row springing back shows the action it ran, not the chat's new state.
  ChatSwipeOffer? _shown;
  double _width = 0;
  double _toStart = -1;
  bool _armed = false;
  bool _out = false;
  // The controller took this row's swipe ([ChatListController.startSwipe]).
  bool _started = false;
  Timer? _hold;

  @override
  void initState() {
    super.initState();
    widget.controller.addSelectionListener(_onSelection);
  }

  @override
  void didUpdateWidget(ChatListSwipeCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeSelectionListener(_onSelection);
      widget.controller.addSelectionListener(_onSelection);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final speed = ChromeMotionScope.of(context).speed;
    _reveal.duration = speed.scale(ChromeSwipeTiming.reveal.duration);
    _bounce.duration = speed.scale(ChromeSwipeTiming.bounce.duration);
    _corners.duration = speed.scale(ChromeSwipeTiming.corners.duration);
  }

  @override
  void dispose() {
    _hold?.cancel();
    widget.controller.removeSelectionListener(_onSelection);
    // A row gone mid-swipe (its chat left the list) ends the swipe.
    if (_started) widget.controller.reportSwipe(ChatListSwipePhase.settled);
    _slide.dispose();
    _reveal.dispose();
    _bounce.dispose();
    _corners.dispose();
    super.dispose();
  }

  MotionSpec _spec(MotionSpec spec) =>
      spec.withSpeed(ChromeMotionScope.of(context).speed);

  // --- The gesture ----------------------------------------------------------

  bool _onDown(Offset position, PointerDeviceKind kind) {
    final offer = widget.offer();
    final box = context.findRenderObject();
    if (offer == null || _session != null || _out) return false;
    if (box is! RenderBox || !box.hasSize) return false;
    final direction = Directionality.of(context);
    final session = ChatListSwipe(
      offer: offer,
      width: box.size.width,
      policy: widget.policy,
      direction: direction,
      slop: computeHitSlop(kind, MediaQuery.maybeGestureSettingsOf(context)),
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
    final blocks = {
      ...widget.controller.swipeBlocks,
      ...?widget.blocks?.call(),
    };
    if (session.down(position, blocks: blocks) == ChatListSwipeEffect.decline) {
      return false;
    }
    _session = session;
    _width = box.size.width;
    _toStart = direction == TextDirection.rtl && widget.policy.mirrorInRtl
        ? 1
        : -1;
    return true;
  }

  // A move of the finger: answers whether the drag is now the row's (true),
  // not the row's (false), or not decided yet (null).
  bool? _onMove(Offset position) {
    final session = _session;
    if (session == null) return false;
    final effect = session.move(position);
    switch (effect) {
      case ChatListSwipeEffect.decline:
        _session = null;
        return false;
      case ChatListSwipeEffect.claim:
        if (!widget.controller.startSwipe(widget.chat, session.offer)) {
          session.cancel();
          _session = null;
          return false;
        }
        _started = true;
        setState(() => _shown = session.offer);
        _follow(session);
        return true;
      case ChatListSwipeEffect.feel:
        _feel();
        _follow(session);
        return true;
      case ChatListSwipeEffect.commit || null:
        if (session.following) _follow(session);
        return switch (session.phase) {
          ChatListSwipePhase.pending => null,
          ChatListSwipePhase.idle => false,
          _ => true,
        };
    }
  }

  void _follow(ChatListSwipe session) {
    _slide.value = session.revealed;
    widget.controller.reportSwipe(session.phase);
  }

  void _feel() {
    if (widget.policy.feelsThreshold) ChromeCues.play(ChromeMoment.swipeArmed);
  }

  void _onUp(Offset velocity) {
    final session = _session;
    if (session == null) return;
    final wasFollowing = session.following;
    final effect = session.up(velocity);
    if (!wasFollowing) {
      _session = null;
      return;
    }
    _release(session, effect);
  }

  void _onCancel() {
    final session = _session;
    if (session == null) return;
    final wasFollowing = session.following;
    session.cancel();
    if (!wasFollowing) {
      _session = null;
      return;
    }
    _release(session, null);
  }

  // The drag went to another (the list, a long press): a pending swipe is
  // let go.
  void _onRejected() {
    final session = _session;
    if (session == null) return;
    final wasFollowing = session.following;
    session.block(ChatListSwipeBlock.listDragging);
    if (!wasFollowing) {
      _session = null;
      return;
    }
    _release(session, null);
  }

  void _onSelection(Set<CachedChatId> selected) {
    final session = _session;
    if (session == null || selected.isEmpty) return;
    final wasFollowing = session.following;
    session.block(ChatListSwipeBlock.selecting);
    if (!wasFollowing) {
      _session = null;
      return;
    }
    _release(session, null);
  }

  // The finger left a following row: it springs back or flies out.
  void _release(ChatListSwipe session, ChatListSwipeEffect? effect) {
    widget.controller.reportSwipe(session.phase);
    if (effect == ChatListSwipeEffect.commit) widget.controller.commitSwipe();
    switch (session.phase) {
      case ChatListSwipePhase.flying:
        final spec = _spec(ChromeSwipeTiming.flyOut);
        unawaited(
          _slide
              .animateTo(_width, duration: spec.duration, curve: spec.curve)
              .then((_) => _settle(session)),
        );
      case ChatListSwipePhase.springing:
        final spec = _spec(ChromeSwipeTiming.springBack);
        unawaited(
          _slide
              .animateTo(0, duration: spec.duration, curve: spec.curve)
              .then((_) => _settle(session)),
        );
      case ChatListSwipePhase.idle ||
          ChatListSwipePhase.pending ||
          ChatListSwipePhase.tracking ||
          ChatListSwipePhase.armed ||
          ChatListSwipePhase.settled:
        break;
    }
  }

  void _settle(ChatListSwipe session) {
    if (!mounted || !identical(_session, session)) return;
    final flewOut = session.phase == ChatListSwipePhase.flying;
    final effect = session.settle();
    _session = null;
    if (flewOut) {
      _out = true;
      widget.onFlownOut?.call();
    }
    if (effect == ChatListSwipeEffect.commit) widget.controller.commitSwipe();
    widget.controller.reportSwipe(ChatListSwipePhase.settled);
    _started = false;
    if (flewOut) {
      // The action takes the chat out of the list, and the row with it; a
      // row still here after the hold comes back.
      _hold = Timer(ChromeSwipeTiming.flyOutHold, _comeBack);
    }
  }

  void _comeBack() {
    if (!mounted) return;
    final spec = _spec(ChromeSwipeTiming.springBack);
    unawaited(
      _slide.animateTo(0, duration: spec.duration, curve: spec.curve).then((_) {
        if (!mounted) return;
        _out = false;
        widget.onReturned?.call();
      }),
    );
  }

  // --- What plays under the row ---------------------------------------------

  void _onSlide() {
    final aside = _slide.value != 0;
    if (aside &&
        _corners.status != AnimationStatus.forward &&
        _corners.value < 1) {
      unawaited(_corners.forward());
    } else if (!aside &&
        _corners.value > 0 &&
        _corners.status != AnimationStatus.reverse) {
      unawaited(_corners.reverse());
    }
    final armed =
        _width > 0 && _slide.value >= _width * widget.policy.threshold;
    if (armed == _armed) return;
    _armed = armed;
    if (armed) {
      unawaited(_reveal.forward());
      if (!_bounce.isAnimating) unawaited(_bounce.forward(from: 0));
    } else {
      unawaited(_reveal.reverse());
      if (_bounce.isCompleted) _bounce.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    gestures: {
      _SwipeRecognizer: GestureRecognizerFactoryWithHandlers<_SwipeRecognizer>(
        () => _SwipeRecognizer(debugOwner: this),
        (recognizer) => recognizer
          ..trackpad = widget.policy.trackpad
          ..onDown = _onDown
          ..onMove = _onMove
          ..onUp = _onUp
          ..onCancel = _onCancel
          ..onRejected = _onRejected,
      ),
    },
    // One shape at rest and aside, so the row (and the recognizer's
    // pointer) is never rebuilt as the swipe starts.
    child: AnimatedBuilder(
      animation: Listenable.merge([_slide, _reveal, _bounce, _corners]),
      child: widget.child,
      builder: (context, row) {
        final aside = _slide.value;
        final shown = _shown;
        final showing = shown != null && (aside != 0 || _corners.value != 0);
        final radius = Radius.circular(
          widget.style.cornerRadius * _corners.value,
        );
        final fromRight = _toStart < 0;
        return Stack(
          fit: StackFit.passthrough,
          clipBehavior: showing ? Clip.hardEdge : Clip.none,
          children: [
            Positioned.fill(
              child: showing
                  ? _SwipeUnder(
                      offer: shown,
                      aside: aside,
                      fromRight: fromRight,
                      reveal: ChromeSwipeTiming.reveal.curve.transform(
                        _reveal.value,
                      ),
                      bounce: _bounceScale(_bounce.value),
                      style: widget.style,
                    )
                  : const SizedBox.shrink(),
            ),
            Transform.translate(
              offset: Offset(aside * _toStart, 0),
              child: ClipRRect(
                clipBehavior: showing ? Clip.antiAlias : Clip.none,
                borderRadius: fromRight
                    ? BorderRadius.horizontal(right: radius)
                    : BorderRadius.horizontal(left: radius),
                child: row,
              ),
            ),
          ],
        );
      },
    ),
  );

  // The glyph's scale at [t] of its bounce: up 10 % in the first third,
  // down to 5 % under in the second, back in the last.
  static double _bounceScale(double t) {
    if (t == 0 || t == 1) return 1;
    if (t < 0.33) return 1 + 0.1 * (t / 0.33);
    if (t < 0.66) return 1 + 0.1 - 0.15 * ((t - 0.33) / 0.34);
    return 1 - 0.05 + 0.05 * ((t - 0.67) / 0.33);
  }
}

/// What a row swiped aside shows under it: the fill, the reveal circle,
/// the glyph and the words, laid out from the edge the row leaves.
class _SwipeUnder extends StatelessWidget {
  const _SwipeUnder({
    required this.offer,
    required this.aside,
    required this.fromRight,
    required this.reveal,
    required this.bounce,
    required this.style,
  });

  final ChatSwipeOffer offer;
  final double aside;
  final bool fromRight;
  final double reveal;
  final double bounce;
  final ChatListSwipeStyle style;

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.chatListOf(context);
    final strings = ChromeStringsScope.chatListOf(context).swipe;
    final (fill, circle) = switch (offer.form) {
      ChatSwipeForm.unarchive ||
      ChatSwipeForm.pinArchive => (tokens.swipeReveal, tokens.swipe),
      ChatSwipeForm.delete => (tokens.swipeDelete, tokens.swipeReveal),
      _ => (tokens.swipe, tokens.swipeReveal),
    };
    final (icon, label) = switch (offer.form) {
      ChatSwipeForm.archive => (ChromeIconId.archive, strings.archive),
      ChatSwipeForm.unarchive => (ChromeIconId.unarchive, strings.unarchive),
      ChatSwipeForm.pin => (ChromeIconId.pin, strings.pin),
      ChatSwipeForm.unpin => (ChromeIconId.unpin, strings.unpin),
      ChatSwipeForm.read => (ChromeIconId.markRead, strings.read),
      ChatSwipeForm.unread => (ChromeIconId.markUnread, strings.unread),
      ChatSwipeForm.mute => (ChromeIconId.mute, strings.mute),
      ChatSwipeForm.unmute => (ChromeIconId.unmute, strings.unmute),
      ChatSwipeForm.delete => (ChromeIconId.delete, strings.delete),
      ChatSwipeForm.hideArchive => (ChromeIconId.moveUp, strings.hideArchive),
      ChatSwipeForm.pinArchive => (ChromeIconId.pin, strings.pinArchive),
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final iconTop = (height - style.iconBand) / 2;
        final words = _SwipeLabel.of(
          context,
          label: label,
          color: tokens.onSwipe,
          style: style,
        );
        // The label is clipped to the room the row has left.
        final room = math.min(aside, width);
        Widget atEnd(double end, double top, double size, Widget child) =>
            Positioned(
              top: top,
              width: size,
              left: fromRight ? width - end - size / 2 : null,
              right: fromRight ? null : width - end - size / 2,
              child: child,
            );
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _SwipeFillPainter(
                  fill: fill,
                  circle: circle,
                  covered: width - aside - style.lead,
                  centre: Offset(
                    width - style.iconEnd,
                    iconTop + style.iconBox / 2,
                  ),
                  reveal: reveal,
                  fromRight: fromRight,
                ),
              ),
            ),
            atEnd(
              style.iconEnd,
              iconTop,
              style.iconBox,
              SizedBox.square(
                dimension: style.iconBox,
                child: Transform.scale(
                  scale: bounce,
                  child: Center(
                    child: ChromeIcon(
                      icon,
                      size: style.glyph,
                      color: tokens.onSwipe,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              bottom: 0,
              width: room,
              left: fromRight ? null : 0,
              right: fromRight ? 0 : null,
              child: ClipRect(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      top: iconTop + style.iconBox - words.lift,
                      width: words.width,
                      left: fromRight
                          ? room - style.iconEnd - words.width / 2
                          : null,
                      right: fromRight
                          ? null
                          : room - style.iconEnd - words.width / 2,
                      child: words.text,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The action's words, measured once by the painter that lays them out:
/// one line at [ChatListSwipeStyle.labelSize] when they fit, else the
/// smaller size, a little higher.
final class _SwipeLabel {
  const _SwipeLabel(this.text, this.width, this.lift);

  factory _SwipeLabel.of(
    BuildContext context, {
    required String label,
    required Color color,
    required ChatListSwipeStyle style,
  }) {
    final base = ChromeTypography.of(
      context,
    ).copyWith(color: color, fontWeight: FontWeight.w500, height: 1.2);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    (TextStyle, double, int) measure(double size, double max) {
      final textStyle = base.copyWith(fontSize: size);
      final painter = TextPainter(
        text: TextSpan(text: label, style: textStyle),
        textDirection: direction,
        textAlign: TextAlign.center,
        textScaler: scaler,
      )..layout(maxWidth: max);
      final lines = painter.computeLineMetrics().length;
      final width = painter.width;
      painter.dispose();
      return (textStyle, width, lines);
    }

    var (textStyle, width, lines) = measure(
      style.labelSize,
      style.labelMaxWidth,
    );
    var lift = 0.0;
    if (lines > 1) {
      (textStyle, width, lines) = measure(
        style.wrappedLabelSize,
        style.wrappedLabelMaxWidth,
      );
      lift = style.wrappedLabelLift;
    }
    return _SwipeLabel(
      Text(
        label,
        style: textStyle,
        textAlign: TextAlign.center,
        textScaler: scaler,
      ),
      width.ceilToDouble(),
      lift,
    );
  }

  final Widget text;
  final double width;
  final double lift;
}

/// A row held still part way aside, showing what its swipe [offer] draws
/// under it: the action's fill, glyph and words, as [ChatListSwipeCell]
/// draws them mid-swipe. For a setting that picks the list's swipe action.
///
/// [child] is the row; it sits [aside] of its width toward its start, its
/// trailing corners rounded. A null [offer] (no swipe) shows the row at
/// rest. Mirrored in right-to-left text as the swipe is under [policy].
///
/// Wants a `ChromeThemeScope` (chat list tokens), a `ChromeStringsScope`
/// (chat list strings) and a `ChromeTextRoot` above it.
class ChatListSwipePreview extends StatelessWidget {
  /// [child] held [aside] of its width away, [offer] under it.
  const ChatListSwipePreview({
    required this.offer,
    required this.child,
    this.aside = 0.3,
    this.policy = ChatListSwipePolicy.$Android,
    this.style = ChatListSwipeStyle.$Android,
    super.key,
  }) : assert(
         aside >= 0 && aside <= 1,
         'aside is a share of the row width, from 0 to 1',
       );

  /// What the swipe does; null shows the row at rest.
  final ChatSwipeOffer? offer;

  /// The row.
  final Widget child;

  /// How far the row is aside, as a share of its width.
  final double aside;

  /// The gesture rules: whether the swipe mirrors in right-to-left text.
  final ChatListSwipePolicy policy;

  /// The geometry under the row.
  final ChatListSwipeStyle style;

  @override
  Widget build(BuildContext context) {
    final shown = offer;
    if (shown == null) return child;
    final fromRight =
        Directionality.of(context) != TextDirection.rtl || !policy.mirrorInRtl;
    return LayoutBuilder(
      builder: (context, constraints) {
        final away = constraints.maxWidth * aside;
        final radius = Radius.circular(style.cornerRadius);
        return ClipRect(
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              Positioned.fill(
                child: _SwipeUnder(
                  offer: shown,
                  aside: away,
                  fromRight: fromRight,
                  reveal: 0,
                  bounce: 1,
                  style: style,
                ),
              ),
              Transform.translate(
                offset: Offset(fromRight ? -away : away, 0),
                child: ClipRRect(
                  borderRadius: fromRight
                      ? BorderRadius.horizontal(right: radius)
                      : BorderRadius.horizontal(left: radius),
                  child: child,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The fill from just under the row's moving edge to the list's edge, and
/// the reveal circle growing over it from the glyph to the far corner.
class _SwipeFillPainter extends CustomPainter {
  _SwipeFillPainter({
    required this.fill,
    required this.circle,
    required this.covered,
    required this.centre,
    required this.reveal,
    required this.fromRight,
  });

  final Color fill;
  final Color circle;
  // How much of the width the row still covers, less the lead: the fill
  // starts there, counted from the edge the row leaves toward.
  final double covered;
  // The glyph's centre, as if the row left toward the left.
  final Offset centre;
  final double reveal;
  final bool fromRight;

  @override
  void paint(Canvas canvas, Size size) {
    if (!fromRight) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final area = Rect.fromLTRB(
      covered.clamp(0, size.width),
      0,
      size.width,
      size.height,
    );
    canvas
      ..save()
      ..clipRect(area)
      ..drawRect(area, Paint()..color = fill);
    if (reveal > 0) {
      // To the corner farthest from the glyph: the bottom of the start edge.
      final far = (centre - Offset(0, size.height)).distance;
      canvas.drawCircle(centre, far * reveal, Paint()..color = circle);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SwipeFillPainter old) =>
      old.fill != fill ||
      old.circle != circle ||
      old.covered != covered ||
      old.centre != centre ||
      old.reveal != reveal ||
      old.fromRight != fromRight;
}

/// A row's swipe drag: one pointer (a finger, or a trackpad's pan when
/// [trackpad]), its moves handed to the cell, which says when the drag is
/// the row's; the arena is asked then, so the list's vertical drag and a
/// row's long press still win what is theirs.
class _SwipeRecognizer extends OneSequenceGestureRecognizer {
  _SwipeRecognizer({super.debugOwner});

  bool trackpad = false;
  bool Function(Offset position, PointerDeviceKind kind)? onDown;
  bool? Function(Offset position)? onMove;
  void Function(Offset velocity)? onUp;
  VoidCallback? onCancel;
  VoidCallback? onRejected;

  int? _pointer;
  VelocityTracker? _velocity;
  bool _accepted = false;
  bool _ended = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_pointer != null) return;
    if (!(onDown?.call(event.position, event.kind) ?? false)) return;
    _begin(event, event.position);
  }

  @override
  bool isPointerPanZoomAllowed(PointerPanZoomStartEvent event) =>
      trackpad && super.isPointerPanZoomAllowed(event);

  @override
  void addAllowedPointerPanZoom(PointerPanZoomStartEvent event) {
    if (_pointer != null) return;
    // A pan reports its offset from its start, not a position.
    if (!(onDown?.call(Offset.zero, event.kind) ?? false)) return;
    _begin(event, Offset.zero);
  }

  void _begin(PointerEvent event, Offset origin) {
    _pointer = event.pointer;
    _accepted = false;
    _ended = false;
    _velocity = VelocityTracker.withKind(event.kind)
      ..addPosition(event.timeStamp, origin);
    startTrackingPointer(event.pointer, event.transform);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer || _ended) return;
    switch (event) {
      case PointerMoveEvent(:final position, :final timeStamp):
        _velocity?.addPosition(timeStamp, position);
        _moved(position);
      case PointerPanZoomUpdateEvent(:final pan, :final timeStamp):
        _velocity?.addPosition(timeStamp, pan);
        _moved(pan);
      case PointerUpEvent() || PointerPanZoomEndEvent():
        _ended = true;
        onUp?.call(_velocity?.getVelocity().pixelsPerSecond ?? Offset.zero);
        _finish(event.pointer);
      case PointerCancelEvent():
        _ended = true;
        onCancel?.call();
        _finish(event.pointer);
      default:
    }
  }

  void _moved(Offset position) {
    switch (onMove?.call(position)) {
      case true when !_accepted:
        _accepted = true;
        resolve(GestureDisposition.accepted);
      case false:
        _ended = true;
        _finish(_pointer!);
      case true || null:
        break;
    }
  }

  void _finish(int pointer) {
    if (!_accepted) resolve(GestureDisposition.rejected);
    stopTrackingPointer(pointer);
  }

  @override
  void acceptGesture(int pointer) {}

  @override
  void rejectGesture(int pointer) {
    if (pointer != _pointer || _ended) return;
    _ended = true;
    onRejected?.call();
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _pointer = null;
    _velocity = null;
    _accepted = false;
  }

  @override
  String get debugDescription => 'chat list row swipe';
}
