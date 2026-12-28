import 'package:flutter/painting.dart';

/// The four colour points of the chats' own gradient, which its solid and
/// linear forms take their colours from.
abstract final class WallpaperTokens {
  /// The first point.
  static const Color first = Color(0xFF5E9E8A);

  /// The second point, and the solid wallpaper.
  static const Color second = Color(0xFF28493F);

  /// The third point.
  static const Color third = Color(0xFF8AA66A);

  /// The fourth point.
  static const Color fourth = Color(0xFF2A4A52);
}
