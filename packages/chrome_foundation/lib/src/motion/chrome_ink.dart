import 'dart:math' as math;

import 'package:chrome_foundation/src/motion/chrome_ink_scale.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:chrome_foundation/src/motion/chrome_press_nesting.dart';
import 'package:chrome_foundation/src/motion/pointer_menu_motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The **press feedback** of a chrome button or menu row, one per platform
/// family.
enum ChromeInkKind {
  /// Android: a ripple grows from the touch over 225 ms (fast out, slow in),
  /// its colour fading in over the first 75 ms, and fades over 150 ms once
  /// the press ends. The press ends for good, with no tap, once the finger
  /// moves more than [ChromeInkTiming.rippleSlop] outside the target.
  ripple,

  /// iOS: the highlight fills the target at once while pressed and fades
  /// over 300 ms once the press ends. A finger more than
  /// [ChromeInkTiming.highlightSlop] outside the target drops the highlight
  /// (the same fade); back within it, the highlight returns at once, and a
  /// lift there taps.
  highlight,

  /// A desktop: the hover fill while the mouse is over the target, and a
  /// ripple from the press that grows over 650 ms (ease out quint) and fades
  /// over 200 ms once the press ends. Leaving the target ends the press, with
  /// no click.
  pointer;

  /// The kind of [platform]'s family.
  static ChromeInkKind forPlatform(TargetPlatform platform) =>
      switch (platform) {
        TargetPlatform.macOS ||
        TargetPlatform.windows ||
        TargetPlatform.linux => ChromeInkKind.pointer,
        TargetPlatform.iOS => ChromeInkKind.highlight,
        TargetPlatform.android ||
        TargetPlatform.fuchsia => ChromeInkKind.ripple,
      };
}

/// The timings of [ChromeInk]. Literal: feedback that keeps pace with the
/// finger is not slowed by a speed, only removed by an instant one.
abstract final class ChromeInkTiming {
  /// How long an Android ripple takes to grow.
  static const Duration rippleGrow = Duration(milliseconds: 225);

  /// How long an Android ripple's colour takes to come in.
  static const Duration rippleIn = Duration(milliseconds: 75);

  /// How long an Android ripple takes to fade once the press ends.
  static const Duration rippleFade = Duration(milliseconds: 150);

  /// The curve an Android ripple grows on (fast out, slow in).
  static const Curve rippleCurve = Cubic(0.4, 0, 0.2, 1);

  /// How long an iOS highlight takes to fade once the press ends.
  static const Duration highlightFade = Duration(milliseconds: 300);

  /// The opacity of an iOS glyph button's glyph while pressed: the bar
  /// buttons beside a text field press by dimming their glyph, not with a
  /// fill (see [ChromeInk.onHighlightChanged]).
  static const double glyphDimOpacity = 0.4;

  /// How long such a glyph takes to come back once the press ends.
  static const Duration glyphRestore = Duration(milliseconds: 200);

  /// How far outside its target an Android press may move and stay pressed:
  /// the platform's touch slop.
  static const double rippleSlop = 8;

  /// How far outside its target an iOS press may move and stay highlighted.
  static const double highlightSlop = 70;
}

/// A target that answers a press with the platform's [ChromeInkKind]
/// feedback, drawn over [child] inside [borderRadius] (or a circle of
/// [circleRadius] around its centre), and calls [onTap].
///
/// [color] is the ripple's or the highlight's colour; [hoverColor], when
/// given, fills the target while a mouse is over it (only for
/// [ChromeInkKind.pointer]). Only the primary button presses; a secondary
/// click is left to the host's context handlers. A null [onTap] draws
/// nothing and takes no
/// press. Under an instant motion speed nothing ripples: the target shows the
/// highlight while pressed.
///
/// A press cancels as the platform's does: moving off the target (as each
/// [ChromeInkKind] says), a scroll or a drag that takes the pointer, or a
/// cancelled pointer ends the feedback as a release does, and no tap
/// follows.
///
/// Presses nest: while a press target inside [child] is pressed (another
/// [ChromeInk], or a host target that joins through [ChromePressNesting]),
/// this one draws no feedback, does not scale, hides its hover fill and
/// reports no highlight. Only the innermost pressed target answers. The tap
/// is not part of it: the gesture arena decides that, so a target inside
/// that [yieldsTap] still leaves the tap to this one.
class ChromeInk extends StatefulWidget {
  /// A pressable [child].
  const ChromeInk({
    required this.child,
    required this.color,
    required this.onTap,
    this.kind,
    this.hoverColor,
    this.borderRadius = BorderRadius.zero,
    this.circleRadius,
    this.behindChild = false,
    this.onHighlightChanged,
    this.scale,
    this.yieldsTap = false,
    this.pressableAt,
    super.key,
  }) : assert(
         !yieldsTap || onTap == null,
         'A target that yields its tap never calls onTap: the recognizer '
         'above it takes the tap. Pass onTap: null.',
       );

  /// What is pressed.
  final Widget child;

  /// The colour of the ripple or the highlight.
  final Color color;

  /// The fill under a hovering mouse, or null for none.
  final Color? hoverColor;

  /// Called on a tap; null disables the target.
  final VoidCallback? onTap;

  /// The feedback, or null for the running platform's.
  final ChromeInkKind? kind;

  /// The corners the feedback is clipped to.
  final BorderRadiusGeometry borderRadius;

  /// Draw the feedback in a circle of this radius around the centre instead
  /// of the box.
  final double? circleRadius;

  /// Whether the hover fill and the press are painted behind [child] rather
  /// than over it.
  ///
  /// Over the child (the default) a translucent feedback tints whatever the
  /// child draws, an opaque icon or image included. A menu row whose fill is
  /// opaque takes it behind: over its label, an opaque fill would hide it.
  final bool behindChild;

  /// Told whether the feedback shows: true when a press lands or comes back
  /// over the target, false when it leaves, ends or is cancelled.
  ///
  /// For a target whose press is drawn on its child as well (a glyph that
  /// dims while pressed), which then follows the same press, slop and
  /// cancel as the feedback.
  final ValueChanged<bool>? onHighlightChanged;

  /// How the whole target (child and feedback) scales while pressed, or null
  /// for none. A [ChromeInkBounce] is the Android card's and button's press,
  /// a [ChromeInkInset] the iOS one's; it runs beside the feedback and
  /// follows the same press, slop and cancel.
  final ChromeInkScale? scale;

  /// Whether the target only shows the press and leaves the tap to a
  /// recognizer above it.
  ///
  /// A target inside a list that arbitrates every tap on its rows itself (a
  /// chat body's part, which in message selection toggles the message
  /// instead) must not win the tap: a press recognizer of its own, deeper
  /// in the tree, would win the arena on the pointer's up and the list
  /// would never see the tap. With this set the feedback follows the press
  /// as usual, and on the pointer's up the target leaves the gesture arena
  /// before it is swept, so the list's recognizer takes the tap. [onTap] is
  /// then null (asserted: a yielding target with a tap callback would never
  /// call it) and the target still presses; the cursor and the semantics
  /// tap stay the host's.
  final bool yieldsTap;

  /// Whether a press starting at a point (in the target's coordinates)
  /// presses the target; null presses anywhere.
  ///
  /// For a target holding parts that answer a press of their own (a link in
  /// its text, a button with its own feedback), so the target's feedback
  /// does not run under them.
  final bool Function(Offset localPosition)? pressableAt;

  @override
  State<ChromeInk> createState() => _ChromeInkState();
}

class _ChromeInkState extends State<ChromeInk>
    with TickerProviderStateMixin, ChromePressNesting<ChromeInk> {
  // How far the ripple has grown, 0 to 1.
  late final AnimationController _grow = AnimationController(vsync: this);
  // The ripple's or the highlight's alpha, 0 to 1.
  late final AnimationController _alpha = AnimationController(vsync: this);
  // The scale of the target itself; unbounded, since a bounce curve may
  // overshoot 1 on release.
  late final AnimationController _scale = AnimationController.unbounded(
    value: 1,
    vsync: this,
  );
  Offset _origin = Offset.zero;
  var _hovered = false;
  // A press is down; for a highlight it may be away from the target.
  var _pressed = false;
  // The press is over the target.
  var _shown = false;
  // A target inside took this press: it is followed, and nothing is drawn
  // for it. Decided when the press starts and kept until the next one,
  // since a press ceded halfway must not come back as a fade of feedback
  // that never showed.
  var _ceded = false;

  ChromeInkKind get _kind =>
      widget.kind ?? ChromeInkKind.forPlatform(defaultTargetPlatform);

  // Read when the scope changes, not at use: a press can end while the
  // target is being removed, when its ancestors can no longer be looked up.
  var _instant = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _instant = (ChromeMotionScope.maybeOf(context) ?? ChromeMotionData.standard)
        .speed
        .isInstant;
  }

  @override
  void dispose() {
    _grow.dispose();
    _alpha.dispose();
    _scale.dispose();
    super.dispose();
  }

  void _setShown(bool shown) {
    if (_shown == shown) return;
    _shown = shown;
    if (!_ceded) widget.onHighlightChanged?.call(shown);
  }

  // A target inside is pressed while this one shows its own press (a second
  // finger): the feedback stops at once, without a fade.
  void _cede() {
    if (!_pressed || _ceded) return;
    if (_shown) widget.onHighlightChanged?.call(false);
    _scaleUp();
    _ceded = true;
    _alpha
      ..stop()
      ..value = 0;
  }

  @override
  void didChangeDescendantPressed() {
    if (hasPressedDescendant) _cede();
    // The hover fill follows the press inside. A target inside may be
    // reporting from its deactivation, with the tree locked.
    if (!_hovered || !mounted) return;
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  void _scaleDown() {
    final scale = widget.scale;
    final width = context.size?.width;
    if (scale == null || width == null || _instant || _ceded) return;
    _scale
        .animateTo(
          scale.pressedScale(width),
          duration: scale.pressDuration,
          curve: scale.pressCurve,
        )
        .ignore();
  }

  void _scaleUp() {
    final scale = widget.scale;
    if (scale == null || _ceded) return;
    if (_instant) {
      _scale
        ..stop()
        ..value = 1;
      return;
    }
    _scale
        .animateTo(
          1,
          duration: scale.releaseDuration,
          curve: scale.releaseCurve,
        )
        .ignore();
  }

  bool get _enabled => widget.onTap != null || widget.yieldsTap;

  void _down(Offset position) {
    if (!_enabled) return;
    _pressed = true;
    // The deepest target under the pointer is told of the down first, so a
    // press inside has already reported here.
    _ceded = hasPressedDescendant;
    _setShown(true);
    setOwnPressed(pressed: true);
    if (_ceded) return;
    _scaleDown();
    setState(() => _origin = position);
    if (_instant) {
      _grow.value = 1;
      _alpha.value = 1;
      return;
    }
    switch (_kind) {
      case ChromeInkKind.ripple:
        _grow
          ..duration = ChromeInkTiming.rippleGrow
          ..forward(from: 0).ignore();
        _alpha
          ..duration = ChromeInkTiming.rippleIn
          ..forward(from: 0).ignore();
      case ChromeInkKind.pointer:
        _grow
          ..duration = PointerMenuTiming.rippleGrow
          ..forward(from: 0).ignore();
        _alpha.value = 1;
      case ChromeInkKind.highlight:
        _grow.value = 1;
        _alpha.value = 1;
    }
  }

  // Whether [position] is near enough to the target to keep the press.
  bool _over(Offset position) {
    final size = context.size;
    if (size == null) return false;
    final slop = switch (_kind) {
      ChromeInkKind.ripple => ChromeInkTiming.rippleSlop,
      ChromeInkKind.highlight => ChromeInkTiming.highlightSlop,
      ChromeInkKind.pointer => 0.0,
    };
    return (Offset.zero & size).inflate(slop).contains(position);
  }

  void _move(Offset position) {
    if (!_pressed) return;
    final over = _over(position);
    if (over == _shown) return;
    switch (_kind) {
      case ChromeInkKind.highlight:
        _setShown(over);
        if (over) {
          if (!_ceded) _alpha.value = 1;
        } else {
          _fade();
        }
      case ChromeInkKind.ripple || ChromeInkKind.pointer:
        // Off the target the press is over; it does not come back.
        _cancel();
    }
  }

  void _up(Offset position) {
    if (!_pressed) return;
    // A yielding target's tap is the recognizer's above it.
    final tap = !widget.yieldsTap && _shown && _over(position);
    _cancel();
    if (tap) widget.onTap?.call();
  }

  void _cancel() {
    if (!_pressed) return;
    _pressed = false;
    _scaleUp();
    if (_shown && !_ceded) _fade();
    _setShown(false);
    setOwnPressed(pressed: false);
  }

  void _fade() {
    if (_instant) {
      _alpha.value = 0;
      return;
    }
    _alpha.duration = switch (_kind) {
      ChromeInkKind.ripple => ChromeInkTiming.rippleFade,
      ChromeInkKind.pointer => PointerMenuTiming.rippleFade,
      ChromeInkKind.highlight => ChromeInkTiming.highlightFade,
    };
    _alpha.reverse().ignore();
  }

  Widget _scaled(Widget child) {
    if (widget.scale == null) return child;
    return AnimatedBuilder(
      animation: _scale,
      child: child,
      builder: (context, child) =>
          Transform.scale(scale: _scale.value, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    final hover = _kind == ChromeInkKind.pointer ? widget.hoverColor : null;
    final ink = _InkPainter(
      grow: _grow,
      alpha: _alpha,
      kind: _kind,
      origin: _origin,
      color: widget.color,
      hover: enabled && _hovered && !hasPressedDescendant ? hover : null,
      radius: widget.borderRadius.resolve(Directionality.maybeOf(context)),
      circleRadius: widget.circleRadius,
    );
    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      onEnter: (event) {
        if (hover != null && event.kind == PointerDeviceKind.mouse) {
          setState(() => _hovered = true);
        }
      },
      onExit: (_) {
        if (_hovered) setState(() => _hovered = false);
      },
      child: Semantics(
        onTap: widget.onTap,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          gestures: <Type, GestureRecognizerFactory>{
            if (enabled)
              _PressRecognizer:
                  GestureRecognizerFactoryWithHandlers<_PressRecognizer>(
                    () => _PressRecognizer(debugOwner: this),
                    (recognizer) => recognizer
                      ..yields = widget.yieldsTap
                      ..pressableAt = widget.pressableAt
                      ..onDown = _down
                      ..onMove = _move
                      ..onUp = _up
                      ..onCancel = _cancel,
                  ),
          },
          child: _scaled(
            CustomPaint(
              painter: widget.behindChild ? ink : null,
              foregroundPainter: widget.behindChild ? null : ink,
              child: ChromePressScope(parent: this, child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

/// One press on a [ChromeInk], of the primary button only: reported at once
/// on the pointer's down,
/// followed as it moves, and ended by its up, or cancelled when another
/// recognizer takes the pointer (a scroll or a drag that moves first) or the
/// pointer is cancelled.
///
/// It competes for the pointer until it moves past the touch slop; once it
/// holds the pointer it keeps it wherever it goes, so the target can follow
/// a finger that leaves and comes back. An up is reported once the pointer
/// is won, as a tap's is.
final class _PressRecognizer extends PrimaryPointerGestureRecognizer {
  _PressRecognizer({super.debugOwner})
    : super(preAcceptSlopTolerance: kTouchSlop, postAcceptSlopTolerance: null);

  ValueChanged<Offset>? onDown;
  ValueChanged<Offset>? onMove;
  ValueChanged<Offset>? onUp;
  VoidCallback? onCancel;

  /// Whether the press leaves the arena on the pointer's up, so a
  /// recognizer above takes the tap (`ChromeInk.yieldsTap`).
  bool yields = false;

  /// Where a press may start (`ChromeInk.pressableAt`); a pointer down
  /// elsewhere is not tracked at all, so it never enters the arena.
  bool Function(Offset localPosition)? pressableAt;

  var _won = false;
  Offset? _upAt;

  // Only the primary button presses (a finger's or a stylus's contact is
  // one): a secondary or middle click is for the host's context handlers.
  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      event.buttons & kPrimaryButton != 0 &&
      (pressableAt?.call(event.localPosition) ?? true) &&
      super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    // One press at a time.
    if (state != GestureRecognizerState.ready) return;
    _won = false;
    _upAt = null;
    super.addAllowedPointer(event);
    onDown?.call(event.localPosition);
  }

  @override
  void handlePrimaryPointer(PointerEvent event) {
    switch (event) {
      case PointerMoveEvent(:final localPosition):
        onMove?.call(localPosition);
      case PointerUpEvent(:final localPosition) when yields:
        // The up is dispatched to the recognizers before the arena is
        // swept: leaving now hands the tap to whoever else holds the
        // pointer. The release runs as a cancel does (the same path).
        onUp?.call(localPosition);
        resolve(GestureDisposition.rejected);
      case PointerUpEvent(:final localPosition):
        _upAt = localPosition;
        if (_won) _finish();
      case PointerCancelEvent():
        _end();
      default:
        break;
    }
  }

  @override
  void acceptGesture(int pointer) {
    super.acceptGesture(pointer);
    if (pointer != primaryPointer) return;
    _won = true;
    if (_upAt != null) _finish();
  }

  @override
  void rejectGesture(int pointer) {
    super.rejectGesture(pointer);
    if (pointer == primaryPointer) _end();
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    // An up still waiting for the arena is told when it resolves; anything
    // else that stops the tracking ends the press.
    if (_upAt == null) onCancel?.call();
    super.didStopTrackingLastPointer(pointer);
  }

  void _finish() {
    final at = _upAt;
    _upAt = null;
    if (at != null) onUp?.call(at);
  }

  void _end() {
    _upAt = null;
    onCancel?.call();
  }

  @override
  String get debugDescription => 'chrome ink press';
}

class _InkPainter extends CustomPainter {
  _InkPainter({
    required this.grow,
    required this.alpha,
    required this.kind,
    required this.origin,
    required this.color,
    required this.hover,
    required this.radius,
    required this.circleRadius,
  }) : super(repaint: Listenable.merge([grow, alpha]));

  final Animation<double> grow;
  final Animation<double> alpha;
  final ChromeInkKind kind;
  final Offset origin;
  final Color color;
  final Color? hover;
  final BorderRadius radius;
  final double? circleRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final clip = switch (circleRadius) {
      final r? =>
        Path()..addOval(Rect.fromCircle(center: box.center, radius: r)),
      null => Path()..addRRect(radius.toRRect(box)),
    };
    canvas
      ..save()
      ..clipPath(clip);
    if (hover case final fill?) canvas.drawPaint(Paint()..color = fill);
    final a = alpha.value;
    if (a > 0) {
      final paint = Paint()..color = color.withValues(alpha: color.a * a);
      switch (kind) {
        case ChromeInkKind.highlight:
          canvas.drawPaint(paint);
        case ChromeInkKind.ripple || ChromeInkKind.pointer:
          final reach = _farthest(box, origin);
          final t = kind == ChromeInkKind.ripple
              ? ChromeInkTiming.rippleCurve.transform(grow.value)
              : Curves.easeOutQuint.transform(grow.value);
          canvas.drawCircle(origin, reach * t, paint);
      }
    }
    canvas.restore();
  }

  static double _farthest(Rect box, Offset from) => [
    box.topLeft,
    box.topRight,
    box.bottomLeft,
    box.bottomRight,
  ].map((corner) => (corner - from).distance).reduce(math.max);

  @override
  bool shouldRepaint(_InkPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.origin != origin ||
      oldDelegate.color != color ||
      oldDelegate.hover != hover ||
      oldDelegate.radius != radius ||
      oldDelegate.circleRadius != circleRadius;
}
