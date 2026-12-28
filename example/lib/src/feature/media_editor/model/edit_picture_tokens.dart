import 'dart:ui' show Color;

import 'package:chrome_foundation/chrome_foundation.dart' show MediaSpoilerLook;

/// How the small picture of an edited message is drawn on the composer's bar.
abstract final class EditPictureTokens {
  /// The blur and the dust of a hidden picture this small.
  static const MediaSpoilerLook spoiler = MediaSpoilerLook(
    blurSigma: 4,
    areaPerParticle: 8,
    minParticleRadius: 0.5,
    maxParticleRadius: 0.8,
    speed: 6,
    particleColor: Color(0xB3FFFFFF),
  );
}
