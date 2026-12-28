import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

/// How a radio mark becomes chosen.
enum SoundRadioFill {
  /// The ring closes to a disc, which then draws in to the dot. The colour
  /// changes in the second half.
  closing,

  /// The dot grows from the middle, the colour with it.
  growing,
}

/// A radio mark at a moment, in logical pixels around its centre.
@immutable
final class SoundRadioFrame extends Equatable {
  /// A frame of these values.
  const SoundRadioFrame({
    required this.ring,
    required this.disc,
    required this.hole,
    required this.tint,
  });

  /// The mark [progress] of the way to chosen, by [fill]: [size] across, its
  /// ring centred [inset] inside that, its dot [dot] across once chosen.
  factory SoundRadioFrame.at(
    double progress, {
    required SoundRadioFill fill,
    required double size,
    required double inset,
    required double dot,
  }) {
    final p = progress.clamp(0.0, 1.0);
    final outer = size / 2 - inset;
    switch (fill) {
      case SoundRadioFill.growing:
        return SoundRadioFrame(
          ring: outer,
          disc: dot / 2 * p,
          hole: 0,
          tint: p,
        );
      case SoundRadioFill.closing:
        // 0 at both ends, 1 where the disc is whole.
        final closed = p <= 0.5 ? p * 2 : 2 - p * 2;
        final ring = outer - closed;
        final whole = ring - 1;
        return p <= 0.5
            ? SoundRadioFrame(
                ring: ring,
                disc: whole,
                hole: whole * (1 - closed),
                tint: 0,
              )
            : SoundRadioFrame(
                ring: ring,
                disc: lerpDouble(dot / 2, whole, closed)!,
                hole: 0,
                tint: 1 - closed,
              );
    }
  }

  /// The radius the ring's stroke is centred on.
  final double ring;

  /// The radius of the disc in it, 0 for none.
  final double disc;

  /// The radius of the hole in the disc, 0 for none.
  final double hole;

  /// How much of the chosen colour, 0 to 1.
  final double tint;

  @override
  List<Object?> get props => [ring, disc, hole, tint];
}

/// The delete action under a row that is pulled aside, at a moment.
@immutable
final class SoundRevealFrame extends Equatable {
  /// A frame of these values.
  const SoundRevealFrame({
    required this.width,
    required this.opacity,
    required this.scale,
  });

  /// The action with the row pulled [pulled] aside: a pill [pill] wide, [edge]
  /// from both sides of what is bared.
  factory SoundRevealFrame.at(
    double pulled, {
    required double pill,
    required double edge,
  }) {
    final place = pill + edge * 2;
    final bared = math.min(pulled, place) - edge - pill;
    final x = ((bared + _overlap) / (_overlap + _overlap)).clamp(0.0, 1.0);
    final shown = 1 - math.pow(1 - x, _response).toDouble();
    return SoundRevealFrame(
      width: pill + math.max(0, pulled - place),
      opacity: shown,
      scale: _leastScale + (1 - _leastScale) * shown,
    );
  }

  // The pill starts to show this far before all of it is bared, and is whole
  // as far after.
  static const double _overlap = 10;
  static const double _response = 2.7;
  static const double _leastScale = 0.3;

  /// How wide the pill is: wider once the row is pulled past its place.
  final double width;

  /// How much of it shows.
  final double opacity;

  /// How large it is drawn.
  final double scale;

  @override
  List<Object?> get props => [width, opacity, scale];
}
