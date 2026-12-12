import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:flutter/animation.dart';

/// Timing of the **in-app notice banner**: the card a message from another
/// chat shows at the top of the window while the app is in front.
abstract final class ChromeNoticeBannerTiming {
  /// The card sliding down from above the window, and back up when it
  /// goes (timed out, swiped up, replaced): 400 ms, ease in and out. Both
  /// ways start from where the card is, so a card let go mid-drag leaves
  /// from there.
  static const MotionSpec slide = MotionSpec(
    Duration(milliseconds: 400),
    Curves.easeInOut,
  );

  /// A card let go without dismissing it settling back in place: 300 ms,
  /// ease in and out.
  static const MotionSpec settle = MotionSpec(
    Duration(milliseconds: 300),
    Curves.easeInOut,
  );
}
