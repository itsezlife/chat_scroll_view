import 'dart:math' as math;

import 'package:content_model/content_model.dart' show Waveform;
import 'package:flutter/foundation.dart';

/// How loud the sound that plays is now, as the level behind a play control
/// reads it.
@immutable
final class MediaPlaybackLevel {
  /// A level of [loudness], its spectrum in [bands] where the player has one.
  const MediaPlaybackLevel(this.loudness, {this.bands = const []});

  /// The level [waveform] has at [fraction] of its length, against its own
  /// loudest peak: what stands in where the player tells none.
  factory MediaPlaybackLevel.ofWaveform(Waveform waveform, double fraction) {
    final peaks = waveform.peaks;
    final loudest = peaks.fold(0, math.max);
    if (loudest == 0) return silent;
    final at = (fraction.clamp(0.0, 1.0) * peaks.length).floor();
    var near = 0;
    for (var index = at - 1; index <= at + 1; index++) {
      if (index >= 0 && index < peaks.length) {
        near = math.max(near, peaks[index]);
      }
    }
    return MediaPlaybackLevel(math.sqrt(near / loudest));
  }

  /// Silence.
  static const MediaPlaybackLevel silent = MediaPlaybackLevel(0);

  /// The whole of it, 0 to 1.
  final double loudness;

  /// The strength of each band from low to high, 0 to 1. A look that shapes
  /// itself by six bands takes [loudness] for those not given.
  final List<double> bands;

  /// The strength of band [index].
  double band(int index) => index < bands.length ? bands[index] : loudness;

  @override
  bool operator ==(Object other) =>
      other is MediaPlaybackLevel &&
      other.loudness == loudness &&
      listEquals(other.bands, bands);

  @override
  int get hashCode => Object.hash(loudness, Object.hashAll(bands));

  @override
  String toString() => 'MediaPlaybackLevel($loudness, $bands)';
}
