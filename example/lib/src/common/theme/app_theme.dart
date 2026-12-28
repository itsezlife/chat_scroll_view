import 'package:chrome_foundation/chrome_foundation.dart' show ChromePalette;
import 'package:flutter/material.dart';

/// The app's one theme: the chrome [palette], and the Material theme the
/// framework's own widgets read, derived from it.
abstract final class AppTheme {
  /// The chrome palette of the app.
  static const ChromePalette palette = ChromePalette.dark();

  /// The colour the Material scheme is grown from.
  static const Color brand = Colors.blue;

  /// The Material theme beside a chrome [palette].
  ///
  /// Only the palette's brightness reaches the scheme: its tonal roles are
  /// grown from [brand], since the pages that still read `Theme.of` are drawn
  /// in them. A role is taken from the palette here once its page is.
  static ThemeData material(ChromePalette palette) => ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: brand,
      brightness: palette.brightness,
    ),
  );
}
