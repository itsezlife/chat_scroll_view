import 'package:flutter/foundation.dart';
import 'package:message_media/src/policy/row/media_round_row_policy.dart';

/// How much of the mark of a wait for bytes shows on a playing round video.
///
/// A value: [advance] gives the next one, by the `MediaRowBuffering` of the
/// row's policy. The first wait of a play may go unshown for longer than a
/// later one.
@immutable
final class MediaRoundWait {
  const MediaRoundWait._({
    required this.opacity,
    required this.waited,
    required this.wasShown,
  });

  /// No wait yet.
  static const MediaRoundWait none = MediaRoundWait._(
    opacity: 0,
    waited: Duration.zero,
    wasShown: false,
  );

  /// The mark's opacity.
  final double opacity;

  /// How long this wait has lasted.
  final Duration waited;

  /// Whether one was shown since the item came to its slot.
  final bool wasShown;

  /// The wait [dt] later.
  MediaRoundWait advance(
    Duration dt, {
    required MediaRowBuffering buffering,
    required bool isActive,
    required bool isWaiting,
  }) {
    if (!isActive) return none;
    double by(Duration time) =>
        time == Duration.zero ? 1 : dt.inMicroseconds / time.inMicroseconds;
    if (!isWaiting) {
      return MediaRoundWait._(
        opacity: (opacity - by(buffering.fadeOut)).clamp(0.0, 1.0),
        waited: Duration.zero,
        wasShown: wasShown,
      );
    }
    final waited = this.waited + dt;
    // The limit is the one this wait began under.
    final shows =
        opacity > 0 || waited >= (wasShown ? buffering.later : buffering.first);
    return MediaRoundWait._(
      opacity: shows ? (opacity + by(buffering.fadeIn)).clamp(0.0, 1.0) : 0,
      waited: waited,
      wasShown: wasShown || shows,
    );
  }

  /// Whether a further step would change nothing.
  bool isSettled({required bool isWaiting}) => opacity == (isWaiting ? 1 : 0);

  @override
  bool operator ==(Object other) =>
      other is MediaRoundWait &&
      other.opacity == opacity &&
      other.waited == waited &&
      other.wasShown == wasShown;

  @override
  int get hashCode => Object.hash(opacity, waited, wasShown);
}
