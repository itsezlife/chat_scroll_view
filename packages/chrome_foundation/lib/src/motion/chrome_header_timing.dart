import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:flutter/animation.dart';

/// Timing of a page's opaque header bar: its cells coming and going, the
/// shadow under it, the selection taking it over and the edit mode's
/// "Done".
abstract final class ChromeHeaderTiming {
  /// A bar cell (search, settings, overflow) or the search field showing
  /// or hiding: alpha, and a scale from [hiddenScale]; 350 ms, decelerating
  /// sharply.
  static const MotionSpec control = MotionSpec(
    Duration(milliseconds: 350),
    Curves.easeOutQuint,
  );

  /// The scale a bar cell shows from and hides to.
  static const double hiddenScale = 0.4;

  /// The shadow under the bar coming as the list leaves its top and going
  /// as it comes back: 350 ms, decelerating sharply.
  static const MotionSpec shadow = MotionSpec(
    Duration(milliseconds: 350),
    Curves.easeOutQuint,
  );

  /// The selection taking the bar over: the band under it collapses and
  /// the rows rise with it, 200 ms, easing.
  static const MotionSpec selection = MotionSpec(
    Duration(milliseconds: 200),
    Curves.ease,
  );

  /// The selection's cells growing in from [selectionCellScale] of their
  /// height: 200 ms.
  static const MotionSpec selectionCells = MotionSpec(
    Duration(milliseconds: 200),
    Curves.easeInOut,
  );

  /// The height a selection's cell grows from, a fraction of its own.
  static const double selectionCellScale = 0.1;

  /// The edit mode's "Done" fading in or out: 180 ms.
  static const MotionSpec done = MotionSpec(
    Duration(milliseconds: 180),
    Curves.easeInOut,
  );
}
