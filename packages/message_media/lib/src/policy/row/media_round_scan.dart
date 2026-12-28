import 'package:flutter/foundation.dart';

/// How fast a held side of a playing round runs it, from one moment of the
/// hold on.
@immutable
final class MediaScanStep {
  /// From [after] on: forward at [rate] times the speed, or moved [jump]
  /// times the time that goes by.
  const MediaScanStep({
    required this.after,
    required this.rate,
    required this.jump,
  });

  /// How long the hold has lasted when it begins.
  final Duration after;

  /// How much faster the item plays while it runs forward with its sound.
  final double rate;

  /// How far a second of the hold moves the position otherwise, and what the
  /// seconds on the picture count.
  final double jump;
}

/// Hold to scan: a side of a playing round video held runs it back (the left
/// one) or forward (the right one), faster the longer it is held.
///
/// Forward an item that plays goes on with its sound, only faster. Back, and
/// on a paused item, the position is moved in jumps.
@immutable
final class MediaRoundScan {
  /// A scan of the given values.
  const MediaRoundScan({
    this.side = .25,
    this.steps = const [
      MediaScanStep(after: Duration.zero, rate: 4, jump: 3),
      MediaScanStep(after: Duration(seconds: 2), rate: 7, jump: 6),
      MediaScanStep(after: Duration(seconds: 4), rate: 13, jump: 12),
    ],
    this.interval = const Duration(milliseconds: 350),
  });

  /// How wide each side is, as a share of the picture.
  final double side;

  /// The steps, the first from the start of the hold.
  final List<MediaScanStep> steps;

  /// The least time between two jumps.
  final Duration interval;

  /// Which side [x] of a picture [width] wide is on: true for the forward
  /// one, false for the other, null for the middle.
  bool? sideOf(double x, {required double width}) {
    if ((x - width / 2).abs() <= width * (.5 - side)) return null;
    return x > width / 2;
  }

  /// The step a hold that lasted [held] is at.
  MediaScanStep stepAt(Duration held) =>
      steps.lastWhere((step) => held >= step.after, orElse: () => steps.first);
}
