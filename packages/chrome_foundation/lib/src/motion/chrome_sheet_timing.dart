/// Timing of a bottom sheet under a pull.
abstract final class ChromeSheetTiming {
  /// How long a sheet pulled down by its whole dismiss distance takes to
  /// spring back (250 ms); a shorter pull takes its share of it.
  static const Duration springBack = Duration(milliseconds: 250);
}
