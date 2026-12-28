import 'package:flutter/painting.dart';

/// The colours of the buttons that float over a chat's edge (page down,
/// search up and down).
abstract final class SideControlTokens {
  /// The fill of a button's count pill.
  static const Color counter = Color(0xFF229AF0);

  /// The digits on [counter].
  static const Color onCounter = Color(0xFFFFFFFF);

  /// The hairline around a glass button: white at 0.18.
  static const Color edge = Color.from(alpha: 0.18, red: 1, green: 1, blue: 1);
}
