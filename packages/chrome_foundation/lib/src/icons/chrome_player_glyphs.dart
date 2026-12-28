import 'package:chrome_foundation/src/icons/chrome_stroke_glyph.dart';

/// The glyphs of a player's controls, each one stroked path on a 24 grid.
abstract final class ChromePlayerGlyphs {
  /// To the previous track: a bar and an arrowhead.
  static const ChromeStrokeGlyph skipPrevious = ChromeStrokeGlyph.pathData(
    'M19 5 L9.5 12 L19 19 Z M5 5 L5 19',
  );

  /// To the next track.
  static const ChromeStrokeGlyph skipNext = ChromeStrokeGlyph.pathData(
    'M5 5 L14.5 12 L5 19 Z M19 5 L19 19',
  );

  /// Repeat: two arrows after each other.
  static const ChromeStrokeGlyph repeat = ChromeStrokeGlyph.pathData(
    'M17 2 L21 6 L17 10 M3 11 L3 10 C3 7.791 4.791 6 7 6 L21 6 M7 22 '
    'L3 18 L7 14 M21 13 L21 14 C21 16.209 19.209 18 17 18 L3 18',
  );

  /// Repeat with a one inside.
  static const ChromeStrokeGlyph repeatOne = ChromeStrokeGlyph.pathData(
    'M17 2 L21 6 L17 10 M3 11 L3 10 C3 7.791 4.791 6 7 6 L21 6 M7 22 '
    'L3 18 L7 14 M21 13 L21 14 C21 16.209 19.209 18 17 18 L3 18 M11 10 '
    'L12.5 10 L12.5 14',
  );

  /// Two lines that cross.
  static const ChromeStrokeGlyph shuffle = ChromeStrokeGlyph.pathData(
    'M18 14 L22 18 L18 22 M18 2 L22 6 L18 10 M2 18 L3.97 18 '
    'C5.27 18 6.49 17.37 7.24 16.3 L12.96 7.7 '
    'C13.71 6.63 14.93 6 16.23 6 L22 6 M2 6 L3.97 6 '
    'C5.35 6 6.64 6.71 7.37 7.88 M22 18 L16.04 18 '
    'C14.7 18 13.45 17.32 12.7 16.2 L12.4 15.7',
  );

  /// One arrow down and one up.
  static const ChromeStrokeGlyph reversed = ChromeStrokeGlyph.pathData(
    'M21 16 L17 20 L13 16 M17 20 L17 4 M3 8 L7 4 L11 8 M7 4 L7 20',
  );

  /// A speaker with one wave.
  static const ChromeStrokeGlyph volumeLow = ChromeStrokeGlyph.pathData(
    'M11 4.702 C11.005 4.415 10.833 4.154 10.568 4.044 '
    'C10.302 3.934 9.997 3.998 9.797 4.204 L6.413 7.587 '
    'C6.149 7.852 5.79 8.001 5.416 8 L3 8 C2.448 8 2 8.448 2 9 L2 15 '
    'C2 15.552 2.448 16 3 16 L5.416 16 '
    'C5.79 15.999 6.149 16.148 6.413 16.413 L9.796 19.797 '
    'C9.996 20.004 10.302 20.068 10.568 19.958 '
    'C10.834 19.848 11.005 19.586 11 19.298 Z M16 9 '
    'C17.333 10.778 17.333 13.222 16 15',
  );

  /// A speaker with two waves.
  static const ChromeStrokeGlyph volumeHigh = ChromeStrokeGlyph.pathData(
    'M11 4.702 C11.005 4.415 10.833 4.154 10.568 4.044 '
    'C10.302 3.934 9.997 3.998 9.797 4.204 L6.413 7.587 '
    'C6.149 7.852 5.79 8.001 5.416 8 L3 8 C2.448 8 2 8.448 2 9 L2 15 '
    'C2 15.552 2.448 16 3 16 L5.416 16 '
    'C5.79 15.999 6.149 16.148 6.413 16.413 L9.796 19.797 '
    'C9.996 20.004 10.302 20.068 10.568 19.958 '
    'C10.834 19.848 11.005 19.586 11 19.298 Z M16 9 '
    'C17.333 10.778 17.333 13.222 16 15 M19.364 18.364 '
    'C22.879 14.849 22.879 9.151 19.364 5.636',
  );

  /// Another device: a screen that waves come to from its corner.
  static const ChromeStrokeGlyph cast = ChromeStrokeGlyph.pathData(
    'M2 8 L2 6 C2 4.9 2.9 4 4 4 L20 4 C21.1 4 22 4.9 22 6 L22 18 '
    'C22 19.1 21.1 20 20 20 L14 20 M2 12 C6.2 12.4 9.6 15.8 10 20 '
    'M2 16 C4 16.4 5.6 18 6 20 M2 20 L2.01 20',
  );
}
