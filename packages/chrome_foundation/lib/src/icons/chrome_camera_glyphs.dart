import 'package:chrome_foundation/src/icons/chrome_stroke_glyph.dart';

/// The glyphs of a camera's controls, each one stroked path on a 24 grid, so
/// no line of it overlaps another into a darker spot.
abstract final class ChromeCameraGlyphs {
  /// Change to the other camera: two arrows around a lens.
  static const ChromeStrokeGlyph change = ChromeStrokeGlyph.pathData(
    'M3 12 C3 7.029 7.029 3 12 3 C14.516 3.009 16.931 3.991 18.74 5.74 L21 8 '
    'M21 3 L21 8 L16 8 '
    'M21 12 C21 16.971 16.971 21 12 21 C9.484 20.991 7.069 20.009 5.26 18.26 '
    'L3 16 M8 16 L3 16 L3 21 '
    'M14.0 12 C14.0 13.10 13.10 14.0 12 14.0'
    ' C10.90 14.0 10.0 13.10 10.0 12 C10.0 10.90 10.90 10.0 12 10.0 C13.10 10.0 14.0 10.90 14.0 12 Z',
  );

  /// The light on: a bolt.
  static const ChromeStrokeGlyph flash = ChromeStrokeGlyph.pathData(
    'M4 14 C3.16 14 2.63 13.03 3.22 12.37 L13.12 2.17 '
    'C13.5 1.75 14.2 2.1 13.98 2.63 L12.06 8.65 C11.82 9.3 12.3 10 13 10 '
    'L20 10 C20.84 10 21.37 10.97 20.78 11.63 L10.88 21.83 '
    'C10.5 22.25 9.8 21.9 10.02 21.37 L11.94 15.35 C12.18 14.7 11.7 14 11 14 Z',
  );

  /// The light off: the bolt, broken by a line across it.
  static const ChromeStrokeGlyph flashOff = ChromeStrokeGlyph.pathData(
    'M10.51 4.86 L13.12 2.17 C13.5 1.75 14.2 2.1 13.98 2.63 L12.6 6.95 '
    'M15.66 10 L20 10 C20.84 10 21.37 10.97 20.78 11.63 L19.06 13.4 '
    'M16.27 16.27 L10.88 21.83 C10.5 22.25 9.8 21.9 10.02 21.37 '
    'L11.94 15.35 C12.18 14.7 11.7 14 11 14 L4 14 '
    'C3.16 14 2.63 13.03 3.22 12.37 L7.73 7.73 '
    'M2 2 L22 22',
  );
}
