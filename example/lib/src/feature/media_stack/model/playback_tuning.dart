import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AlwaysStoppedAnimation;
import 'package:mpx_video_decoder/mpx_video_decoder.dart'
    show VideoFrameScheduler;

/// The values playback and the surfaces over it run with, each live: what
/// reads one follows it.
///
/// A shipped build runs on [standard], whose values never change. A tuning
/// that changes them while the app runs compares two ways of drawing in one
/// build.
abstract interface class PlaybackTuning {
  /// The values the app ships with.
  static const PlaybackTuning standard = PlaybackTuning$Standard();

  /// The video clips served per tick, the rest time-sliced
  /// ([VideoFrameScheduler.maxAdvancing]).
  ValueListenable<int> get videoCap;

  /// Whether playing assets may take platform textures (ADR 043) in a build
  /// that has a texture host; off, they keep page slots.
  ValueListenable<bool> get textures;

  /// Whether the app's glass captures its source; off, every glass paints
  /// flat.
  ValueListenable<bool> get glass;

  /// Whether the app's glass refracts at its rim instead of the frosted
  /// look.
  ValueListenable<bool> get refraction;

  /// Whether the attach sheet's glass samples the sheet; off, it filters the
  /// scene behind it. Read as each sheet opens.
  ValueListenable<bool> get sheetSamplesGlass;

  /// Whether a content preview's menu blurs the window under it. Read as
  /// each preview opens.
  ValueListenable<bool> get previewBlur;

  /// Whether message bodies show as the plain text of their markdown; null
  /// where that never changes, so that no row listens as it scrolls.
  ValueListenable<bool>? get plainText;
}

/// The values the app ships with, which never change.
final class PlaybackTuning$Standard implements PlaybackTuning {
  /// The shipped values.
  const PlaybackTuning$Standard();

  // An always stopped animation is a constant listenable that keeps no
  // listener.
  static const ValueListenable<bool> _on = AlwaysStoppedAnimation(true);
  static const ValueListenable<bool> _off = AlwaysStoppedAnimation(false);

  @override
  ValueListenable<int> get videoCap =>
      const AlwaysStoppedAnimation(VideoFrameScheduler.defaultMaxAdvancing);

  @override
  ValueListenable<bool> get textures => _on;

  @override
  ValueListenable<bool> get glass => _on;

  @override
  ValueListenable<bool> get refraction => _off;

  @override
  ValueListenable<bool> get sheetSamplesGlass => _on;

  @override
  ValueListenable<bool> get previewBlur => _on;

  @override
  ValueListenable<bool>? get plainText => null;
}
