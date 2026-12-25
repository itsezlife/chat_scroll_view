import 'dart:async';

import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:flutter/foundation.dart';

/// How far the soft keyboard reaches up from the window's end, on every frame
/// of its way: what a surface over the chat follows (the reaction picker).
///
/// A platform that measures the keyboard without the bottom safe area gets it
/// added back while the keyboard shows any height at all.
final class SoftKeyboardExtent extends ValueNotifier<double> {
  /// The extent of [keyboard] over a window whose bottom safe area is what
  /// [safeBottom] says.
  SoftKeyboardExtent(this._keyboard, {required double Function() safeBottom})
    : _safeBottom = safeBottom,
      super(0) {
    _onHeight(_keyboard.restingHeight);
    _heights = _keyboard.heights.listen(_onHeight);
  }

  final SoftKeyboardPort _keyboard;
  final double Function() _safeBottom;
  late final StreamSubscription<double> _heights;

  void _onHeight(double height) => value = switch (height) {
    <= 0 => 0,
    _ when _keyboard.heightsIncludeSafeArea => height,
    _ => height + _safeBottom(),
  };

  @override
  void dispose() {
    unawaited(_heights.cancel());
    super.dispose();
  }
}
