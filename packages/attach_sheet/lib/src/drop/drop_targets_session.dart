import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A drag over places that take files (the rows of a chat list), without
/// widgets: which one is lit, and when one opens under a drag that rests on
/// it. Its value is the lit place, null for none.
///
/// | The drag | The place |
/// | --- | --- |
/// | comes over one that takes files | lit at once, the last one dark |
/// | comes over one that does not | not lit, never opens |
/// | rests on a lit one for [opensAfter] | opens, once until the drag has left it |
/// | moves on it | the time starts anew |
/// | leaves, or is let go | dark, nothing opens |
final class DropTargetsSession<T extends Object> extends ValueNotifier<T?> {
  /// A session with no drag.
  DropTargetsSession({
    required this.targetAt,
    required this.takes,
    required this.onOpen,
    this.opensAfter,
  }) : super(null);

  /// The place at a position; null between and beside them.
  final T? Function(Offset position) targetAt;

  /// Whether a place takes files.
  final bool Function(T target) takes;

  /// Called with the place a drag rested on.
  final ValueChanged<T> onOpen;

  /// How long a drag rests on a place before it opens; null for never.
  final Duration? opensAfter;

  Offset? _position;
  Timer? _timer;
  T? _opened;

  /// The drag is at [position].
  void moveTo(Offset position) {
    if (position == _position) return;
    _position = position;
    _look(position);
  }

  /// The drag is gone.
  void end() {
    _timer?.cancel();
    _timer = null;
    _position = null;
    _opened = null;
    value = null;
  }

  void _look(Offset position) {
    final target = targetAt(position);
    value = target != null && takes(target) ? target : null;
    if (value != _opened) _opened = null;
    _timer?.cancel();
    _timer = switch (opensAfter) {
      final opensAfter? when value != null && _opened == null => Timer(
        opensAfter,
        _rested,
      ),
      _ => null,
    };
  }

  // The places may have moved under the resting pointer: the one there now is
  // lit instead, and gets its own time.
  void _rested() {
    final rested = value;
    if (_position case final position?) _look(position);
    if (rested == null || value != rested) return;
    _timer?.cancel();
    _timer = null;
    _opened = rested;
    onOpen(rested);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
