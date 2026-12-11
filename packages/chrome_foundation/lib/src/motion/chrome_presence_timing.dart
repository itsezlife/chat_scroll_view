import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:flutter/animation.dart';

/// Timing of **presence** on screen: a header's status line changing, a chat
/// list row's preview giving way to a send action, the online dot.
abstract final class ChromePresenceTiming {
  /// A header's status line changing in place ("online" to "typing", a
  /// connection status coming): the line swaps at once and its box eases to
  /// the new width, so a header that hugs its title follows: 380 ms, ease
  /// out quint.
  static const MotionSpec lineWidth = MotionSpec(
    Duration(milliseconds: 380),
    Curves.easeOutQuint,
  );

  /// A status line's old content fading out as it moves down and the new
  /// one fading in from above: 200 ms, ease in and out.
  static const MotionSpec lineSlide = MotionSpec(
    Duration(milliseconds: 200),
    Curves.easeInOut,
  );

  /// A status line's plain crossfade: 200 ms, linear.
  static const MotionSpec lineFade = MotionSpec(
    Duration(milliseconds: 200),
    Curves.linear,
  );

  /// A row's preview and its send action trading places: one fades and
  /// moves out as the other fades and moves in, 200 ms, linear.
  static const MotionSpec rowActivity = MotionSpec(
    Duration(milliseconds: 200),
    Curves.linear,
  );

  /// How long a row whose send action just ended waits for the message
  /// that may have ended it before the preview comes back: 100 ms. Not a
  /// motion: a window, unscaled by the motion speed.
  static const Duration rowActivityWait = Duration(milliseconds: 100);

  /// The online dot growing in or shrinking away: 150 ms, linear.
  static const MotionSpec onlineDot = MotionSpec(
    Duration(milliseconds: 150),
    Curves.linear,
  );
}

/// Timing of the **send action indicators**: the looping marks before a
/// send action's words. Each loops for as long as it shows.
abstract final class ChromeSendActionTiming {
  /// Typing dots: each dot's cycle, 800 ms.
  static const Duration dotsCycle = Duration(milliseconds: 800);

  /// Typing dots: a dot growing, then shrinking back, each 320 ms
  /// decelerating; it rests for the rest of [dotsCycle].
  static const Duration dotsPulse = Duration(milliseconds: 320);

  /// Typing dots: how far each dot trails the one before it, 150 ms.
  static const Duration dotsLag = Duration(milliseconds: 150);

  /// Recording: the arcs' widening loop, 800 ms, linear.
  static const Duration record = Duration(milliseconds: 800);

  /// Uploading: the chevrons' march, 500 ms, linear.
  static const Duration upload = Duration(milliseconds: 500);

  /// A round video: the dot's fade one way, 400 ms, linear (back and
  /// forth).
  static const Duration round = Duration(milliseconds: 400);

  /// Choosing a sticker: the eyes' look to one side, 500 ms, then a hold
  /// as long; the next look goes the other way.
  static const Duration eyesLook = Duration(milliseconds: 500);
}
