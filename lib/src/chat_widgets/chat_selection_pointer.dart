import 'dart:async';

import 'package:chat_scroll_view/src/chat_scroll/chat_body_part_hold.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_double_press_policy.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_selection_controller.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_selection_diagnostics.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_body_part_drag_recognizer.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_selection_gesture_exclusion.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_selection_metrics.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_viewport_cue.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_request.dart'
    show ChatMessageMenuGesture;
import 'package:content_model/content_model.dart'
    show ChatCorrelation, ChatDiagnostics, ChatEventCategory, ChatEventLevel;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

/// Viewport-owned long-press, tap, and selection span that drive
/// [ChatSelectionController].
///
/// Message rows must not attach competing detectors. Under mobile
/// [ChatSelectionPolicy], when a pointer-down would route to **text selection**
/// ([ChatSelectionController.shouldRouteLongPressToText] — already-selected
/// body text), the viewport **yields**: it does not register its long-press
/// for that pointer, so the per-body markdown selection scope owns the
/// continuous press (ADR 015). Unyielded long-presses start a **span gesture**.
/// After an unrouted long-press, polarity is
/// locked at start: an unselected origin starts a select span; a selected
/// origin toggles off and starts an unselect span. A null span hit freezes the far end.
/// Emptying the selected set does not end the span — auto-scroll stays live
/// until lift or cancel — but membership stays empty; the live span does
/// not paint new ids. Pointer position during a live span is exposed so the
/// viewport can auto-scroll as the sole origin writer while the pointer sits
/// in an edge band. [abortSpan] ends the session without clearing the
/// selected set — used when the gesture origin becomes absent.
///
/// When **text selection** is active ([ChatSelectionController.isTextSelectionActive]),
/// an idle tap dismisses text selection ([ChatSelectionController.clearTextSelection])
/// without toggling message selection membership or dispatching [onIdleMessageTap].
/// Under mobile policy, all previously selected messages remain selected; under
/// desktop/web policy, message membership remains empty. [onIdleMessageTap] is
/// mutually exclusive with both message selection and text selection. When text
/// selection is active, taps anywhere in the viewport (including empty padding
/// where no message is hit) dismiss text chrome.
///
/// A tap on a **body part** ([ChatInlineHit$BodyPart]) is arbitrated like a
/// sticker's: in message selection it toggles the message, over a live text
/// selection it dismisses it, otherwise an `activate` part is the body's and
/// the host's (`ChatBodyPartActivated`) and a `menu` part opens the message
/// menu through the policy's menu entry (the idle message tap where a primary
/// tap opens the menu, the secondary message tap elsewhere). A long press on a
/// part is the message's. A part may claim the horizontal drag that starts on
/// it (`ChatBodyPartDrag`): outside message selection the drag, once it is
/// one, is the body's alone, and no scroll, span, tap or long press comes of
/// that pointer.
///
/// Two presses on a message are a **double press** ([onDoublePress]) where
/// [ChatDoublePressPolicy] takes both. On touch the idle message tap of a
/// message where the host has one ([hasDoublePress]) then waits for the
/// second press; everywhere else it comes at once.
///
/// One press at a time: the first pointer down owns the press until it lifts
/// or is cancelled. Another finger that lands meanwhile changes nothing the
/// press went down on and starts no tap, long-press or span of its own.
class ChatSelectionPointer {
  /// Creates recognizers owned by [debugOwner] (the viewport render object).
  ChatSelectionPointer({required this.debugOwner});

  /// Gesture debug owner — the viewport render object.
  final Object debugOwner;

  /// Selected-set seam. Null when the host did not wire selection.
  ChatSelectionController? selection;

  /// Resolves the loaded message under a viewport-local position, or `null`
  /// when the pointer is not over a loaded message body.
  int? Function(Offset localPosition)? messageIdAt;

  /// Span hit after clamping into the scroll band. Null freezes the far end.
  int? Function(Offset localPosition)? spanHitAt;

  /// Loaded present ids from [origin] to [hit], inclusive. The pointer
  /// applies span polarity against the selection snapshot; this callback
  /// does not apply span-eligibility itself.
  List<int> Function(int origin, int hit)? spanChain;

  /// When true, the current pointer cancelled a fling and must not select.
  bool Function()? flingCancelSuppresses;

  /// Idle message tap in viewport-local coordinates. Fired when the tap
  /// won the arena, fling-cancel does not suppress, and message selection
  /// is inactive. Null is a no-op.
  void Function(int id, Offset localPosition, ChatMessageMenuGesture gesture)?
  onIdleMessageTap;

  /// A tap that activated nothing: not over a message slot, or over one under a
  /// policy that routes no primary tap to an idle message, or an idle message
  /// tap with no [onIdleMessageTap] handler. Not fired for an inline hit, a
  /// text-selection dismiss, a barred press, a spoiler reveal, a message
  /// selection toggle or a fling-cancel tap. Null is a no-op.
  VoidCallback? onBackgroundTap;

  /// Whether a double press on message [id] would do anything now. Null
  /// answers no.
  bool Function(int id)? hasDoublePress;

  /// The second of two presses on message [id].
  void Function(int id, Offset localPosition)? onDoublePress;

  /// Secondary message tap (right-click) in viewport-local coordinates. Fired
  /// when secondary tap won the arena and fling-cancel does not suppress.
  /// Null is a no-op — and the secondary recognizer is not armed, so
  /// per-body text context menus can win the arena.
  ///
  /// Both take the gesture that opened the menu: a click on a `menu` part
  /// reaches this one under a policy with no idle primary tap, as a
  /// [ChatMessageMenuGesture.primaryTap].
  void Function(int id, Offset localPosition, ChatMessageMenuGesture gesture)?
  get onSecondaryMessageTap => _onSecondaryMessageTap;
  set onSecondaryMessageTap(
    void Function(int id, Offset localPosition, ChatMessageMenuGesture gesture)?
    value,
  ) {
    if (identical(_onSecondaryMessageTap, value)) return;
    _onSecondaryMessageTap = value;
    // Keep the live recognizer in sync without waiting for the next down.
    _tap?.onSecondaryTapUp = value == null ? null : _onSecondaryTapUp;
  }

  void Function(int id, Offset localPosition, ChatMessageMenuGesture gesture)?
  _onSecondaryMessageTap;

  /// Asked as a long press is recognized on message [id], before a span
  /// starts: true when the host took the press (no span starts). Null
  /// leaves every long press to the span.
  bool Function(int id, Offset localPosition)? onMessageLongPress;

  /// Fires when span liveness or the span pointer position changes so the
  /// viewport can start or stop origin auto-scroll.
  VoidCallback? onSpanSessionChanged;

  /// Whether a span session is live and has moved past slop, or an uncommitted
  /// drag selection is actively tracking on desktop.
  bool get isSpanLive =>
      (_spanOriginId != null && _spanPastSlop) ||
      (_panOriginId != null && (selection?.hasDragSelection ?? false));

  /// Gesture origin of the current span session, if any.
  int? get spanOriginId => _spanOriginId;

  /// Latest viewport-local pointer position during a live span.
  Offset? get spanPointerLocal => _spanPointerLocal;

  /// The device's gesture settings, for how far a claimed drag moves before
  /// it is one.
  DeviceGestureSettings? gestureSettings;

  ChatBodyPartDragRecognizer? _partDrag;
  LongPressGestureRecognizer? _longPress;
  ChatBodyPartHold? _partHold;
  PanGestureRecognizer? _pan;
  TapGestureRecognizer? _tap;

  /// The pointer that owns the press, from its down until it lifts or is
  /// cancelled. One press at a time: another finger that lands meanwhile
  /// neither overwrites what the press went down on nor starts a gesture of
  /// its own.
  int? _pressPointer;

  /// The tap and long-press recognizers the press was routed to. Another
  /// finger joins them, and only them, as a passenger: they follow their
  /// primary pointer alone, which stays the press's, and the finger's own
  /// arena stays contested, so the list's drag cannot win it alone and take
  /// the press's arena with it. The pan is left out: a drag follows every
  /// pointer it tracks.
  final List<PrimaryPointerGestureRecognizer> _pressRecognizers = [];
  int? _pointerDownId;
  Offset? _pointerDownLocal;

  /// The inline hit under the pointer at the moment it went down.
  ///
  /// Resolved then, not when the tap lands: the markdown body reveals a hidden
  /// spoiler on pointer up, which is before this recognizer's tap fires, and a
  /// link inside the spoiler would otherwise look like a hit by then. The tap
  /// that revealed the spoiler is the reveal, not the link.
  ChatInlineHit? _pointerDownInlineHit;

  /// Whether the pointer went down on a [ChatMessageTapBarrier].
  ///
  /// Read at the tap, like the inline hit: the barrier is a fact about where
  /// the press began, not where it lifts.
  bool _pointerDownBarred = false;

  /// Whether the message under the pointer had no revealed spoiler when the
  /// pointer went down.
  ///
  /// Compared with the state when the tap lands, it tells whether this very tap
  /// revealed one. The markdown body decides that (slop, button, the spoiler's
  /// own boxes) and reveals on pointer up, before the tap fires; asking the
  /// state rather than the geometry keeps the viewport from re-deciding it.
  bool _pointerDownSpoilersHidden = false;

  /// The press that may be followed by another; null once its window is
  /// over.
  _FirstPress? _firstPress;

  /// Whether the press that is down is the second of two.
  bool _pressIsSecond = false;
  int? _spanOriginId;
  int? _panOriginId;
  Offset? _panStartLocal;
  ChatDragSelectAction _panAction = ChatDragSelectAction.none;
  Set<int>? _spanSnapshot;
  _SpanPolarity? _spanPolarity;
  bool _spanPastSlop = false;
  bool _spanMembershipFrozen = false;
  Offset? _spanPointerLocal;
  int? _spanHitId;
  bool _spanCapHitSent = false;

  /// Forwards a down event to the selection recognizers when a loaded
  /// message is under the pointer, or when text selection is active so an
  /// idle tap outside loaded messages can dismiss text chrome.
  void addPointer(PointerDownEvent event) {
    // Leaf chrome (e.g. ChatTapHighlight) excludes this pointer on the same
    // down — hit-test order is leaf before viewport.
    if (ChatSelectionGestureExclusion.take(event.pointer)) {
      return;
    }
    final barred = ChatSelectionGestureExclusion.takeBarred(event.pointer);
    if (selection == null &&
        onIdleMessageTap == null &&
        onBackgroundTap == null &&
        _onSecondaryMessageTap == null) {
      return;
    }
    if (_pressPointer != null) {
      for (final recognizer in _pressRecognizers) {
        recognizer.addPointer(event);
      }
      return;
    }
    _pressPointer = event.pointer;
    GestureBinding.instance.pointerRouter.addRoute(event.pointer, _trackPress);
    _pointerDownId = messageIdAt?.call(event.localPosition);
    _pointerDownLocal = event.localPosition;
    _pointerDownBarred = barred;
    // A barred press is not a press on what is under the barrier: a status pill
    // over a sticker's corner is not the sticker.
    _pointerDownInlineHit = switch (_pointerDownId) {
      _ when barred => null,
      final id? => selection?.resolveInlineHit(id, event.position),
      null => null,
    };
    _pointerDownSpoilersHidden = switch (_pointerDownId) {
      final id? => !(selection?.spoilers.isRevealed(id) ?? true),
      null => false,
    };
    _trackDoublePress(event);
    _spanPointerLocal = event.localPosition;
    if (_pointerDownId == null) {
      if (onBackgroundTap != null ||
          (selection?.isTextSelectionActive ?? false)) {
        _ensureRecognizers();
        _route(_tap, event);
      }
      return;
    }
    _ensureRecognizers();
    if (barred) {
      // Only the tap recognizer: a secondary click still opens the menu and a
      // tap still dismisses text selection; nothing else (pan, long-press,
      // text arming) may start from chrome the host barred.
      _route(_tap, event);
      return;
    }
    _offerPartDrag(event);
    if (selection != null) {
      final policy =
          selection?.selectionPolicy ?? const ChatSelectionPolicy.mobile();
      if (policy.usesTimerBasedLongPress) {
        final sel = selection!;
        final id = _pointerDownId!;
        // Yield the long-press when this hit would route to text so the
        // per-body markdown scope owns the continuous press (ADR 015).
        // [$TextOnly] has no message selection to start: the per-body scope
        // owns the touch long-press outright.
        if (policy.allowsMessageSelection &&
            !sel.shouldRouteLongPressToText(id, event.position)) {
          _route(_longPress, event);
        }
      } else {
        final sel = selection!;
        final id = _pointerDownId!;
        final landsOnText = sel.containsGlobal(id, event.position);
        if (sel.isTextSelectionActive) {
          // Inside the body: markdown / idle tap own dismiss and text drag.
          // Outside (padding, sibling chrome, Text-only rows): keep message
          // pan so drag-out can promote to message selection when the
          // pointer is outside the text body.
          if (!landsOnText) {
            _route(_pan, event);
          }
        } else if (landsOnText &&
            !sel.isSelectionMode &&
            policy.allowsTextEntryWithoutMessageSelection) {
          // Surface bounds (bubble Inside), not glyph ink — padding / empty
          // line gutter arms text; outside the body → message pan.
          sel.armTextSelection(id);
        } else {
          _route(_pan, event);
        }
      }
    }
    _route(_tap, event);
  }

  ChatDoublePressPolicy get _doublePress => ChatDoublePressPolicy.of(
    selection?.selectionPolicy ?? const ChatSelectionPolicy.mobile(),
  );

  // Says of the press that went down whether it is the second of two, or
  // opens a window for one.
  void _trackDoublePress(PointerDownEvent event) {
    _pressIsSecond = false;
    final first = _firstPress;
    final id = _pointerDownId;
    final policy = _doublePress;
    final takes =
        id != null &&
        onDoublePress != null &&
        (event.buttons & kSecondaryButton) == 0 &&
        policy.takes(
          possible: hasDoublePress?.call(id) ?? false,
          selecting:
              (selection?.isSelectionMode ?? false) ||
              (selection?.isTextSelectionActive ?? false),
          consumed:
              _pointerDownBarred ||
              switch (_pointerDownInlineHit) {
                null => false,
                // A part whose tap is the message's own.
                ChatInlineHit$BodyPart(isText: true) => false,
                ChatInlineHit$BodyPart(:final role) =>
                  !policy.delaysSinglePress || role != ChatBodyPartRole.menu,
                _ => true,
              },
          onText: selection?.containsGlobal(id, event.position) ?? false,
        );
    if (first != null) {
      first.window.cancel();
      _firstPress = null;
      if (takes &&
          first.tapped &&
          first.id == id &&
          (first.local - event.localPosition).distance <= policy.slop) {
        _pressIsSecond = true;
        return;
      }
      // Another press is no answer to the first: it was a single one.
      if (first.waits) _idleTap(first.id, first.local);
    }
    if (!takes) return;
    final press = _FirstPress(id, event.localPosition);
    _firstPress = press
      ..window = Timer(policy.window, () {
        _firstPress = null;
        if (press.waits) _idleTap(press.id, press.local);
      });
  }

  // The end of a tap that is the message's: the second of two, one that
  // waits for a second, or [single].
  void _press(VoidCallback single) {
    if (_pressIsSecond) {
      _pressIsSecond = false;
      final (id, local) = (_pointerDownId, _pointerDownLocal);
      if (id != null && local != null) onDoublePress?.call(id, local);
      return;
    }
    if (_firstPress case final first?) {
      first.tapped = true;
      if (_doublePress.delaysSinglePress) {
        first.waits = true;
        return;
      }
    }
    single();
  }

  void _idleTap(int id, Offset local) =>
      onIdleMessageTap?.call(id, local, ChatMessageMenuGesture.primaryTap);

  // The part under the press may take a horizontal drag. Offered first: a
  // claim that is won at the press leaves nothing to the others, and one that
  // passes the slop in the same move as theirs goes before them.
  void _offerPartDrag(PointerDownEvent event) {
    final selection = this.selection;
    final hit = _pointerDownInlineHit;
    if (selection == null || hit is! ChatInlineHit$BodyPart) return;
    final claim = hit.drag;
    if (claim == null ||
        selection.isSelectionMode ||
        (flingCancelSuppresses?.call() ?? false)) {
      return;
    }
    (_partDrag ??= ChatBodyPartDragRecognizer(
        debugOwner: debugOwner,
        onBegin: _onPartDragBegin,
        onTap: _onTap,
      ))
      ..gestureSettings = gestureSettings
      ..claim(claim, event);
  }

  // Message selection may have begun under the press.
  bool _onPartDragBegin() {
    final selection = this.selection;
    final hit = _pointerDownInlineHit;
    if (selection == null || selection.isSelectionMode) return false;
    if (hit is! ChatInlineHit$BodyPart) return false;
    if (hit.messageId != selection.textSelectionSubject) {
      selection.clearTextSelection();
    }
    _reportBodyPartHit(
      hit,
      ChatBodyPartOutcome.drag,
      gesture: ChatBodyPartGesture.drag,
    );
    return true;
  }

  void _route(GestureRecognizer? recognizer, PointerDownEvent event) {
    if (recognizer == null) return;
    recognizer.addPointer(event);
    if (recognizer case final PrimaryPointerGestureRecognizer primary) {
      _pressRecognizers.add(primary);
    }
  }

  void _trackPress(PointerEvent event) {
    switch (event) {
      case PointerUpEvent() || PointerCancelEvent():
        _releasePress();
      default:
    }
  }

  void _releasePress() {
    final pointer = _pressPointer;
    if (pointer == null) return;
    _pressPointer = null;
    _pressRecognizers.clear();
    GestureBinding.instance.pointerRouter.removeRoute(pointer, _trackPress);
  }

  /// Drops recognizers. Safe to call twice.
  void dispose() {
    _releasePress();
    onSpanSessionChanged = null;
    onIdleMessageTap = null;
    onBackgroundTap = null;
    onMessageLongPress = null;
    hasDoublePress = null;
    onDoublePress = null;
    _firstPress?.window.cancel();
    _firstPress = null;
    _pressIsSecond = false;
    _onSecondaryMessageTap = null;
    _tap?.onSecondaryTapUp = null;
    _partDrag?.dispose();
    _partDrag = null;
    _endPartHold(cancelled: true);
    _longPress?.dispose();
    _longPress = null;
    _pan?.dispose();
    _pan = null;
    _tap?.dispose();
    _tap = null;
    _pointerDownId = null;
    _pointerDownLocal = null;
    _pointerDownInlineHit = null;
    _pointerDownBarred = false;
    _pointerDownSpoilersHidden = false;
    _panOriginId = null;
    _clearSpan();
  }

  /// Re-applies the live span or desktop drag preview at [local].
  ///
  /// Used by viewport edge auto-scroll while the pointer is stationary: without
  /// this, membership / drag preview only advances on pointer-move events.
  void applySpanAt(Offset local) {
    _spanPointerLocal = local;
    if (!isSpanLive) return;
    if (_panOriginId != null) {
      _applyDragSelectionAt(local);
      return;
    }
    _applySpanAt(local);
  }

  /// Ends the span session and keeps the selected set. No-op when idle.
  /// Does not pick a new gesture origin.
  void abortSpan() => _clearSpan();

  /// Whether auto-scroll in [edgeDirection] would add a **new** id to a
  /// select span that is already at [ChatSelectionController.selectionCap].
  ///
  /// False while the current span hit is already selected — scrolling over
  /// members is not a refused add. Unselect spans always return `false`.
  bool selectSpanGrowthBlocked(int edgeDirection) {
    if (_spanPolarity != _SpanPolarity.select) return false;
    final selection = this.selection;
    if (selection == null || !selection.isAtSelectionCap) return false;
    final origin = _spanOriginId;
    final hit = _spanHitId;
    if (origin == null || hit == null) return false;
    if (selection.isSelected(hit)) return false;
    if (hit == origin) return false;
    if (hit < origin) return edgeDirection > 0;
    return edgeDirection < 0;
  }

  /// Records a cap hit when grow-direction auto-scroll is blocked. Once
  /// per wall — further blocked ticks are silent until the span shrinks.
  void notifyGrowBlocked() {
    if (_spanPolarity != _SpanPolarity.select) return;
    final selection = this.selection;
    if (selection == null || !selection.isAtSelectionCap) return;
    if (_spanCapHitSent) return;
    _spanCapHitSent = true;
    selection.notifyCapHit();
  }

  void _ensureRecognizers() {
    final policy =
        selection?.selectionPolicy ?? const ChatSelectionPolicy.mobile();
    if (policy.usesTimerBasedLongPress) {
      _pan?.dispose();
      _pan = null;
      _longPress ??=
          LongPressGestureRecognizer(
              debugOwner: debugOwner,
              duration: ChatSelectionMetrics.longPressTimeout,
            )
            ..onLongPressStart = _onLongPressStart
            ..onLongPressMoveUpdate = _onLongPressMoveUpdate
            ..onLongPressEnd = (_) {
              _endPartHold(cancelled: false);
              _clearSpan();
            }
            ..onLongPressCancel = _onLongPressCancel;
    } else {
      _longPress?.dispose();
      _longPress = null;
      _pan ??= PanGestureRecognizer(debugOwner: debugOwner)
        ..onStart = _onPanStart
        ..onUpdate = _onPanUpdate
        ..onEnd = _onPanEnd
        ..onCancel = _onPanCancel;
    }
    _tap ??= TapGestureRecognizer(debugOwner: debugOwner)..onTap = _onTap;
    // Arm secondary only when the host opted in. Otherwise leave the arena
    // to per-body markdown so Flutter’s text context menu remains.
    _tap!.onSecondaryTapUp = _onSecondaryMessageTap == null
        ? null
        : _onSecondaryTapUp;
  }

  void _onSecondaryTapUp(TapUpDetails details) {
    if (flingCancelSuppresses?.call() ?? false) return;
    final id = _pointerDownId;
    if (id == null) return;
    final callback = _onSecondaryMessageTap;
    if (callback == null) return;
    if (_pointerDownInlineHit case final ChatInlineHit$BodyPart hit) {
      _reportBodyPartHit(
        hit,
        ChatBodyPartOutcome.menu,
        gesture: ChatBodyPartGesture.secondaryTap,
      );
    }
    callback(id, details.localPosition, ChatMessageMenuGesture.secondaryTap);
  }

  void _onPanStart(DragStartDetails details) {
    if (flingCancelSuppresses?.call() ?? false) return;
    final id = _pointerDownId;
    final selection = this.selection;
    if (id == null || selection == null) return;
    if (!selection.isSelectable(id)) return;

    _panOriginId = id;
    _spanPointerLocal = details.localPosition;
    _panStartLocal = _pointerDownLocal ?? details.localPosition;

    final isSelected = selection.isSelected(id);
    _panAction = isSelected
        ? ChatDragSelectAction.deselecting
        : ChatDragSelectAction.selecting;

    final hit = (spanHitAt ?? messageIdAt)?.call(details.localPosition) ?? id;
    final chain = spanChain?.call(id, hit) ?? <int>[id];
    selection.updateDragSelection(chain.toSet(), action: _panAction);
    onSpanSessionChanged?.call();
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final selection = this.selection;
    if (selection == null) return;
    _spanPointerLocal = details.localPosition;

    if (_spanOriginId != null) {
      _applySpanAt(details.localPosition);
      onSpanSessionChanged?.call();
      return;
    }

    final origin = _panOriginId;
    if (origin == null) return;

    final startLocal = _panStartLocal;
    final hit = (spanHitAt ?? messageIdAt)?.call(details.localPosition);

    // If returned within drag slop of the press position, clear preview.
    // Uses vertical dy delta along the scroll axis so horizontal pointer drift
    // does not prevent clearing preview when returning to the origin.
    if (hit == origin && startLocal != null) {
      final delta = (details.localPosition.dy - startLocal.dy).abs();
      if (delta < ChatSelectionMetrics.spanSlop) {
        if (selection.hasDragSelection) {
          selection.clearDragSelection();
          onSpanSessionChanged?.call();
        }
        return;
      }
    }

    if (hit != null) {
      _applyDragSelectionAt(details.localPosition);
      onSpanSessionChanged?.call();
    }
  }

  void _onPanEnd(DragEndDetails details) {
    final selection = this.selection;
    if (_spanOriginId != null) {
      _clearSpan();
      return;
    }

    final origin = _panOriginId;
    _panOriginId = null;
    _panStartLocal = null;
    _panAction = ChatDragSelectAction.none;
    if (selection == null || origin == null) {
      _clearSpan();
      return;
    }

    if (selection.hasDragSelection) {
      selection.applyDragSelection();
    } else {
      selection.clearDragSelection();
    }
    _clearSpan();
  }

  void _onPanCancel() {
    _panOriginId = null;
    _panStartLocal = null;
    _panAction = ChatDragSelectAction.none;
    selection?.clearDragSelection();
    selection?.abortSpanFeedback();
    _clearSpan();
  }

  /// Arena / pointer cancel before or during long-press — drop membership
  /// preview and abort any armed tap-highlight ink immediately.
  void _onLongPressCancel() {
    _endPartHold(cancelled: true);
    selection?.abortSpanFeedback();
    _clearSpan();
  }

  void _onLongPressStart(LongPressStartDetails details) {
    if (flingCancelSuppresses?.call() ?? false) return;
    final id = _pointerDownId;
    final selection = this.selection;
    if (id == null || selection == null) return;
    // Check for inline hit (e.g. long-press on a hyperlink).
    // The host may handle link long-press (e.g. preview sheet) instead of entering selection.
    final inlineHit = selection.resolveInlineHit(id, details.globalPosition);
    if (inlineHit != null && selection.handleInlineHitLongPress(inlineHit)) {
      // Code hold-to-copy aborts ink inside the facade. Link long-press keeps
      // press ink until pointer up.
      return;
    }
    if (inlineHit != null) {
      // Unclaimed inline long-press (suppressed code / no link handler):
      // abort ink so message / text selection can own the pointer.
      selection.abortSpanFeedback();
    }
    final bodyPart = switch (inlineHit) {
      final ChatInlineHit$BodyPart hit => hit,
      _ => null,
    };
    final inSelection = selection.isSelectionMode;

    // The part's own hold goes before the message's long press.
    if (bodyPart?.hold case final hold?
        when !inSelection && hold.start(details.globalPosition)) {
      _partHold = hold;
      _reportBodyPartHit(
        bodyPart!,
        ChatBodyPartOutcome.hold,
        gesture: ChatBodyPartGesture.longPress,
      );
      return;
    }

    // The host's platform may make this long press its menu (or nothing)
    // rather than a selection; then no span starts.
    if (onMessageLongPress?.call(id, details.localPosition) ?? false) {
      selection.abortSpanFeedback();
      if (bodyPart != null) {
        _reportBodyPartHit(
          bodyPart,
          ChatBodyPartOutcome.menu,
          gesture: ChatBodyPartGesture.longPress,
          inSelection: inSelection,
        );
      }
      return;
    }

    if (!selection.isSelectable(id)) {
      if (bodyPart != null) {
        _reportBodyPartHit(
          bodyPart,
          ChatBodyPartOutcome.none,
          gesture: ChatBodyPartGesture.longPress,
          inSelection: inSelection,
        );
      }
      return;
    }
    if (bodyPart != null) {
      _reportBodyPartHit(
        bodyPart,
        ChatBodyPartOutcome.toggle,
        gesture: ChatBodyPartGesture.longPress,
        inSelection: inSelection,
      );
    }

    selection.abortSpanFeedback();
    ChatViewportCues.play(ChatViewportCue.messageHeld);
    final polarity = selection.isSelected(id)
        ? _SpanPolarity.unselect
        : _SpanPolarity.select;
    switch (polarity) {
      case _SpanPolarity.unselect:
        selection.toggle(id);
      case _SpanPolarity.select:
        selection.startSelection(id);
    }
    // Keeps the rubber-band live even when this toggle emptied the
    // set (unselect of the last selected message). Auto-scroll must not die,
    // but membership stays frozen empty — no new ids.
    _spanOriginId = id;
    _spanSnapshot = Set<int>.of(selection.selectedIds);
    _spanPolarity = polarity;
    _spanMembershipFrozen = !selection.isSelectionMode;
    _spanHitId = id;
  }

  void _endPartHold({required bool cancelled}) {
    final hold = _partHold;
    _partHold = null;
    hold?.end(cancelled: cancelled);
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    final origin = _spanOriginId;
    final snapshot = _spanSnapshot;
    final polarity = _spanPolarity;
    final selection = this.selection;
    if (origin == null ||
        snapshot == null ||
        polarity == null ||
        selection == null) {
      return;
    }
    _spanPointerLocal = details.localPosition;
    if (!_spanPastSlop) {
      if (details.offsetFromOrigin.distance <= ChatSelectionMetrics.spanSlop) {
        return;
      }
      _spanPastSlop = true;
    }
    _applySpanAt(details.localPosition);
    onSpanSessionChanged?.call();
  }

  void _applySpanAt(Offset local) {
    final origin = _spanOriginId;
    final snapshot = _spanSnapshot;
    final polarity = _spanPolarity;
    final selection = this.selection;
    if (origin == null ||
        snapshot == null ||
        polarity == null ||
        selection == null) {
      return;
    }
    if (_spanMembershipFrozen) return;
    final hit = (spanHitAt ?? messageIdAt)?.call(local);
    if (hit == null) return;
    final chain = spanChain?.call(origin, hit) ?? <int>[origin, hit];
    final next = switch (polarity) {
      _SpanPolarity.unselect => snapshot.difference(chain.toSet()),
      _SpanPolarity.select => _selectSpanIds(
        snapshot,
        chain,
        selection.selectionCap,
      ),
    };
    _spanHitId = hit;
    if (polarity == _SpanPolarity.select) {
      final uncapped =
          snapshot.length + chain.where((id) => !snapshot.contains(id)).length;
      if (selection.selectionCap != null && uncapped > next.length) {
        if (!_spanCapHitSent) {
          _spanCapHitSent = true;
          selection.notifyCapHit();
        }
      } else if (!selection.isAtSelectionCap) {
        _spanCapHitSent = false;
      }
    }
    selection.replaceSelectedIds(next);
    if (next.isEmpty) _spanMembershipFrozen = true;
  }

  /// Desktop/web drag-preview counterpart to [_applySpanAt].
  ///
  /// Edge auto-scroll calls [applySpanAt] without pointer-move events; the pan
  /// path must refresh [ChatSelectionController.updateDragSelection] here or
  /// the preview freezes until the cursor moves again.
  void _applyDragSelectionAt(Offset local) {
    final origin = _panOriginId;
    final selection = this.selection;
    if (origin == null || selection == null) return;
    if (_panAction == ChatDragSelectAction.none) return;
    final hit = (spanHitAt ?? messageIdAt)?.call(local);
    if (hit == null) return;
    final chain = spanChain?.call(origin, hit) ?? <int>[origin, hit];
    selection.updateDragSelection(chain.toSet(), action: _panAction);
  }

  void _clearSpan() {
    final wasLive = _spanOriginId != null || _panOriginId != null;
    _spanOriginId = null;
    _panOriginId = null;
    _panStartLocal = null;
    _panAction = ChatDragSelectAction.none;
    _spanSnapshot = null;
    _spanPolarity = null;
    _spanPastSlop = false;
    _spanMembershipFrozen = false;
    _spanPointerLocal = null;
    _spanHitId = null;
    _spanCapHitSent = false;
    if (wasLive) onSpanSessionChanged?.call();
  }

  void _onTap() {
    if (flingCancelSuppresses?.call() ?? false) return;
    final selection = this.selection;
    final id = _pointerDownId;
    final hit = _pointerDownInlineHit;
    if (hit is ChatInlineHit$BodyPart &&
        !hit.isText &&
        selection != null &&
        id != null) {
      final inSelection = selection.isSelectionMode;
      final outcome = _arbitrateBodyPartTap(selection, id, hit);
      _reportBodyPartHit(hit, outcome, inSelection: inSelection);
      return;
    }
    if (selection != null && hit != null && selection.handleInlineHit(hit)) {
      // Activating another message's link is a click away from the text
      // selection: dismiss it, as a click on the other message's text would.
      if (hit.messageId != selection.textSelectionSubject) {
        selection.clearTextSelection();
      }
      return;
    }
    if (selection case final sel? when sel.isTextSelectionActive) {
      sel.clearTextSelection();
      return;
    }
    if (id == null) {
      onBackgroundTap?.call();
      return;
    }
    // Dismissing text selection above is no message tap; toggling a row and
    // the idle tap below are, and a barrier is not part of the message.
    if (_pointerDownBarred) return;
    if (selection case final sel? when sel.isSelectionMode) {
      if (!sel.isSelectable(id)) return;
      sel.toggle(id);
      return;
    }
    // The tap that revealed a spoiler is the reveal and no message tap. Message
    // selection and text-selection dismiss above are not message taps: a row
    // being toggled or a selection being dismissed stays that, wherever the
    // pointer lands.
    if (_pointerDownSpoilersHidden &&
        (selection?.spoilers.isRevealed(id) ?? false)) {
      return;
    }
    final local = _pointerDownLocal;
    if (local == null) return;
    final policy =
        selection?.selectionPolicy ?? const ChatSelectionPolicy.mobile();
    final idleTap = onIdleMessageTap;
    if (!policy.routesPrimaryTapToIdleMessage || idleTap == null) {
      _press(() => onBackgroundTap?.call());
      return;
    }
    _press(() => _idleTap(id, local));
  }

  // The rest of [_onTap] for a body part, in its order: the facade's
  // activation (normal mode, activate role), then text dismiss, toggle, and the
  // menu for a menu part. The spoiler-reveal rule of a text body does not
  // apply: a part's own reveal is the body's activation.
  ChatBodyPartOutcome _arbitrateBodyPartTap(
    ChatSelectionController selection,
    int id,
    ChatInlineHit$BodyPart hit,
  ) {
    if (selection.handleInlineHit(hit)) {
      if (hit.messageId != selection.textSelectionSubject) {
        selection.clearTextSelection();
      }
      return ChatBodyPartOutcome.activate;
    }
    if (selection.isTextSelectionActive) {
      selection.clearTextSelection();
      return ChatBodyPartOutcome.dismiss;
    }
    if (selection.isSelectionMode) {
      if (!selection.isSelectable(id)) return ChatBodyPartOutcome.none;
      selection.toggle(id);
      return ChatBodyPartOutcome.toggle;
    }
    final local = _pointerDownLocal;
    if (hit.role != ChatBodyPartRole.menu || local == null) {
      return ChatBodyPartOutcome.none;
    }
    // A menu part is a secondary click wherever a primary tap does not open
    // the menu; where it does (the idle message tap), it is that tap.
    final idle = onIdleMessageTap;
    final secondary = _onSecondaryMessageTap;
    final openMenu = selection.selectionPolicy.routesPrimaryTapToIdleMessage
        ? idle ?? secondary
        : secondary ?? idle;
    if (openMenu == null) return ChatBodyPartOutcome.none;
    void open() => openMenu(id, local, ChatMessageMenuGesture.primaryTap);
    identical(openMenu, idle) ? _press(open) : open();
    return ChatBodyPartOutcome.menu;
  }

  /// Emits the [ChatSelectionOp.hit] event for [gesture] on [hit] arbitrated
  /// as [outcome]; [inSelection] is the mode when the gesture landed (the
  /// facade's current mode when not given).
  void _reportBodyPartHit(
    ChatInlineHit$BodyPart hit,
    ChatBodyPartOutcome outcome, {
    ChatBodyPartGesture gesture = ChatBodyPartGesture.tap,
    bool? inSelection,
  }) {
    final named = switch (hit.partId) {
      final ChatDiagnosablePart part => part,
      _ => null,
    };
    final selecting = inSelection ?? selection?.isSelectionMode ?? false;
    ChatDiagnostics.current.emit(
      ChatEventLevel.debug,
      ChatEventCategory.media,
      ChatSelectionOp.hit,
      correlation: ChatCorrelation(
        chatId: selection?.chatId,
        scrollId: hit.messageId.toString(),
        mediaItemId: named?.diagnosticItemId,
      ),
      fields: () => {
        if (named != null) 'part': named.diagnosticName,
        'role': hit.role,
        'gesture': gesture,
        'mode': selecting ? 'selection' : 'normal',
        'outcome': outcome,
      },
    );
  }
}

/// A press while another may follow it.
class _FirstPress {
  _FirstPress(this.id, this.local);

  final int id;
  final Offset local;

  /// Ends the time for a second press.
  late final Timer window;

  /// Whether it was a tap of the message.
  bool tapped = false;

  /// Whether that tap waits for the window's end.
  bool waits = false;
}

enum _SpanPolarity { select, unselect }

/// [snapshot] plus [chain] from origin toward the hit, stopping at [cap].
/// A null [cap] takes the full union.
Set<int> _selectSpanIds(Set<int> snapshot, List<int> chain, int? cap) {
  if (cap == null) return {...snapshot, ...chain};
  final next = Set<int>.of(snapshot);
  for (final id in chain) {
    if (next.contains(id)) continue;
    if (next.length >= cap) break;
    next.add(id);
  }
  return next;
}
