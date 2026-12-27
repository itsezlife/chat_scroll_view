import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';

/// A playback clock as what moves the particles of hidden pictures.
@immutable
final class AttachSpoilerClock implements MediaSpoilerClock {
  /// Moves them by [clock].
  const AttachSpoilerClock(this.clock);

  /// The clock.
  final PlaybackClock clock;

  @override
  Duration get now => clock.now;

  @override
  VoidCallback follow(
    ValueChanged<Duration> onTick, {
    required Duration frameInterval,
  }) => clock.follow(onTick, frameInterval: frameInterval).cancel;

  @override
  bool operator ==(Object other) =>
      other is AttachSpoilerClock && identical(other.clock, clock);

  @override
  int get hashCode => identityHashCode(clock);
}
