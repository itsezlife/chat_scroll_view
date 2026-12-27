import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A round video's row picture with a soft hole opening from its middle.
class ViewOnceRoundCover extends StatelessWidget {
  /// The [child] with a [hole], a share of the circle's width, [left] of it
  /// still showing in there.
  const ViewOnceRoundCover({
    required this.hole,
    required this.left,
    required this.child,
    super.key,
  });

  // The share of the hole that is clear; the rest is its soft edge.
  static const double _clear = 0.8;

  /// How far from the middle a [hole] reaches with its soft edge, a share of
  /// the circle's width.
  static double reachOf(double hole) => hole / 2 / _clear;

  /// How wide the clear part is, 0 to 1.
  final double hole;

  /// How opaque the picture still is in the hole, 0 to 1.
  final double left;

  /// The picture.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final inside = Color.from(alpha: left, red: 0, green: 0, blue: 0);
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => RadialGradient(
        radius: math.max(reachOf(hole), 0.001),
        colors: [inside, inside, const Color(0xFF000000)],
        stops: const [0, _clear, 1],
      ).createShader(bounds),
      child: child,
    );
  }
}
