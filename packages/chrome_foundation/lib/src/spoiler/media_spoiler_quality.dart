import 'package:chrome_foundation/src/motion/spoiler_particle_motion.dart';
import 'package:flutter/foundation.dart';

/// How much hiding a picture may cost: a budget over what its look asks for.
///
/// The cover looks the same standing still at any of them, but for the number
/// of its particles. A host that knows the device gives its class:
///
/// | | Particles of a cover, at most | Share of the look's | Moves |
/// | --- | --- | --- | --- |
/// | [MediaSpoilerQuality.high] | 900 | all | 60 times a second |
/// | [MediaSpoilerQuality.average] | 600 | all | 30 times a second |
/// | [MediaSpoilerQuality.low] | 300 | half | 30 times a second |
@immutable
final class MediaSpoilerQuality {
  /// A budget of the given limits.
  const MediaSpoilerQuality({
    required this.maxParticles,
    required this.frameInterval,
    this.density = 1,
  }) : assert(maxParticles > 0, 'A cover has particles.'),
       assert(density > 0 && density <= 1, 'A share is within 0..1.');

  /// For a fast device, and the default.
  const MediaSpoilerQuality.high()
    : this(
        maxParticles: 900,
        frameInterval: SpoilerParticleMotion.sixtyPerSecond,
      );

  /// For a device of the middle.
  const MediaSpoilerQuality.average()
    : this(
        maxParticles: 600,
        frameInterval: SpoilerParticleMotion.thirtyPerSecond,
      );

  /// For a slow device.
  const MediaSpoilerQuality.low()
    : this(
        maxParticles: 300,
        frameInterval: SpoilerParticleMotion.thirtyPerSecond,
        density: 0.5,
      );

  /// The most particles one cover draws, however large it is.
  final int maxParticles;

  /// The shortest time between two moves of the particles.
  final Duration frameInterval;

  /// The share of the look's particles that is drawn.
  final double density;

  @override
  bool operator ==(Object other) =>
      other is MediaSpoilerQuality &&
      other.maxParticles == maxParticles &&
      other.frameInterval == frameInterval &&
      other.density == density;

  @override
  int get hashCode => Object.hash(maxParticles, frameInterval, density);
}
