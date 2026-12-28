import 'dart:async';

import 'package:flutter/gestures.dart';

/// Lifts a picture out of its group and carries it.
///
/// | Press | Lifts |
/// | --- | --- |
/// | the mouse, on a picture a click does nothing to | at once |
/// | the mouse, on another | past [slop], or held for [hold] |
/// | a finger | held for [hold] without moving away, else the list scrolls |
///
/// Released before that it is a click, left to whoever takes it. Only the
/// primary button, and one pointer at a time.
class ConfirmBoxLiftRecognizer extends OneSequenceGestureRecognizer {
  /// One that tells [onLift], [onCarry], [onDrop] and [onCancel].
  ConfirmBoxLiftRecognizer({super.debugOwner});

  /// How far the pressed mouse moves before it lifts.
  double slop = 0;

  /// How long a still press takes to lift.
  Duration hold = Duration.zero;

  /// Whether a click means something here, so that a press waits.
  bool hasClick = true;

  /// Lifted, by a press at this place on the screen.
  void Function(Offset pressed)? onLift;

  /// The pointer is here on the screen.
  void Function(Offset position)? onCarry;

  /// Let go.
  void Function()? onDrop;

  /// Taken away.
  void Function()? onCancel;

  Timer? _wait;
  PointerDownEvent? _down;
  bool _lifted = false;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      _down == null &&
      event.buttons == kPrimaryButton &&
      super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _down = event;
    if (!hasClick && event.kind == PointerDeviceKind.mouse) {
      resolve(GestureDisposition.accepted);
    } else {
      _wait = Timer(hold, () => resolve(GestureDisposition.accepted));
    }
  }

  @override
  void handleEvent(PointerEvent event) {
    final down = _down;
    if (down == null || event.pointer != down.pointer) return;
    switch (event) {
      case PointerMoveEvent(:final position):
        final way = (position - down.position).distance;
        if (!_lifted) {
          if (event.kind == PointerDeviceKind.mouse) {
            if (way > slop) resolve(GestureDisposition.accepted);
          } else if (way > kTouchSlop) {
            resolve(GestureDisposition.rejected);
          }
        }
        if (_lifted) onCarry?.call(position);
      case PointerUpEvent():
        if (_lifted) {
          _reset();
          onDrop?.call();
        } else {
          resolve(GestureDisposition.rejected);
        }
        stopTrackingPointer(event.pointer);
      case PointerCancelEvent():
        _end();
        stopTrackingPointer(event.pointer);
      default:
    }
  }

  @override
  void acceptGesture(int pointer) {
    super.acceptGesture(pointer);
    final down = _down;
    if (down == null || down.pointer != pointer || _lifted) return;
    _wait?.cancel();
    _lifted = true;
    onLift?.call(down.position);
  }

  @override
  void rejectGesture(int pointer) {
    if (_down?.pointer == pointer) _end();
    super.rejectGesture(pointer);
    stopTrackingPointer(pointer);
  }

  void _reset() {
    _wait?.cancel();
    _wait = null;
    _down = null;
    _lifted = false;
  }

  void _end() {
    final lifted = _lifted;
    _reset();
    if (lifted) onCancel?.call();
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    if (_down?.pointer == pointer) _end();
  }

  @override
  String get debugDescription => 'confirm box lift';

  @override
  void dispose() {
    _reset();
    super.dispose();
  }
}
