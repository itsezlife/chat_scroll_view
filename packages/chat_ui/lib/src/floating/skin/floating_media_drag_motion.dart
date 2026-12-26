import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart' show MotionSpec;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/physics.dart';

/// How see-through a floating picture gets past the window's edges. A host
/// with a rule of its own writes another.
abstract interface class FloatingMediaFade {
  /// The opacity of the float at [box] in a [window].
  double opacityOf(Rect box, Size window);
}

/// It stays as it is.
@immutable
final class FloatingMediaFade$None implements FloatingMediaFade {
  /// No fade.
  const FloatingMediaFade$None();

  @override
  double opacityOf(Rect box, Size window) => 1;
}

/// It fades past the left and right edges, down to [least] with [reach] of
/// its width out.
@immutable
final class FloatingMediaFade$Sides implements FloatingMediaFade {
  /// See the fields.
  const FloatingMediaFade$Sides({this.least = .5, this.reach = .5});

  /// The lowest opacity.
  final double least;

  /// The share of its width out at which it has that.
  final double reach;

  @override
  double opacityOf(Rect box, Size window) {
    final out = math.max(-box.left, box.right - window.width) / box.width;
    return 1 - (out / reach).clamp(0, 1) * (1 - least);
  }
}

/// It is as opaque as the share of it that is inside, by its worst edge.
@immutable
final class FloatingMediaFade$Inside implements FloatingMediaFade {
  /// Fades past any edge.
  const FloatingMediaFade$Inside();

  @override
  double opacityOf(Rect box, Size window) {
    final out = [
      -box.left / box.width,
      -box.top / box.height,
      (box.right - window.width) / box.width,
      (box.bottom - window.height) / box.height,
    ].reduce(math.max);
    return 1 - out.clamp(0, 1).toDouble();
  }
}

/// How a floating picture gets from where the finger left it to where it
/// rests. A host with a motion of its own writes another.
abstract interface class FloatingMediaSettle {
  /// Where it is [time] after the finger let go of it at [from] with
  /// [velocity], on its way to [to]; null once it is there.
  Offset? at(Duration time, Offset from, Offset to, Offset velocity);
}

/// On a spring, with the finger's speed.
@immutable
final class FloatingMediaSettle$Spring implements FloatingMediaSettle {
  /// See the fields.
  const FloatingMediaSettle$Spring({this.stiffness = 650, this.damping = .75});

  /// The spring's stiffness, for a mass of 1.
  final double stiffness;

  /// Its damping ratio: 1 does not swing.
  final double damping;

  @override
  Offset? at(Duration time, Offset from, Offset to, Offset velocity) {
    final spring = SpringDescription.withDampingRatio(
      mass: 1,
      stiffness: stiffness,
      ratio: damping,
    );
    final x = SpringSimulation(
      spring,
      from.dx,
      to.dx,
      velocity.dx,
      tolerance: _still,
    );
    final y = SpringSimulation(
      spring,
      from.dy,
      to.dy,
      velocity.dy,
      tolerance: _still,
    );
    final seconds = time.inMicroseconds / Duration.microsecondsPerSecond;
    return x.isDone(seconds) && y.isDone(seconds)
        ? null
        : Offset(x.x(seconds), y.x(seconds));
  }

  // A tenth of a pixel is not seen.
  static const Tolerance _still = Tolerance(distance: .1, velocity: 5);
}

/// In a set time, whatever the finger's speed.
@immutable
final class FloatingMediaSettle$Timed implements FloatingMediaSettle {
  /// By [spec].
  const FloatingMediaSettle$Timed(this.spec);

  /// Its time and curve.
  final MotionSpec spec;

  @override
  Offset? at(Duration time, Offset from, Offset to, Offset velocity) =>
      time >= spec.duration
      ? null
      : Offset.lerp(
          from,
          to,
          spec.curve.transform(
            time.inMicroseconds / spec.duration.inMicroseconds,
          ),
        );
}

/// How a floating picture that was thrown out leaves the window.
@immutable
final class FloatingMediaThrow {
  /// See the fields.
  const FloatingMediaThrow({
    required this.spec,
    this.past = 0,
    this.fades = false,
    this.fromRest = false,
  });

  /// Its time and curve.
  final MotionSpec spec;

  /// How far past the edge it ends.
  final double past;

  /// Whether it fades out on the way.
  final bool fades;

  /// Whether it leaves at the height of its place at rest, not of the
  /// finger.
  final bool fromRest;

  /// Where [box] ends in a [window], past [edge]; [rest] is where it would
  /// rest.
  Offset endOf(Rect box, AxisDirection edge, Size window, Offset rest) {
    final Offset(:dx, :dy) = fromRest ? rest : box.topLeft;
    return switch (edge) {
      AxisDirection.left => Offset(-box.width - past, dy),
      AxisDirection.right => Offset(window.width + past, dy),
      AxisDirection.up => Offset(dx, -box.height - past),
      AxisDirection.down => Offset(dx, window.height + past),
    };
  }
}
