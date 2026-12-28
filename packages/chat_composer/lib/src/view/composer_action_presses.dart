import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// The presses under way on the composer's raw pointer actions, by action
/// id: one at a time each.
///
/// A press is followed through the pointer router, not through the button's
/// own listener, so it outlives a rebuild that moves the button in the tree
/// (a wrapper added, the denied form). [keep] is what ends one early.
final class ComposerActionPresses {
  final Map<String, _Press> _presses = {};

  // The actions whose cancelled press still has its pointer down.
  final Set<String> _held = {};

  /// Whether the pointer of a press cancelled by [keep] is still down on the
  /// action [id]. An action that now takes a tap must not take that one: its
  /// lift ends a press that meant something else.
  bool isHeld(String id) => _held.contains(id);

  /// Starts a press on the action [id] at [event], unless one is under way.
  void start(
    String id,
    PointerDownEvent event,
    ValueChanged<PointerEvent> handler,
  ) {
    if (_presses.containsKey(id)) return;
    _presses[id] = _Press(
      event,
      handler,
      onEnd: () => _presses.remove(id),
      // Past this event: a tap may be told of the lift after this is.
      onLifted: () => scheduleMicrotask(() => _held.remove(id)),
    );
    handler(event);
  }

  /// Hands each press the handler its action has now; one whose action has
  /// none in [handlers] is cancelled.
  ///
  /// Called while the composer builds, so the cancel itself waits for the
  /// frame's own work to end: a handler may rebuild the host. Nothing else
  /// reaches it in between.
  void keep(Map<String, ValueChanged<PointerEvent>> handlers) {
    if (_presses.isEmpty) return;
    for (final MapEntry(key: id, value: press) in _presses.entries.toList()) {
      switch (handlers[id]) {
        case final handler?:
          press.handler = handler;
        case null:
          _held.add(id);
          press.abandon();
      }
    }
  }

  /// Cancels what is under way.
  void dispose() => keep(const {});
}

final class _Press {
  _Press(
    PointerDownEvent down,
    this.handler, {
    required this.onEnd,
    required this.onLifted,
  }) : _last = down {
    GestureBinding.instance.pointerRouter.addRoute(
      down.pointer,
      _route,
      down.transform,
    );
  }

  ValueChanged<PointerEvent> handler;
  final VoidCallback onEnd;
  final VoidCallback onLifted;
  PointerEvent _last;
  var _abandoned = false;

  void _route(PointerEvent event) {
    switch (event) {
      case PointerMoveEvent():
        if (_abandoned) return;
        _last = event;
        handler(event);
      case PointerUpEvent() || PointerCancelEvent():
        GestureBinding.instance.pointerRouter.removeRoute(
          event.pointer,
          _route,
        );
        if (_abandoned) return onLifted();
        onEnd();
        handler(event);
      // The down is routed here too, after the button has given it.
      case _:
        break;
    }
  }

  void abandon() {
    _abandoned = true;
    onEnd();
    final last = _last;
    final cancel = PointerCancelEvent(
      viewId: last.viewId,
      timeStamp: last.timeStamp,
      pointer: last.pointer,
      kind: last.kind,
      device: last.device,
      position: last.position,
      buttons: last.buttons,
    ).transformed(last.transform);
    scheduleMicrotask(() => handler(cancel));
  }
}
