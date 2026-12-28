import 'package:chrome_foundation/chrome_foundation.dart';

/// The geometry of the app's page header (`GlassHeaderBar`): a bar of
/// [barHeight] below the safe area holding floating glass pills, not a
/// solid strip, so the page scrolls on behind them.
abstract final class GlassHeaderMetrics {
  /// The bar's height below the top safe area.
  static const double barHeight = 56;

  /// The painted height of every pill, centred in the bar.
  static const double pillHeight = 46;

  /// From the screen's side edge to the first or last pill.
  static const double edgeInset = 6;

  /// Between two neighbouring pills.
  static const double pillGap = 6;

  /// The width of one action inside a pill of several; a pill of one action
  /// is round, [pillHeight] wide.
  static const double actionExtent = 38;

  /// The size of an action's icon.
  static const double iconSize = 24;

  /// The back arrow's glyph; a back that turns into an X (a selection's)
  /// morphs it with its own motion.
  static const ChromeBackGlyph backGlyph = ChromeBackGlyph();

  /// The largest text scale the header's words take: a title and a
  /// subtitle fit the pill's height up to it, and the header stays a bar,
  /// not a page of its own, at the largest accessibility sizes.
  static const double maxTextScale = 1.2;
}
