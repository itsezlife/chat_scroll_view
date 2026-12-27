import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_controller.dart';
import 'package:chat_scroll_view/src/util/logger.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

/// Stitch geometry captured when [ChatAnimator.cancelAnimate] aborts a far path.
class StitchCancelSnapshot {
  /// Creates a snapshot of the stitch cancel state.
  const StitchCancelSnapshot({
    required this.targetId,
    required this.measured,
    required this.jumped,
    required this.progress,
    required this.scrollLength,
    required this.towardNewer,
  });

  /// The id of the target message that was being stitched.
  final int targetId;

  /// Whether the stitch was measured.
  final bool measured;

  /// Whether the stitch jumped.
  final bool jumped;

  /// The progress of the stitch.
  final double progress;

  /// The scroll length of the stitch.
  final double scrollLength;

  /// Whether the stitch was toward newer.
  final bool towardNewer;
}

/// Phases of the navigate-select row wash.
enum ChatHighlightPhase {
  /// No overlay and no pending arm.
  idle,

  /// Full-strength wash (hold clock may still be deferred until settle).
  solid,

  /// Opacity declining toward clear after hold (or cancel).
  fading,
}

/// Owns `animateTo` motion and navigate-select highlight for
/// [RenderChatScrollView].
///
/// ## Paths
///
/// - **Close:** target is already built → continuous origin-offset
///   interpolation. Endpoint from [closePathEndOffsetFor] (band alignment, or
///   tail-pin for the known newest).
/// - **Stitch (far):** target not built → capture outgoing rows, teleport,
///   dual-translate paint. Runs only after the load-gate ([isDestinationReady]).
///   No whole-viewport opacity fade.
///
/// [animate] completes with the [AnimateToPath] the flight entered — close,
/// stitch, instant for `duration ≤ 0`, or none when cancelled on the
/// load-gate.
///
/// ## Timing
///
/// Both paths use [travelDuration] + [Curves.easeOutQuint]. Caller
/// duration/curve are hints (`duration ≤ 0` ⇒ instant jump) unless the call
/// keeps its timing.
///
/// ## Highlight
///
/// When `highlight: true`: arm solid at navigate start; hold clock starts /
/// restarts at settle; then [highlightFadeDuration] fade. Host
/// [ChatScrollController.highlight] / [ChatScrollController.jumpTo] with
/// `highlight: true` request the same wash via the controller slot; bind
/// adopts it. Drag / [ChatScrollController.scrollBy] fade an armed wash and
/// hard-clear pending. Default host [jumpTo] / overlay / controller swap /
/// dispose hard-clear. Detach without dispose keeps the slot so a
/// same-controller remount can replay. Deferred pending does not keep the
/// viewport ticker alive — arm from layout/data when the Message is loaded
/// **and** a child exists. Absent or error drops pending and the controller
/// slot (no late-arm). See `docs/architecture/11-animation-integration.md`.
///
/// ## Tick integration
///
/// [tickAnimate] returns close-path scroll delta (stitch mutates
/// [stitchProgress] and returns 0). [tickHighlight] advances hold/fade.
class ChatAnimator implements ChatScrollAnimator {
  /// Creates an animator bound to [controller] and render-object callbacks.
  ChatAnimator({
    required ChatScrollController controller,
    required double? Function(int id) offsetToBuiltMessage,

    /// Whether built [id] intersects the paint band (used for logging / close
    /// path diagnostics — path selection itself is built vs not-built).
    required bool Function(int id) messageIntersectsPaintBand,

    /// Viewport height for travel-scaled duration.
    required double Function() viewportHeight,
    required double Function(
      int targetId,
      double messageHeight,
      double alignment,
    )
    closePathEndOffsetFor,
    required bool Function(int targetId) isTailClosePathTarget,
    required RenderBox? Function(int id) childForId,
    required double Function(RenderBox child) offsetOfChild,
    required double Function(RenderBox child) heightOfChild,
    required bool Function(int id) isHighlightReady,
    required bool Function(int id) shouldDropPendingHighlight,

    /// `true` when [id] is loaded enough for a real destination row (not an
    /// unresolved shimmer stand-in). Load-gate blocks path selection until
    /// this returns true.
    required bool Function(int id) isDestinationReady,

    /// Ask the host/viewport to fetch an around-target destination window
    /// for the navigation load-gate.
    required void Function(int targetId) requestDestinationWindow,

    /// Clear the load-gate destination-window fetch pin.
    required VoidCallback clearDestinationWindow,
    required VoidCallback markNeedsPaint,
    required VoidCallback markNeedsLayout,
    required VoidCallback ensureTicker,
    required VoidCallback cancelFling,
    required VoidCallback cancelOverscroll,

    /// Capture visible outgoing rows before the stitch jump. Render-owned.
    required void Function(int targetId) prepareStitchCapture,

    /// Bake dual-translate into layout offsets when a stitch flight is cancelled.
    required void Function(StitchCancelSnapshot snapshot) onStitchCancelled,

    /// Bake dual-translate at final progress and clear stitch capture on normal
    /// stitch completion. Render-owned.
    required void Function(StitchCancelSnapshot snapshot) onStitchComplete,

    /// The id a flight to [id] lands on: [id], or the known newest when [id]
    /// lies past it (the same clamp a jump gets). Read again while the
    /// load-gate waits, since the known newest can move back under a flight
    /// (a fetch confirms the newest positions empty).
    int Function(int id)? clampTarget,

    /// How far off its place a stitch draws the row [id] now. Render-owned.
    double Function(int id)? stitchShiftOf,
    Duration highlightDuration = const Duration(
      milliseconds: highlightHoldDurationMs,
    ),
    Color highlightColor = const Color(0x280A90F0),
  }) : _controller = controller,
       _offsetToBuiltMessage = offsetToBuiltMessage,
       _messageIntersectsPaintBand = messageIntersectsPaintBand,
       _viewportHeight = viewportHeight,
       _closePathEndOffsetFor = closePathEndOffsetFor,
       _isTailClosePathTarget = isTailClosePathTarget,
       _childForId = childForId,
       _offsetOfChild = offsetOfChild,
       _heightOfChild = heightOfChild,
       _isHighlightReady = isHighlightReady,
       _shouldDropPendingHighlight = shouldDropPendingHighlight,
       _isDestinationReady = isDestinationReady,
       _clampTarget = clampTarget,
       _stitchShiftOf = stitchShiftOf,
       _requestDestinationWindow = requestDestinationWindow,
       _clearDestinationWindow = clearDestinationWindow,
       _markNeedsPaint = markNeedsPaint,
       _markNeedsLayout = markNeedsLayout,
       _ensureTicker = ensureTicker,
       _cancelFling = cancelFling,
       _cancelOverscroll = cancelOverscroll,
       _prepareStitchCapture = prepareStitchCapture,
       _onStitchCancelled = onStitchCancelled,
       _onStitchComplete = onStitchComplete,
       _highlightDuration = highlightDuration,
       _highlightColor = highlightColor;

  /// Legacy constant retained for tests/callers. Path selection no longer uses a
  /// pixel-distance gate: **built → close-path**, **not built → stitch**.
  static const double closeAnimateDistance = 2400;

  /// Floor for travel-scaled [travelDuration] (ms).
  static const int travelDurationMinMs = 300;

  /// Cap for travel-scaled [travelDuration] (ms).
  static const int travelDurationMaxMs = 1300;

  /// Default solid hold after navigate-select settle (ms).
  /// Mapped to [highlightDuration].
  static const int highlightHoldDurationMs = 1000;

  /// Fade length after navigate-select hold ends.
  static const Duration highlightFadeDuration = Duration(milliseconds: 300);

  /// Travel-scaled animate duration for close-path and stitch.
  ///
  /// Formula: `((|travel| / viewportHeight) + 1) * 200` ms, clamped to
  /// [[travelDurationMinMs], [travelDurationMaxMs]].
  /// Longer hops feel deliberate; short hops stay snappy. Same curve family as
  /// stitch so a tall on-screen close hop does not finish much faster than an
  /// equivalent stitch.
  static Duration travelDuration({
    required double travelPx,
    required double viewportHeight,
  }) {
    final vh = viewportHeight <= 0 ? 1.0 : viewportHeight;
    final raw = ((travelPx.abs() / vh) + 1.0) * 200.0;
    final ms = raw
        .clamp(travelDurationMinMs.toDouble(), travelDurationMaxMs.toDouble())
        .round();
    return Duration(milliseconds: ms);
  }

  final ChatScrollController _controller;
  final double? Function(int id) _offsetToBuiltMessage;
  final bool Function(int id) _messageIntersectsPaintBand;
  final double Function() _viewportHeight;
  final double Function(int targetId, double messageHeight, double alignment)
  _closePathEndOffsetFor;
  final bool Function(int targetId) _isTailClosePathTarget;
  final RenderBox? Function(int id) _childForId;
  final double Function(RenderBox child) _offsetOfChild;
  final double Function(RenderBox child) _heightOfChild;
  final bool Function(int id) _isHighlightReady;
  final bool Function(int id) _shouldDropPendingHighlight;
  final bool Function(int id) _isDestinationReady;
  final int Function(int id)? _clampTarget;
  final double Function(int id)? _stitchShiftOf;
  final void Function(int targetId) _requestDestinationWindow;
  final VoidCallback _clearDestinationWindow;
  final VoidCallback _markNeedsPaint;
  final VoidCallback _markNeedsLayout;
  final VoidCallback _ensureTicker;
  final VoidCallback _cancelFling;
  final VoidCallback _cancelOverscroll;
  final void Function(int targetId) _prepareStitchCapture;
  final void Function(StitchCancelSnapshot snapshot) _onStitchCancelled;
  final void Function(StitchCancelSnapshot snapshot) _onStitchComplete;

  /// Last logged progress bucket `0..10` for sparse tick lines.
  int _lastProgressBucket = -1;

  /// Active `animateTo`'s completer, or `null` when no animation is running.
  ///
  /// Completes with [_flightPath] on settle and on cancel.
  Completer<AnimateToPath>? animateCompleter;

  /// Path the in-flight animate entered; [AnimateToPath.none] until
  /// [_beginClose] or [_beginStitch] runs.
  ///
  /// Written beside [_pathStarted] / [farAnimateActive] rather than derived
  /// from them: those are cleared before the completer completes, and path
  /// choice must never read this report back.
  AnimateToPath _flightPath = AnimateToPath.none;

  /// Target id for the in-flight animation; for the close-target branch the
  /// anchor has already been reassigned to this id at the start.
  @override
  int animateTargetId = 0;

  /// Viewport alignment (`0` = top, `1` = bottom) for the in-flight target.
  @override
  double animateAlignment = 0;

  /// Additive pixel offset for the in-flight target (after alignment).
  @override
  double animatePixelOffset = 0;

  /// Anchor pixel offset at animation start (close path).
  double animateStartOffset = 0;

  /// Target anchor offset (close path).
  double animateEndOffset = 0;

  /// Ticker timestamp when the current animation segment started.
  Duration? animateStartTime;

  /// Close-path settle deferred until after the render object applies the
  /// final tick delta and repositions children — avoids fighting
  /// [applyScrollDelta] with a stale [animateEndOffset].
  int? _pendingSettleTargetId;

  /// Total duration of the active `animateTo` (may be rewritten after stitch
  /// measure to scale with scroll length).
  Duration animateDuration = Duration.zero;

  /// Easing curve for the active `animateTo`.
  Curve animateCurve = Curves.linear;

  /// Whether the active `animateTo` keeps the time and the curve it was given,
  /// however far it goes.
  bool keepsTiming = false;

  /// Caller load policy for the in-flight animate.
  AnimateToLoadPolicy loadPolicy = AnimateToLoadPolicy.immediate;

  /// `true` while the navigation load-gate is waiting for a ready destination
  /// (or [preferBuilt] is waiting one layout for a close-path chance).
  bool loadGateWaiting = false;

  /// Alias for [loadGateWaiting] kept for older call sites / debug readers.
  bool get preferBuiltWaiting => loadGateWaiting;
  set preferBuiltWaiting(bool value) => loadGateWaiting = value;

  /// Close or stitch path has been entered for the in-flight animate.
  bool _pathStarted = false;

  /// `true` after one deferred layout request for stitch measure.
  bool _stitchMeasureLayoutAsked = false;

  /// `true` while the far-path stitch is active.
  bool farAnimateActive = false;

  /// `true` after the stitch `jumpTo` has run (at stitch start).
  bool farAnimateJumped = false;

  /// `true` after layout measured [stitchScrollLength].
  bool stitchMeasured = false;

  /// Eased progress `0..1` for dual-translate paint (set each tick).
  double stitchProgress = 0;

  /// Pixel travel for outgoing/incoming translations.
  double stitchScrollLength = 0;

  /// When `true`, outgoing rows exit upward (toward older off top) and
  /// incoming enter from below — typical jump toward newer / tail.
  bool stitchTowardNewer = true;

  /// Viewport height used when scaling stitch duration (set by measure).
  double stitchViewportHeight = 1;

  /// Deprecated alias kept at 1.0 so cancel/paint cleanup that still
  /// references opacity does not flash. Far path no longer fades.
  double get fadeOpacity => 1;

  /// Per-call preference from the active `animateTo`: whether to keep / arm
  /// the navigate-select highlight for this flight.
  bool animateHighlight = true;

  /// Message id receiving the highlight overlay, or `null` when idle.
  int? highlightTargetId;

  /// Highlight waiting for [isHighlightReady] — set when a host request or
  /// navigate starts before the target is a loaded Message with a built child.
  int? pendingHighlightTargetId;

  /// Current [ChatHighlightPhase] for the active overlay.
  ChatHighlightPhase highlightPhase = ChatHighlightPhase.idle;

  /// Ticker time when the solid **hold** clock started (null until settle /
  /// already-there / first tick after [startHighlightHold]).
  Duration? highlightHoldStartTime;

  /// Ticker time when the fade phase started.
  Duration? highlightFadeStartTime;

  /// When true, solid hold elapsed-time is advancing. False while animating
  /// (hold deferred until settle) or before arm.
  bool _holdClockActive = false;

  /// If settle requested hold while still pending arm, start hold on arm.
  bool _startHoldWhenArmed = false;

  /// Current opacity factor (0..1); 1 during solid, declining during fade.
  double highlightFactor = 0;

  /// Solid hold length after settle. Zero disables highlight entirely.
  /// Fade is always [highlightFadeDuration].
  Duration _highlightDuration;

  /// See [highlightDuration] setter.
  Duration get highlightDuration => _highlightDuration;
  set highlightDuration(Duration value) {
    if (_highlightDuration == value) return;
    _highlightDuration = value;
    // Drop in-flight highlight when hold length changes — do not reshape
    // an active fade retroactively. `Duration.zero` clears synchronously.
    if (highlightTargetId != null || pendingHighlightTargetId != null) {
      clearHighlight();
    }
  }

  /// Peak colour of the highlight underlay (alpha scaled by [highlightFactor]).
  Color _highlightColor;

  /// See [highlightColor] setter.
  Color get highlightColor => _highlightColor;
  set highlightColor(Color value) {
    if (_highlightColor == value) return;
    _highlightColor = value;
    if (highlightTargetId != null) _markNeedsPaint();
  }

  /// Whether an `animateTo` is in flight.
  @override
  bool get isAnimating => animateCompleter != null;

  // --- Pixel flight (animateBy) --------------------------------------------
  //
  // A flight by a pixel delta has no target row, so it shares none of the
  // close/stitch state above: its own completer and accounting, ticked by the
  // same [tickAnimate] the render object already drives, so no second Ticker.
  // Exclusive with [animateCompleter]: starting either cancels the other.

  Completer<void>? _byCompleter;
  double _byTotal = 0;
  double _byApplied = 0;
  Duration _byDuration = Duration.zero;
  Curve _byCurve = Curves.linear;
  Duration? _byStartTime;

  @override
  bool get isAnimatingBy => _byCompleter != null;

  @override
  double get animateByPixels => _byTotal;

  @override
  Future<void>? get animateByFuture => _byCompleter?.future;

  @override
  double get travelLeft {
    if (isAnimatingBy) return _byApplied - _byTotal;
    if (!isAnimating) return 0;
    if (farAnimateActive) {
      return _stitchShiftOf?.call(animateTargetId) ??
          stitchScrollLength *
              (1 - stitchProgress) *
              (stitchTowardNewer ? 1 : -1);
    }
    final top = _offsetToBuiltMessage(animateTargetId);
    final child = _childForId(animateTargetId);
    if (top == null || child == null) return _viewportHeight();
    return top -
        _closePathEnd(
          animateTargetId,
          _heightOfChild(child),
          animateAlignment,
          animatePixelOffset,
        );
  }

  /// Whether any programmatic motion ([animate] or [animateBy]) is in flight;
  /// the viewport ticker must keep running while this is `true`.
  bool get isMoving => isAnimating || isAnimatingBy;

  @override
  Future<void> animateBy(
    double pixels, {
    Duration? duration,
    Curve curve = Curves.easeOutQuint,
  }) {
    // Same attention rules as a user drag or [ChatScrollController.scrollBy]:
    // a fling, an edge effect and any highlight yield to the flight.
    _controller.dropHighlightRequest();
    clearHighlight(animated: highlightTargetId != null);
    _cancelOverscroll();
    _cancelFling();
    final completer = Completer<void>();
    _byCompleter = completer;
    _byTotal = pixels;
    _byApplied = 0;
    _byStartTime = null;
    _byCurve = curve;
    _byDuration =
        duration ??
        travelDuration(
          travelPx: pixels,
          viewportHeight: math.max<double>(_viewportHeight(), 1),
        );
    Log.fine(.animate, 'by.start', {
      'pixels': LogFormat.f(pixels),
      'durationMs': _byDuration.inMilliseconds,
    });
    _ensureTicker();
    return completer.future;
  }

  double _tickBy(Duration elapsed) {
    final start = _byStartTime ??= elapsed;
    final totalUs = _byDuration.inMicroseconds;
    final t = totalUs <= 0
        ? 1.0
        : ((elapsed - start).inMicroseconds / totalUs).clamp(0.0, 1.0);
    // Relative accounting (not an absolute anchor target): the anchor may be
    // renormalized or follow-tail may shift it between ticks, and the flight
    // still travels exactly [_byTotal] by its own deltas.
    final target = t >= 1.0 ? _byTotal : _byTotal * _byCurve.transform(t);
    final delta = target - _byApplied;
    _byApplied = target;
    if (t >= 1.0) _finishBy();
    return delta;
  }

  void _finishBy() {
    final completer = _byCompleter;
    _byCompleter = null;
    _byStartTime = null;
    if (completer != null && !completer.isCompleted) completer.complete();
  }

  /// Whether a highlight overlay or deferred arm is active.
  bool get hasHighlight =>
      highlightTargetId != null || pendingHighlightTargetId != null;

  /// Pixel epsilon: treat start/end (or current/desired) as already aligned.
  static const double _settleEpsilon = 1;

  @override
  Future<AnimateToPath> animate(
    int targetId, {
    required Duration duration,
    required Curve curve,
    double alignment = 0.0,
    bool highlight = true,
    AnimateToLoadPolicy loadPolicy = AnimateToLoadPolicy.immediate,
    AnimateToBusyPolicy busyPolicy = AnimateToBusyPolicy.ignore,
    double pixelOffset = 0.0,
    bool keepsTiming = false,
  }) {
    final align = alignment.clamp(0.0, 1.0);

    // A pixel flight owns the origin: another target waits (ignore) or takes
    // over (replace), exactly as against a running animate.
    if (isAnimatingBy) {
      if (busyPolicy != AnimateToBusyPolicy.replace) {
        return Future<AnimateToPath>.value(AnimateToPath.none);
      }
      cancelAnimate(fadeHighlight: false);
    }

    // Same destination → coalesce. Different target → ignore, or cancel and
    // restart immediately when [busyPolicy] is replace.
    final inFlight = animateCompleter;
    if (inFlight != null && !inFlight.isCompleted) {
      final sameTarget =
          animateTargetId == targetId &&
          (animateAlignment - align).abs() < 0.001 &&
          (animatePixelOffset - pixelOffset).abs() < 0.001;
      if (sameTarget && duration > Duration.zero) {
        Log.fine(.animate, 'animate.coalesce', {
          'target': targetId,
          'far': farAnimateActive,
          'measured': stitchMeasured,
          'stitchProgress': farAnimateActive
              ? LogFormat.ratio(stitchProgress)
              : null,
        });
        if (highlight) animateHighlight = true;
        return inFlight.future;
      }
      if (busyPolicy != AnimateToBusyPolicy.replace) {
        Log.fine(.animate, 'animate.ignored', {
          'requested': targetId,
          'running': animateTargetId,
          'far': farAnimateActive,
          'preferBuiltWaiting': preferBuiltWaiting,
          'stitchProgress': farAnimateActive
              ? LogFormat.ratio(stitchProgress)
              : null,
        });
        return Future<AnimateToPath>.value(AnimateToPath.none);
      }
      Log.fine(.animate, 'animate.replace', {
        'requested': targetId,
        'running': animateTargetId,
        'far': farAnimateActive,
        'loadGateWaiting': loadGateWaiting,
      });
      cancelAnimate(fadeHighlight: false);
      // Fall through to start the new animate.
    }

    // Already painted at the aligned seat — no teleport / scroll.
    if (duration > Duration.zero &&
        _isAlreadyAtAlignedTarget(targetId, align, pixelOffset)) {
      Log.fine(.animate, 'animate.alreadyThere', {
        'target': targetId,
        'align': LogFormat.ratio(align),
        'anchorId': _controller.anchorMessageId,
        'anchorY': LogFormat.f(_controller.anchorPixelOffset),
      });
      clearHighlight();
      _cancelOverscroll();
      _cancelFling();
      animateHighlight = highlight;
      // Already-on-screen targets still get navigate-select when requested.
      if (highlight && highlightDuration > Duration.zero) {
        _requestHighlight(targetId, startHold: true);
      }
      return Future<AnimateToPath>.value(AnimateToPath.close);
    }

    // Fresh animate owns attention: drop leftover highlight / stretch.
    clearHighlight();
    _cancelOverscroll();
    if (duration <= Duration.zero) {
      // Zero duration is instant jumpTo — no animation phase and no highlight.
      Log.fine(.animate, 'animate.jumpInstant', {
        'target': targetId,
        'align': LogFormat.ratio(align),
      });
      _controller.jumpTo(targetId, alignment: align, pixelOffset: pixelOffset);
      return Future<AnimateToPath>.value(AnimateToPath.instant);
    }

    animateHighlight = highlight;
    this.loadPolicy = loadPolicy;
    final completer = Completer<AnimateToPath>();
    animateCompleter = completer;
    _flightPath = AnimateToPath.none;
    animateTargetId = targetId;
    animateAlignment = align;
    animatePixelOffset = pixelOffset;
    animateDuration = duration;
    animateCurve = curve;
    this.keepsTiming = keepsTiming;
    animateStartTime = null;
    loadGateWaiting = false;
    _pathStarted = false;
    _stitchMeasureLayoutAsked = false;
    _lastProgressBucket = -1;

    final offsetNow = _offsetToBuiltMessage(targetId);
    final readyNow = _isDestinationReady(targetId);
    Log.fine(.animate, 'animate.start', {
      'target': targetId,
      'align': LogFormat.ratio(animateAlignment),
      'durationMs': duration.inMilliseconds,
      'loadPolicy': loadPolicy.name,
      'highlight': highlight,
      'ready': readyNow,
      'offsetToTarget': offsetNow == null ? 'null' : LogFormat.f(offsetNow),
      'anchorId': _controller.anchorMessageId,
      'anchorY': LogFormat.f(_controller.anchorPixelOffset),
    });

    // Arm highlight at flight start so tint tracks the target through motion.
    if (highlight && highlightDuration > Duration.zero) {
      _requestHighlight(targetId, startHold: false);
    }

    _cancelFling();
    _tryBeginPath();
    _ensureTicker();
    return completer.future;
  }

  /// `true` when [targetId] is built and already at its close-path end Y.
  bool _isAlreadyAtAlignedTarget(
    int targetId,
    double alignment,
    double pixelOffset,
  ) {
    final child = _childForId(targetId);
    if (child == null) return false;
    if (!_isDestinationReady(targetId)) return false;
    final top = _offsetToBuiltMessage(targetId);
    if (top == null) return false;
    final end = _closePathEnd(
      targetId,
      _heightOfChild(child),
      alignment,
      pixelOffset,
    );
    return (top - end).abs() < _settleEpsilon;
  }

  /// Close-path end Y: the viewport's aligned seat plus [pixelOffset]. A
  /// tail-pin target ignores the offset, because the pin owns its geometry.
  double _closePathEnd(
    int targetId,
    double messageHeight,
    double alignment,
    double pixelOffset,
  ) {
    final seat = _closePathEndOffsetFor(targetId, messageHeight, alignment);
    return _isTailClosePathTarget(targetId) ? seat : seat + pixelOffset;
  }

  /// Re-evaluate path after layout during load-gate / preferBuilt wait.
  /// Must not call [markNeedsLayout] / [jumpTo] synchronously — those re-enter
  /// layout.
  ///
  /// Unready destinations stay waiting. Ready destinations select close vs
  /// stitch from built distance only — never invent gap distance, never force
  /// stitch on unresolved shimmers.
  void onLayoutOpportunity({required double viewportHeight}) {
    if (animateCompleter == null || !loadGateWaiting || _pathStarted) {
      return;
    }
    _retargetPastTail();

    if (!_isDestinationReady(animateTargetId)) {
      Log.fine(.animate, 'path.loadGate.stillUnready', {
        'target': animateTargetId,
        'vh': LogFormat.f(viewportHeight),
      });
      // Do not re-request the dest window here — that reasserted the pin and
      // queued a fetch every layout frame, cancelling/restarting in-flight
      // work and busy-looping. Pin + poll from [_enterLoadGateWait] refill.
      return;
    }

    final offsetToTarget = _offsetToBuiltMessage(animateTargetId);
    if (_shouldUseClosePath(offsetToTarget)) {
      Log.fine(.animate, 'path.loadGate.readyClose', {
        'target': animateTargetId,
        'offset': LogFormat.f(offsetToTarget!),
        'vh': LogFormat.f(viewportHeight),
        'bandHit': _messageIntersectsPaintBand(animateTargetId),
      });
      loadGateWaiting = false;
      _beginClose(offsetToTarget);
      return;
    }

    // Ready but far, or ready and not yet built → stitch (deferred).
    Log.fine(.animate, 'path.loadGate.readyStitch', {
      'target': animateTargetId,
      'offset': offsetToTarget == null ? 'null' : LogFormat.f(offsetToTarget),
      'vh': LogFormat.f(viewportHeight),
    });
    loadGateWaiting = false;
    scheduleMicrotask(() {
      if (animateCompleter == null || _pathStarted) return;
      _beginStitch();
    });
  }

  /// Layout finished after stitch jump — supply travel distance and direction.
  ///
  /// [elapsed] anchors the animation clock to this layout so motion starts
  /// without waiting for a later ticker frame.
  void applyStitchMeasure({
    required double scrollLength,
    required bool towardNewer,
    required double viewportHeight,
    Duration? elapsed,
  }) {
    if (!farAnimateActive || stitchMeasured) return;
    stitchScrollLength = math.max(scrollLength, 1);
    stitchTowardNewer = towardNewer;
    stitchViewportHeight = math.max(viewportHeight, 1);
    stitchMeasured = true;
    _stitchMeasureLayoutAsked = false;
    stitchProgress = 0;
    if (!keepsTiming) {
      animateDuration = _stitchDuration(
        stitchScrollLength,
        stitchViewportHeight,
      );
      animateCurve = Curves.easeOutQuint;
    }
    animateStartTime = elapsed;
    _lastProgressBucket = -1;
    Log.fine(.animate, 'stitch.measure', {
      'target': animateTargetId,
      'scrollLen': LogFormat.f(stitchScrollLength),
      'towardNewer': towardNewer,
      'vh': LogFormat.f(stitchViewportHeight),
      'durationMs': animateDuration.inMilliseconds,
      'elapsedUs': elapsed?.inMicroseconds,
    });
    _markNeedsPaint();
  }

  Duration _stitchDuration(double scrollLength, double viewportHeight) =>
      travelDuration(travelPx: scrollLength, viewportHeight: viewportHeight);

  /// Travel-scaled duration + [Curves.easeOutQuint] for close-path motion.
  /// Caller [animate] duration/curve are hints only (stitch overrides the same
  /// way after measure).
  void _applyCloseTravelTiming(double travelPx) {
    if (keepsTiming) return;
    final vh = math.max<double>(_viewportHeight(), 1);
    animateDuration = travelDuration(travelPx: travelPx, viewportHeight: vh);
    animateCurve = Curves.easeOutQuint;
  }

  /// Close path when the target is among current built children.
  ///
  /// Pixel distance alone must not force stitch — tall reverse hops and
  /// scroll-to-tail often land off-band with |offset| ≫ viewport while still
  /// built.
  bool _shouldUseClosePath(double? offsetToTarget) => offsetToTarget != null;

  /// Moves the flight onto the known newest when its target lies past it
  /// ([clampTarget]). Returns whether the target changed.
  ///
  /// A flight to the newest can outlive the newest: the gate fetches the
  /// tail, the fetch confirms its last positions empty (rows the source no
  /// longer serves) and the known newest moves back. Waiting on the empty
  /// position left a scroll to the bottom that never moved.
  bool _retargetPastTail() {
    final clamped = _clampTarget?.call(animateTargetId);
    if (clamped == null || clamped == animateTargetId) return false;
    Log.fine(.animate, 'path.pastTail', {
      'target': animateTargetId,
      'newest': clamped,
    });
    animateTargetId = clamped;
    _controller.syncNavigationPlacementTarget(clamped);
    if (loadGateWaiting) _requestDestinationWindow(clamped);
    return true;
  }

  void _tryBeginPath() {
    _retargetPastTail();
    if (!_isDestinationReady(animateTargetId)) {
      Log.fine(.animate, 'path.loadGate.wait', {
        'target': animateTargetId,
        'loadPolicy': loadPolicy.name,
      });
      _enterLoadGateWait();
      return;
    }

    final offsetToTarget = _offsetToBuiltMessage(animateTargetId);
    if (_shouldUseClosePath(offsetToTarget)) {
      Log.fine(.animate, 'path.close', {
        'target': animateTargetId,
        'offset': LogFormat.f(offsetToTarget!),
        'bandHit': _messageIntersectsPaintBand(animateTargetId),
      });
      loadGateWaiting = false;
      _beginClose(offsetToTarget);
      return;
    }

    if (loadPolicy == AnimateToLoadPolicy.preferBuilt &&
        offsetToTarget == null) {
      // Ready payload, row not yet in build range — one layout chance for
      // close-path (self-insert / follow-tail). Never timeout→force-stitch.
      Log.fine(.animate, 'path.preferBuilt.wait', {'target': animateTargetId});
      _enterLoadGateWait();
      return;
    }

    Log.fine(.animate, 'path.stitch', {
      'target': animateTargetId,
      'reason': 'notBuilt',
      'offset': 'null',
      'loadPolicy': loadPolicy.name,
    });
    loadGateWaiting = false;
    _beginStitch();
  }

  void _enterLoadGateWait() {
    loadGateWaiting = true;
    _requestDestinationWindow(animateTargetId);
    // Kick a layout so readiness / build-range can resolve. Safe: called
    // from [animate], not from inside performLayout.
    _markNeedsLayout();
  }

  void _leaveLoadGateWait() {
    loadGateWaiting = false;
    _clearDestinationWindow();
  }

  void _beginClose(double offsetToTarget) {
    _pathStarted = true;
    _flightPath = AnimateToPath.close;
    _leaveLoadGateWait();
    final child = _childForId(animateTargetId);
    final endOffset = child != null
        ? _closePathEnd(
            animateTargetId,
            _heightOfChild(child),
            animateAlignment,
            animatePixelOffset,
          )
        : 0.0;
    _controller.reassignAnchor(animateTargetId, offsetToTarget);
    animateStartOffset = offsetToTarget;
    animateEndOffset = endOffset;
    farAnimateActive = false;
    farAnimateJumped = false;
    stitchMeasured = false;
    stitchProgress = 0;
    _lastProgressBucket = -1;
    final travel = (animateEndOffset - animateStartOffset).abs();
    _applyCloseTravelTiming(travel);
    Log.fine(.animate, 'close.begin', {
      'target': animateTargetId,
      'startY': LogFormat.f(animateStartOffset),
      'endY': LogFormat.f(animateEndOffset),
      'travel': LogFormat.f(travel),
      'durationMs': animateDuration.inMilliseconds,
      'hasChild': child != null,
      'tailTarget': _isTailClosePathTarget(animateTargetId),
    });
    // Zero travel (already at end) — finish without a 300ms empty tween.
    if (travel < _settleEpsilon) {
      Log.fine(.animate, 'close.noop', {'target': animateTargetId});
      _completeAnimate();
    }
  }

  void _beginStitch() {
    _pathStarted = true;
    _flightPath = AnimateToPath.stitch;
    // End the load-gate wait, but keep (or establish) the destination-window
    // fetch pin for the flight. Stitch layout spans outgoing strip + incoming
    // band; without the pin, poll/jump-fetch contiguous-fills that gap.
    loadGateWaiting = false;
    _requestDestinationWindow(animateTargetId);
    farAnimateActive = true;
    stitchMeasured = false;
    stitchProgress = 0;
    stitchScrollLength = 0;
    _stitchMeasureLayoutAsked = false;
    _lastProgressBucket = -1;
    Log.fine(.animate, 'stitch.begin', {
      'target': animateTargetId,
      'align': LogFormat.ratio(animateAlignment),
      'anchorBefore': _controller.anchorMessageId,
      'anchorYBefore': LogFormat.f(_controller.anchorPixelOffset),
    });
    // Capture frozen outgoing geometry *before* the jump relocates fan-out.
    _prepareStitchCapture(animateTargetId);
    // Mark jumped before jumpTo so a synchronous layout from jump listeners
    // can run stitch measure in the same turn.
    farAnimateJumped = true;
    // Forward the in-flight highlight flag so jumpTo does not drop the
    // controller attention slot. `_onJump` still skips animator hard-clear
    // for stitch-owned teleports; re-assert below covers pending rebuild.
    _controller.jumpTo(
      animateTargetId,
      alignment: animateAlignment,
      pixelOffset: animatePixelOffset,
      highlight: animateHighlight && highlightDuration > Duration.zero,
    );
    // Re-assert select highlight after teleport. Host jumpTo clears tint;
    // stitch-owned jumps must not. Even when clear is skipped, the child may
    // be pending rebuild — pending arm until layout.
    if (animateHighlight && highlightDuration > Duration.zero) {
      _requestHighlight(animateTargetId, startHold: false);
    }
    Log.fine(.animate, 'stitch.jumped', {
      'target': animateTargetId,
      'anchorAfter': _controller.anchorMessageId,
      'anchorYAfter': LogFormat.f(_controller.anchorPixelOffset),
      'highlightId': highlightTargetId,
      'highlightPending': pendingHighlightTargetId,
    });
    _markNeedsLayout();
  }

  /// Cancel the in-flight animation. When a navigate-select highlight is
  /// armed, begins a fade (does not hard-clear).
  @override
  void cancel() => cancelAnimate();

  /// Request Message highlight without changing Anchor origin.
  ///
  /// Replaces any previous pending/armed id. Hold starts immediately when no
  /// animate is in flight (same id restarts hold). Silent no-op when
  /// [highlightDuration] is [Duration.zero]. Pending arm does not start the
  /// viewport ticker. Absent or error drops the request rather than deferring.
  @override
  void requestHighlight(int messageId) {
    if (highlightDuration <= Duration.zero) return;
    _requestHighlight(messageId, startHold: !isAnimating);
  }

  /// Cancel the in-flight animation. See [cancel].
  ///
  /// Pass [fadeHighlight]: false only for paths that immediately
  /// [clearHighlight] (replace → re-arm, dispose).
  void cancelAnimate({bool fadeHighlight = true}) {
    // A pixel flight stops where it is: the origin keeps what was applied.
    if (_byCompleter != null) {
      Log.fine(.animate, 'by.cancel', {
        'applied': LogFormat.f(_byApplied),
        'total': LogFormat.f(_byTotal),
      });
      _finishBy();
    }
    final completer = animateCompleter;
    if (completer == null) return;
    Log.fine(.animate, 'animate.cancel', {
      'target': animateTargetId,
      'far': farAnimateActive,
      'measured': stitchMeasured,
      'progress': LogFormat.ratio(stitchProgress),
      'loadGateWaiting': loadGateWaiting,
      'fadeHighlight': fadeHighlight && animateHighlight,
      'path': _flightPath.name,
    });
    animateCompleter = null;
    animateStartTime = null;
    _pendingSettleTargetId = null;
    _leaveLoadGateWait();
    _pathStarted = false;
    _stitchMeasureLayoutAsked = false;
    _lastProgressBucket = -1;
    final wasStitch = farAnimateActive;
    StitchCancelSnapshot? stitchCancel;
    if (wasStitch) {
      stitchCancel = StitchCancelSnapshot(
        targetId: animateTargetId,
        measured: stitchMeasured,
        jumped: farAnimateJumped,
        progress: stitchProgress,
        scrollLength: stitchScrollLength,
        towardNewer: stitchTowardNewer,
      );
    }
    farAnimateActive = false;
    farAnimateJumped = false;
    stitchMeasured = false;
    stitchProgress = 0;
    if (stitchCancel != null) {
      _onStitchCancelled(stitchCancel);
    }
    if (fadeHighlight &&
        animateHighlight &&
        highlightDuration > Duration.zero &&
        (highlightTargetId != null || pendingHighlightTargetId != null)) {
      beginHighlightFade();
    }
    if (!completer.isCompleted) completer.complete(_flightPath);
  }

  /// Drive the in-flight animation by one tick. Returns the additional scroll
  /// delta to apply (for the close path); stitch mutates [stitchProgress].
  double tickAnimate(Duration elapsed) {
    if (_byCompleter != null) return _tickBy(elapsed);
    if (animateCompleter == null) return 0;

    if (loadGateWaiting) {
      _retargetPastTail();
      if (!_isDestinationReady(animateTargetId)) {
        // Still unready — do **not** markNeedsLayout every tick (that makes
        // pumpAndSettle hang forever). Data notify schedules layout.
        return 0;
      }
      final offsetToTarget = _offsetToBuiltMessage(animateTargetId);
      if (_shouldUseClosePath(offsetToTarget)) {
        Log.fine(.animate, 'path.loadGate.tickClose', {
          'target': animateTargetId,
          'offset': LogFormat.f(offsetToTarget!),
          'bandHit': _messageIntersectsPaintBand(animateTargetId),
        });
        _beginClose(offsetToTarget);
        // Fall through to close-path tick below.
      } else if (offsetToTarget != null) {
        Log.fine(.animate, 'path.loadGate.tickStitch', {
          'target': animateTargetId,
          'offset': LogFormat.f(offsetToTarget),
        });
        _beginStitch();
        return 0;
      } else {
        // Ready but not built — wait for [onLayoutOpportunity].
        return 0;
      }
    }

    if (farAnimateActive) {
      if (!stitchMeasured) {
        // Prefer real post-jump layout measure. Paint already uses provisional
        // off-screen offsets for incoming via [_stitchPaintDy] — do **not**
        // finalize measure here or a later layout geom pass is ignored
        // (`stitchMeasured` already true).
        if (!_stitchMeasureLayoutAsked) {
          _stitchMeasureLayoutAsked = true;
          Log.fine(.animate, 'stitch.awaitMeasure', {
            'target': animateTargetId,
          });
          _markNeedsLayout();
        } else {
          Log.fine(.animate, 'stitch.awaitMeasure.pending', {
            'target': animateTargetId,
          });
          _markNeedsLayout();
        }
        return 0;
      }
      final stitchStart = animateStartTime ??= elapsed;
      final stitchUs = animateDuration.inMicroseconds;
      final stitchElapsedUs = (elapsed - stitchStart).inMicroseconds;
      final stitchT = stitchUs <= 0
          ? 1.0
          : (stitchElapsedUs / stitchUs).clamp(0.0, 1.0);
      stitchProgress = animateCurve.transform(stitchT);
      _logProgressTick(
        path: 'stitch',
        t: stitchT,
        progress: stitchProgress,
        extra: {
          'towardNewer': stitchTowardNewer,
          'scrollLen': LogFormat.f(stitchScrollLength),
        },
      );
      if (stitchT >= 1.0) {
        stitchProgress = 1.0;
        _completeAnimate();
      } else {
        _markNeedsPaint();
      }
      return 0;
    }

    // Close path: interpolate anchor offset linearly along the curve.
    rebaseClosePathEnd(elapsed: elapsed);
    final segmentStart = animateStartTime ??= elapsed;
    final segmentUs = animateDuration.inMicroseconds;
    final segmentElapsedUs = (elapsed - segmentStart).inMicroseconds;
    final segmentT = segmentUs <= 0
        ? 1.0
        : (segmentElapsedUs / segmentUs).clamp(0.0, 1.0);
    if (segmentT >= 1.0) {
      _completeAnimate();
      return 0;
    }
    final eased = animateCurve.transform(segmentT);
    final target =
        animateStartOffset + (animateEndOffset - animateStartOffset) * eased;
    final delta = target - _controller.anchorPixelOffset;
    _logProgressTick(
      path: 'close',
      t: segmentT,
      progress: eased,
      extra: {
        'anchorY': LogFormat.f(_controller.anchorPixelOffset),
        'targetY': LogFormat.f(target),
        'delta': LogFormat.f(delta),
        'endY': LogFormat.f(animateEndOffset),
      },
    );
    return delta;
  }

  void _logProgressTick({
    required String path,
    required double t,
    required double progress,
    Map<String, Object?> extra = const {},
  }) {
    final bucket = (t * 10).floor().clamp(0, 10);
    if (bucket == _lastProgressBucket) return;
    // Log 0%, 20%, 40%, …, 100% (even buckets) to keep volume low.
    if (bucket != 0 && bucket != 10 && bucket.isOdd) return;
    _lastProgressBucket = bucket;
    Log.fine(.animate, 'tick.$path', {
      'target': animateTargetId,
      't': LogFormat.ratio(t),
      'progress': LogFormat.ratio(progress),
      ...extra,
    });
  }

  /// Re-target [animateEndOffset] when layout geometry changes mid-flight
  /// (message height, date-header relayout — not inset-only). Rebases from
  /// the current anchor so the interpolator tracks the live aligned target.
  ///
  /// Bottom-inset changes must use [shiftClosePathByInset] together with
  /// [ChatScrollController.applyScrollDelta] so this becomes a no-op and the
  /// travel clock keeps running.
  void rebaseClosePathEnd({Duration? elapsed}) {
    if (animateCompleter == null || farAnimateActive) {
      return;
    }
    // Band-top alignment (0) is stable for ordinary targets; tail-target
    // animate still rebases when height/insets change (tall newest).
    if (!_isTailClosePathTarget(animateTargetId) && animateAlignment == 0.0) {
      return;
    }
    final child = _childForId(animateTargetId);
    if (child == null) return;
    final newEnd = _closePathEnd(
      animateTargetId,
      _heightOfChild(child),
      animateAlignment,
      animatePixelOffset,
    );
    if ((newEnd - animateEndOffset).abs() < 0.5) return;
    Log.fine(.animate, 'close.rebase', {
      'target': animateTargetId,
      'oldEnd': LogFormat.f(animateEndOffset),
      'newEnd': LogFormat.f(newEnd),
      'anchorY': LogFormat.f(_controller.anchorPixelOffset),
    });
    animateStartOffset = _controller.anchorPixelOffset;
    animateEndOffset = newEnd;
    if (elapsed != null) {
      animateStartTime = elapsed;
    }
  }

  /// Parallel-shift close-path endpoints when bottom inset compensation moves
  /// the anchor by [delta] (same sign as [ChatScrollController.applyScrollDelta]).
  /// Keeps [animateStartTime] so tall scroll-to-bottom continues during
  /// keyboard/composer motion; the next [rebaseClosePathEnd] then no-ops.
  void shiftClosePathByInset(double delta) {
    if (animateCompleter == null || farAnimateActive || delta == 0.0) {
      return;
    }
    animateStartOffset += delta;
    animateEndOffset += delta;
  }

  /// Consumes a deferred post-animate settle callback, if any.
  int? takePendingSettleTargetId() {
    final id = _pendingSettleTargetId;
    _pendingSettleTargetId = null;
    return id;
  }

  void _completeAnimate() {
    final completer = animateCompleter;
    final targetId = animateTargetId;
    final wasFarPath = farAnimateActive;
    StitchCancelSnapshot? stitchComplete;
    if (wasFarPath) {
      stitchComplete = StitchCancelSnapshot(
        targetId: targetId,
        measured: stitchMeasured,
        jumped: farAnimateJumped,
        progress: stitchProgress,
        scrollLength: stitchScrollLength,
        towardNewer: stitchTowardNewer,
      );
    }
    Log.fine(.animate, 'animate.complete', {
      'target': targetId,
      'path': _flightPath.name,
      'anchorId': _controller.anchorMessageId,
      'anchorY': LogFormat.f(_controller.anchorPixelOffset),
      'highlight': animateHighlight && highlightDuration > Duration.zero,
    });
    animateCompleter = null;
    animateStartTime = null;
    _pathStarted = false;
    _leaveLoadGateWait();
    _stitchMeasureLayoutAsked = false;
    _lastProgressBucket = -1;
    farAnimateActive = false;
    farAnimateJumped = false;
    stitchMeasured = false;
    stitchProgress = 0;
    if (stitchComplete != null) {
      _onStitchComplete(stitchComplete);
    }
    if (!wasFarPath) {
      var end = animateEndOffset;
      final child = _childForId(targetId);
      if (child != null) {
        end = _closePathEnd(
          targetId,
          _heightOfChild(child),
          animateAlignment,
          animatePixelOffset,
        );
      }
      _controller.reassignAnchor(targetId, end);
    }
    // Successful settle → restart solid hold. Highlight was usually armed at
    // navigate start; if not (deferred), request with hold-on-arm.
    if (highlightDuration > Duration.zero && animateHighlight) {
      if (highlightTargetId == targetId ||
          pendingHighlightTargetId == targetId) {
        startHighlightHold();
      } else {
        _requestHighlight(targetId, startHold: true);
      }
    }
    _pendingSettleTargetId = targetId;
    _markNeedsPaint();
    if (completer != null && !completer.isCompleted) {
      completer.complete(_flightPath);
    }
  }

  void _requestHighlight(int targetId, {required bool startHold}) {
    if (_shouldDropPendingHighlight(targetId)) {
      // Absent/error is a dropped request, not a defer. Clear any leftover
      // wash and the controller slot so bind cannot late-arm if the id later
      // becomes a real row.
      _controller.dropHighlightRequest(targetId);
      clearHighlight();
      return;
    }
    _startHoldWhenArmed = startHold;
    if (_isHighlightReady(targetId)) {
      _armHighlight(targetId, startHold: startHold);
    } else {
      pendingHighlightTargetId = targetId;
      // Keep any prior solid on a different id from painting over the wrong
      // row while we wait — pending is the source of truth until arm.
      if (highlightTargetId != null && highlightTargetId != targetId) {
        highlightTargetId = null;
        highlightPhase = ChatHighlightPhase.idle;
        highlightFactor = 0;
        _holdClockActive = false;
        highlightHoldStartTime = null;
        highlightFadeStartTime = null;
      }
      // Do not start the viewport ticker for pending-only — arm from
      // layout/data via [tryArmPendingHighlight].
    }
  }

  void _armHighlight(int targetId, {required bool startHold}) {
    pendingHighlightTargetId = null;
    highlightTargetId = targetId;
    highlightPhase = ChatHighlightPhase.solid;
    highlightFactor = 1.0;
    highlightFadeStartTime = null;
    _holdClockActive = startHold;
    highlightHoldStartTime = null;
    _startHoldWhenArmed = startHold;
    _ensureTicker();
    _markNeedsPaint();
  }

  /// Restart the solid hold clock after settle.
  ///
  /// If the row is still pending, hold starts when [tryArmPendingHighlight]
  /// succeeds.
  void startHighlightHold() {
    if (highlightDuration <= Duration.zero) return;
    _startHoldWhenArmed = true;
    if (highlightTargetId == null) return;
    if (highlightPhase == ChatHighlightPhase.fading) {
      // Interrupted fade → back to solid for a fresh hold.
      highlightPhase = ChatHighlightPhase.solid;
      highlightFactor = 1.0;
      highlightFadeStartTime = null;
    }
    highlightPhase = ChatHighlightPhase.solid;
    highlightFactor = 1.0;
    _holdClockActive = true;
    highlightHoldStartTime = null;
    _ensureTicker();
    _markNeedsPaint();
  }

  /// Arms a deferred highlight once the target is a loaded Message with a
  /// built child. Called from the render object at the end of `performLayout`
  /// after chunk data may have changed.
  ///
  /// Returns `true` when a highlight was started. Absent/error drops pending
  /// and the controller slot so bind/reattach cannot late-arm. Unresolved
  /// shimmer / missing child leaves pending in place — no ticker.
  bool tryArmPendingHighlight() {
    final id = pendingHighlightTargetId;
    if (id == null) return false;
    if (_shouldDropPendingHighlight(id)) {
      pendingHighlightTargetId = null;
      _controller.dropHighlightRequest(id);
      return false;
    }
    if (!_isHighlightReady(id)) return false;
    pendingHighlightTargetId = null;
    _armHighlight(id, startHold: _startHoldWhenArmed || !isAnimating);
    return true;
  }

  /// Enter fade-out; skips any remaining solid hold.
  void beginHighlightFade() {
    pendingHighlightTargetId = null;
    _startHoldWhenArmed = false;
    _holdClockActive = false;
    highlightHoldStartTime = null;
    if (highlightTargetId == null) {
      highlightPhase = ChatHighlightPhase.idle;
      highlightFactor = 0;
      return;
    }
    if (highlightPhase == ChatHighlightPhase.fading) return;
    highlightPhase = ChatHighlightPhase.fading;
    highlightFadeStartTime = null;
    highlightFactor = 1.0;
    _ensureTicker();
    _markNeedsPaint();
  }

  /// Advance hold / fade by one tick. Returns `true` while an **armed**
  /// overlay still needs the ticker. Pending-only MUST NOT keep the ticker
  /// alive — arm from layout/data via [tryArmPendingHighlight].
  bool tickHighlight(Duration elapsed) {
    if (highlightTargetId == null) {
      // Pending-only must not keep the ticker alive; layout/data arm later.
      return false;
    }
    if (highlightDuration <= Duration.zero) {
      clearHighlight();
      return false;
    }

    if (highlightPhase == ChatHighlightPhase.solid) {
      highlightFactor = 1.0;
      if (!_holdClockActive) return true;
      final start = highlightHoldStartTime ??= elapsed;
      final holdUs = highlightDuration.inMicroseconds;
      if (holdUs <= 0 || (elapsed - start).inMicroseconds >= holdUs) {
        beginHighlightFade();
        // Fall through to fade tick with same elapsed.
      } else {
        return true;
      }
    }

    if (highlightPhase == ChatHighlightPhase.fading) {
      final fadeStart = highlightFadeStartTime ??= elapsed;
      final fadeUs = highlightFadeDuration.inMicroseconds;
      if (fadeUs <= 0) {
        clearHighlight();
        return false;
      }
      final t = ((elapsed - fadeStart).inMicroseconds / fadeUs).clamp(0.0, 1.0);
      if (t >= 1.0) {
        clearHighlight();
        return false;
      }
      // Linear fade: factor 1 → 0 over [highlightFadeDuration].
      highlightFactor = 1.0 - t;
      return true;
    }

    return false;
  }

  /// Carries the Message highlight across a provisional tail move: an armed
  /// or pending target at a key of [moved] goes to its value, and one at
  /// [removed] clears (its message left the list). Returns whether a target
  /// moved.
  ///
  /// Without it the wash stays on the slot and lands on the message that
  /// takes it.
  bool carryHighlight(Map<int, int> moved, Iterable<int> removed) {
    _controller.carryHighlightRequest(moved);
    final armed = highlightTargetId;
    final pending = pendingHighlightTargetId;
    if (armed != null && removed.contains(armed) ||
        pending != null && removed.contains(pending)) {
      _controller.dropHighlightRequest();
      clearHighlight();
      return false;
    }
    var carried = false;
    if (moved[armed] case final to?) {
      highlightTargetId = to;
      carried = true;
      _markNeedsPaint();
    }
    if (moved[pending] case final to?) {
      pendingHighlightTargetId = to;
      carried = true;
    }
    return carried;
  }

  /// Drop highlight state.
  ///
  /// [animated] true → [beginHighlightFade] (user drag / interrupt).
  /// false → immediate clear (jumpTo, overlay, new animate re-arm).
  @override
  void clearHighlight({bool animated = false}) {
    if (animated) {
      beginHighlightFade();
      return;
    }
    pendingHighlightTargetId = null;
    _startHoldWhenArmed = false;
    _holdClockActive = false;
    highlightHoldStartTime = null;
    highlightFadeStartTime = null;
    highlightPhase = ChatHighlightPhase.idle;
    if (highlightTargetId == null && highlightFactor == 0.0) return;
    highlightTargetId = null;
    highlightFactor = 0.0;
    _markNeedsPaint();
  }

  /// Paints a full-width wash **under** the highlight target row.
  ///
  /// Soft solid during hold; fades over [highlightFadeDuration] after
  /// unselect. Called from the render paint path **before** message children
  /// so text and bubbles stay crisp. Bubble selected-fill is host-owned.
  void paintHighlight({
    required PaintingContext context,
    required Offset offset,
    required double viewportWidth,
    required double viewportHeight,
  }) {
    final targetId = highlightTargetId;
    if (targetId == null) return;
    final factor = highlightFactor;
    if (factor <= 0.0) return;
    final target = _childForId(targetId);
    if (target == null) return; // user scrolled the target out of the build
    final childOffset = _offsetOfChild(target);
    if (childOffset >= viewportHeight ||
        childOffset + _heightOfChild(target) <= 0) {
      return;
    }
    final base = highlightColor;
    // `.a` is the normalized alpha channel (0..1) for [Color.withValues]; the
    // deprecated `.alpha` getter is 0..255 int and must not be used here.
    final alpha = (base.a * factor).clamp(0.0, 1.0);
    if (alpha <= 0.0) return;
    final paint = Paint()..color = base.withValues(alpha: alpha);
    final rect = Rect.fromLTWH(
      offset.dx,
      offset.dy + childOffset,
      viewportWidth,
      _heightOfChild(target),
    );
    context.canvas.drawRect(rect, paint);
  }
}
