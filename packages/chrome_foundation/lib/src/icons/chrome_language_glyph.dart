import 'package:chrome_foundation/src/icons/chrome_stroke_glyph.dart';

/// The glyph of a language, one stroked path on a 24 grid.
abstract final class ChromeLanguageGlyph {
  /// A globe with one meridian and its equator.
  static const ChromeStrokeGlyph globe = ChromeStrokeGlyph.pathData(
    'M22 12 C22 17.523 17.523 22 12 22 C6.477 22 2 17.523 2 12 '
    'C2 6.477 6.477 2 12 2 C17.523 2 22 6.477 22 12 Z '
    'M12 2 C9.433 4.696 8 8.277 8 12 C8 15.723 9.433 19.304 12 22 '
    'C14.567 19.304 16 15.723 16 12 C16 8.277 14.567 4.696 12 2 Z '
    'M2 12 L22 12',
  );
}
