import 'dart:math' as math;

import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:chrome_foundation/src/motion/overshoot_curve.dart';
import 'package:flutter/animation.dart';
import 'package:meta/meta.dart';

/// How a **counter roll** moves: the timing of each change, how far the
/// digits travel, the bump, and the rules that differ from one counter to
/// another. A value; the presets are the counters the chrome has, and a
/// host builds its own with the open fields.
///
/// | Field | [dialogRow] | [tab] | [sideControl] |
/// | --- | --- | --- | --- |
/// | [appear] | 220 ms, overshoot | 250 ms, accelerate-decelerate | 220 ms, overshoot |
/// | [disappear] | 150 ms, cubic (0.25, 0.1, 0.25, 1) | 250 ms, accelerate-decelerate | 150 ms, cubic (0.25, 0.1, 0.25, 1) |
/// | [replace] | 430 ms, cubic (0.25, 0.1, 0.25, 1) | 250 ms, accelerate-decelerate | 430 ms, cubic (0.25, 0.1, 0.25, 1) |
/// | [travel] | 17 | 15 | 13 |
/// | [bump] | 0.10, every replace | none | 0.10, a rise only |
/// | [upOnly] | no: a rise comes from below, a fall from above | yes | no |
/// | [firstHalf] | yes | no | yes |
/// | [clip] | no | no | yes |
/// | [skipBeyond] | none | none | 99 |
/// | [rebindQuiet] | 100 ms | none | none |
/// | [appearOnMount] | no | no | yes |
///
/// [reactionChip] is [sideControl] that shows its first count at once.
@immutable
final class ChromeCounterMotion {
  /// A motion of the given timing and rules.
  const ChromeCounterMotion({
    required this.appear,
    required this.disappear,
    required this.replace,
    required this.travel,
    this.bump = 0,
    this.bumpOnRiseOnly = false,
    this.upOnly = false,
    this.firstHalf = true,
    this.clip = false,
    this.skipBeyond,
    this.rebindQuiet = Duration.zero,
    this.appearOnMount = false,
  });

  /// The unread count at a chat list row's end.
  static const ChromeCounterMotion dialogRow = ChromeCounterMotion(
    appear: MotionSpec(Duration(milliseconds: 220), OvershootCurve()),
    disappear: MotionSpec(Duration(milliseconds: 150), _standard),
    replace: MotionSpec(Duration(milliseconds: 430), _standard),
    travel: 17,
    bump: 0.1,
    rebindQuiet: Duration(milliseconds: 100),
  );

  /// The counter after a folder tab's title.
  static const ChromeCounterMotion tab = ChromeCounterMotion(
    appear: MotionSpec(Duration(milliseconds: 250), accelerateDecelerate),
    disappear: MotionSpec(Duration(milliseconds: 250), accelerateDecelerate),
    replace: MotionSpec(Duration(milliseconds: 250), accelerateDecelerate),
    travel: 15,
    upOnly: true,
    firstHalf: false,
  );

  /// The count over a side control of the chat (the page-down button's
  /// unread messages, the mentions'): the replace's digits clipped to the
  /// pill, a jump of more than 99 shown at once.
  static const ChromeCounterMotion sideControl = ChromeCounterMotion(
    appear: MotionSpec(Duration(milliseconds: 220), OvershootCurve()),
    disappear: MotionSpec(Duration(milliseconds: 150), _standard),
    replace: MotionSpec(Duration(milliseconds: 430), _standard),
    travel: 13,
    bump: 0.1,
    bumpOnRiseOnly: true,
    clip: true,
    skipBeyond: 99,
    appearOnMount: true,
  );

  /// The count of a reaction chip under a message: the chip scales in with
  /// it, so the count itself is there from the start.
  static const ChromeCounterMotion reactionChip = ChromeCounterMotion(
    appear: MotionSpec(Duration(milliseconds: 220), OvershootCurve()),
    disappear: MotionSpec(Duration(milliseconds: 150), _standard),
    replace: MotionSpec(Duration(milliseconds: 430), _standard),
    travel: 13,
    bump: 0.1,
    bumpOnRiseOnly: true,
    clip: true,
    skipBeyond: 99,
  );

  static const Curve _standard = Cubic(0.25, 0.1, 0.25, 1);

  /// Accelerating, then decelerating: `0.5 - cos(πt) / 2`.
  static const Curve accelerateDecelerate = _AccelerateDecelerate();

  /// The curve the bump rises by, to the replace's middle.
  static const Curve bumpOut = Cubic(0, 0, 0.58, 1);

  /// The curve the bump falls back by, from the middle.
  static const Curve bumpIn = Cubic(0.42, 0, 1, 1);

  /// A counter showing: the pill scales in from nothing. The curve may pass
  /// 1 (an overshoot), and the scale with it.
  final MotionSpec appear;

  /// A counter going: the pill scales out to nothing.
  final MotionSpec disappear;

  /// A number changing to another.
  final MotionSpec replace;

  /// How far a changed digit travels as it rolls in or out.
  final double travel;

  /// How much the pill grows at the replace's middle (0.1 is a tenth);
  /// 0 for none.
  final double bump;

  /// Whether only a rise bumps.
  final bool bumpOnRiseOnly;

  /// Whether every change rolls up (the new from below), whatever its
  /// sign; otherwise a fall rolls down.
  final bool upOnly;

  /// Whether the width, the digits and their fade all happen in the
  /// replace's first half (the second half is the bump's settle); otherwise
  /// over the whole of it.
  final bool firstHalf;

  /// Whether the rolling digits are cut at the pill's edge.
  final bool clip;

  /// A change of more than this many shows at once; null to always roll.
  final int? skipBeyond;

  /// How long after the counter is built for a subject (its first build, or
  /// a new subject) a change shows at once: a recycled row filling in.
  final Duration rebindQuiet;

  /// Whether a counter built with a number scales it in; otherwise it shows
  /// at once.
  final bool appearOnMount;

  /// The replace's progress of its width, digits and fade at the eased
  /// [progress]: twice as fast within the first half when [firstHalf].
  double changeOf(double progress) =>
      firstHalf ? math.min(1, progress * 2) : progress;

  /// The pill's scale for the replace at the eased [progress]: 1 plus the
  /// [bump], rising to the middle and falling back; 1 without a bump or for
  /// a fall when [bumpOnRiseOnly].
  double bumpAt(double progress, {required bool rise}) {
    if (bump == 0 || (bumpOnRiseOnly && !rise)) return 1;
    return progress <= 0.5
        ? 1 + bump * bumpOut.transform((progress * 2).clamp(0, 1))
        : 1 + bump * bumpIn.transform((1 - (progress - 0.5) * 2).clamp(0, 1));
  }

  @override
  bool operator ==(Object other) =>
      other is ChromeCounterMotion &&
      other.appear == appear &&
      other.disappear == disappear &&
      other.replace == replace &&
      other.travel == travel &&
      other.bump == bump &&
      other.bumpOnRiseOnly == bumpOnRiseOnly &&
      other.upOnly == upOnly &&
      other.firstHalf == firstHalf &&
      other.clip == clip &&
      other.skipBeyond == skipBeyond &&
      other.rebindQuiet == rebindQuiet &&
      other.appearOnMount == appearOnMount;

  @override
  int get hashCode => Object.hash(
    appear,
    disappear,
    replace,
    travel,
    bump,
    bumpOnRiseOnly,
    upOnly,
    firstHalf,
    clip,
    skipBeyond,
    rebindQuiet,
    appearOnMount,
  );
}

final class _AccelerateDecelerate extends Curve {
  const _AccelerateDecelerate();

  @override
  double transformInternal(double t) => 0.5 - math.cos(math.pi * t) / 2;
}
