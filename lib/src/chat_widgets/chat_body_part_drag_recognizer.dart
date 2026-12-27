import 'package:chat_scroll_view/src/chat_scroll/chat_body_part_drag.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

/// Wins a pointer for the [ChatBodyPartDrag] it went down on, against the
/// list's drag, the viewport's other recognizers and what is round the list
/// (a page that closes by a drag).
///
/// The pointer is won at the device's slop, where the others take it, and the
/// part hears of its drag at its own [ChatBodyPartDrag.slop]. Between the two
/// the press is nobody else's, and one that lifts there is still the tap.
@internal
class ChatBodyPartDragRecognizer extends HorizontalDragGestureRecognizer {
  /// Creates the recognizer; [onBegin] runs as a drag begins, before its
  /// part hears of it, and drops the drag when it answers false. [onTap] runs
  /// for a pointer that was won and lifted before its drag began.
  ChatBodyPartDragRecognizer({
    required this.onBegin,
    required this.onTap,
    super.debugOwner,
  }) {
    onStart = (details) {
      _waits = true;
      _move(details.globalPosition);
    };
    onUpdate = (details) => _move(details.globalPosition);
    onEnd = (_) => _lift();
  }

  /// Whether the drag that begins goes to its part.
  final bool Function() onBegin;

  /// The pointer that was won lifted where it went down.
  final VoidCallback onTap;

  ChatBodyPartDrag? _claim;
  ChatBodyPartDrag? _live;
  Offset _press = Offset.zero;
  Offset _place = Offset.zero;
  bool _taken = false;
  bool _atPress = false;
  // Won, and not yet past the part's own slop.
  bool _waits = false;

  /// Offers the pointer of [event] to [claim].
  void claim(ChatBodyPartDrag claim, PointerDownEvent event) {
    _finish(cancelled: true);
    _claim = claim;
    _press = event.position;
    _taken = false;
    _waits = false;
    final atPress = _atPress =
        event.buttons == kPrimaryButton &&
        (claim.startsAtPress ||
            claim.startsAtMousePress && event.kind == PointerDeviceKind.mouse);
    onlyAcceptDragOnThreshold = !atPress;
    addPointer(event);
    if (atPress) resolvePointer(event.pointer, GestureDisposition.accepted);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      ) ||
      globalDistanceMoved.abs() > (_claim?.slop ?? double.infinity);

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerCancelEvent) _taken = true;
    super.handleEvent(event);
  }

  void _move(Offset global) {
    _place = global;
    if (!_waits) {
      _live?.update(global);
      return;
    }
    final claim = _claim;
    if (claim == null) return;
    final slop = _atPress ? null : claim.slop;
    if (slop != null && (global.dx - _press.dx).abs() <= slop) return;
    _waits = false;
    if (!onBegin()) return;
    _live = claim;
    claim.start(_press, global);
  }

  void _lift() {
    final isTap =
        _waits && !_taken && (_place - _press).distance <= (_claim?.slop ?? 0);
    _waits = false;
    _finish(cancelled: _taken);
    if (isTap) onTap();
  }

  void _finish({required bool cancelled}) {
    final live = _live;
    _live = null;
    live?.end(cancelled: cancelled);
  }

  @override
  void dispose() {
    _finish(cancelled: true);
    super.dispose();
  }
}
