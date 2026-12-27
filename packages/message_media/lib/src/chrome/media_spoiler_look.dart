import 'package:flutter/widgets.dart';
import 'package:message_media/src/policy/message_media_policy.dart';

/// How a spoiler's cover looks: the blur of its copy and the particles
/// drifting over it.
@immutable
final class MediaSpoilerLook {
  /// A look of the given blur and particles.
  const MediaSpoilerLook({
    required this.blurSigma,
    required this.areaPerParticle,
    required this.minParticleRadius,
    required this.maxParticleRadius,
    required this.speed,
    this.dim = const Color(0x00000000),
    this.particleColor = const Color(0xFFFFFFFF),
  });

  /// A strong blur under dense, fine, slowly drifting particles.
  const MediaSpoilerLook.android()
    : this(
        blurSigma: 24,
        areaPerParticle: 60,
        minParticleRadius: 0.5,
        maxParticleRadius: 1.3,
        speed: 6,
      );

  /// A dust of very fine particles.
  const MediaSpoilerLook.ios()
    : this(
        blurSigma: 24,
        areaPerParticle: 35,
        minParticleRadius: 0.4,
        maxParticleRadius: 1,
        speed: 8,
      );

  /// A blurred, slightly dimmed picture under sparse dots.
  const MediaSpoilerLook.desktop()
    : this(
        blurSigma: 20,
        areaPerParticle: 90,
        minParticleRadius: 0.6,
        maxParticleRadius: 1.4,
        speed: 5,
        dim: const Color(0x26000000),
      );

  /// The look of [family].
  factory MediaSpoilerLook.of(MessageMediaPlatform family) => switch (family) {
    MessageMediaPlatform.android => const MediaSpoilerLook.android(),
    MessageMediaPlatform.ios => const MediaSpoilerLook.ios(),
    MessageMediaPlatform.desktop => const MediaSpoilerLook.desktop(),
  };

  /// The blur of the picture's copy, in logical pixels.
  final double blurSigma;

  /// The cover's area per particle; the particle count follows the cell's
  /// size.
  final double areaPerParticle;

  /// The smallest particle's radius.
  final double minParticleRadius;

  /// The largest particle's radius.
  final double maxParticleRadius;

  /// How fast particles drift, in logical pixels a second.
  final double speed;

  /// A fill over the blurred copy, under the particles.
  final Color dim;

  /// The particles' colour.
  final Color particleColor;

  @override
  bool operator ==(Object other) =>
      other is MediaSpoilerLook &&
      other.blurSigma == blurSigma &&
      other.areaPerParticle == areaPerParticle &&
      other.minParticleRadius == minParticleRadius &&
      other.maxParticleRadius == maxParticleRadius &&
      other.speed == speed &&
      other.dim == dim &&
      other.particleColor == particleColor;

  @override
  int get hashCode => Object.hash(
    blurSigma,
    areaPerParticle,
    minParticleRadius,
    maxParticleRadius,
    speed,
    dim,
    particleColor,
  );
}
