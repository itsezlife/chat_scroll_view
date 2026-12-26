import 'package:chat_scroll_view/src/chat_scroll/chat_body_part_drag.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

/// Wins a pointer for the [ChatBodyPartDrag] it went down on, against the
/// list's drag and the viewport's other recognizers.
@internal
class ChatBodyPartDragRecognizer extends HorizontalDragGestureRecognizer {
  /// Creates the recognizer; [onBegin] runs as a drag is won, before its
  /// part hears of it, and drops the drag when it answers false.
  ChatBodyPartDragRecognizer({required this.onBegin, super.debugOwner}) {
    onStart = _start;
    onUpdate = (details) => _live?.update(details.globalPosition);
    onEnd = (_) => _finish(cancelled: _taken);
  }

  /// Whether the drag that was just won goes to its part.
  final bool Function() onBegin;

  ChatBodyPartDrag? _claim;
  ChatBodyPartDrag? _live;
  Offset _press = Offset.zero;
  bool _taken = false;

  /// Offers the pointer of [event] to [claim].
  void claim(ChatBodyPartDrag claim, PointerDownEvent event) {
    _finish(cancelled: true);
    _claim = claim;
    _press = event.position;
    _taken = false;
    final atPress =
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
  ) => switch (_claim?.slop) {
    final slop? => globalDistanceMoved.abs() > slop,
    null => super.hasSufficientGlobalDistanceToAccept(
      pointerDeviceKind,
      deviceTouchSlop,
    ),
  };

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerCancelEvent) _taken = true;
    super.handleEvent(event);
  }

  void _start(DragStartDetails details) {
    final claim = _claim;
    if (claim == null || !onBegin()) return;
    _live = claim;
    claim.start(_press, details.globalPosition);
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
