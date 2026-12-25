import 'package:flutter/painting.dart';

/// The colours of a sender's drawn picture in a platform notification.
abstract final class NoticeAvatarTokens {
  /// The fills a name picks from, by its hash.
  static const List<Color> fills = [
    Color(0xFFE17076),
    Color(0xFFFAA774),
    Color(0xFFA695E7),
    Color(0xFF7BC862),
    Color(0xFF6EC9CB),
    Color(0xFF65AADD),
    Color(0xFFEE7AAE),
  ];

  /// The initials on a fill.
  static const Color initials = Color(0xFFFFFFFF);
}
