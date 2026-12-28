import 'dart:math' as math;

import 'package:chat_ui/src/floating/floating_media_layout.dart';
import 'package:chat_ui/src/floating/floating_media_place.dart';
import 'package:chat_ui/src/floating/floating_media_rest.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// What becomes of a floating picture the user lets go of.
@immutable
sealed class FloatingMediaLetGo {
  const FloatingMediaLetGo();

  /// It rests at [place].
  const factory FloatingMediaLetGo.rests(FloatingMediaPlace place) =
      FloatingMediaLetGo$Rests;

  /// It is thrown out past [edge].
  const factory FloatingMediaLetGo.goes(AxisDirection edge) =
      FloatingMediaLetGo$Goes;
}

/// See [FloatingMediaLetGo.rests].
final class FloatingMediaLetGo$Rests extends FloatingMediaLetGo {
  /// It rests at [place].
  const FloatingMediaLetGo$Rests(this.place);

  /// Where.
  final FloatingMediaPlace place;

  @override
  bool operator ==(Object other) =>
      other is FloatingMediaLetGo$Rests && other.place == place;

  @override
  int get hashCode => place.hashCode;

  @override
  String toString() => 'FloatingMediaLetGo.rests($place)';
}

/// See [FloatingMediaLetGo.goes].
final class FloatingMediaLetGo$Goes extends FloatingMediaLetGo {
  /// It is thrown out past [edge].
  const FloatingMediaLetGo$Goes(this.edge);

  /// The window's edge it leaves by.
  final AxisDirection edge;

  @override
  bool operator ==(Object other) =>
      other is FloatingMediaLetGo$Goes && other.edge == edge;

  @override
  int get hashCode => edge.hashCode;

  @override
  String toString() => 'FloatingMediaLetGo.goes($edge)';
}

/// The rule for letting go of a dragged picture. A host with a gesture of its
/// own writes another.
abstract interface class FloatingMediaRelease {
  /// What becomes of the picture left at [box] with the finger's [velocity]
  /// in logical pixels a second.
  FloatingMediaLetGo letGo(
    Rect box,
    Offset velocity,
    FloatingMediaLayout layout,
    FloatingMediaRest rest,
  );
}

/// Thrown out past the left or right edge; else it runs on with the finger's
/// speed and rests where that takes it.
@immutable
final class FloatingMediaRelease$Sides implements FloatingMediaRelease {
  /// See the fields.
  const FloatingMediaRelease$Sides({
    this.outShare = .25,
    this.outSpeed = 800,
    this.runOn = const Offset(1 / 7, 1 / 10),
  });

  /// The share of its width past an edge at which it leaves.
  final double outShare;

  /// The speed towards an edge it is already past at which it leaves.
  final double outSpeed;

  /// How many seconds of the finger's speed it runs on, on each axis.
  final Offset runOn;

  @override
  FloatingMediaLetGo letGo(
    Rect box,
    Offset velocity,
    FloatingMediaLayout layout,
    FloatingMediaRest rest,
  ) {
    final past = math.max(-box.left, box.right - layout.size.width);
    final isLeft = -box.left >= box.right - layout.size.width;
    final towards = isLeft ? -velocity.dx : velocity.dx;
    if (past > box.width * outShare || past > 0 && towards > outSpeed) {
      return FloatingMediaLetGo.goes(
        isLeft ? AxisDirection.left : AxisDirection.right,
      );
    }
    return FloatingMediaLetGo.rests(
      rest.nearestTo(
        box.translate(velocity.dx * runOn.dx, velocity.dy * runOn.dy),
        layout,
      ),
    );
  }
}

/// A fling goes to the corner its angle points at, and out of the window when
/// it points at none; without one it goes to the nearest corner.
@immutable
final class FloatingMediaRelease$Angle implements FloatingMediaRelease {
  /// See the fields.
  const FloatingMediaRelease$Angle({this.speed = 500, this.tolerance = 30});

  /// The speed from which it is a fling.
  final double speed;

  /// How many degrees off a corner's direction still count as it.
  final double tolerance;

  @override
  FloatingMediaLetGo letGo(
    Rect box,
    Offset velocity,
    FloatingMediaLayout layout,
    FloatingMediaRest rest,
  ) {
    final nearest = rest.nearestTo(box, layout);
    if (velocity.distance < speed || nearest is! FloatingMediaPlace$Corner) {
      return FloatingMediaLetGo.rests(nearest);
    }
    // The way as if it were in the top left corner, down and right positive.
    final along = nearest.isRight ? -velocity.dx : velocity.dx;
    final down = nearest.isBottom ? -velocity.dy : velocity.dy;
    final angle = math.atan2(down, along) * 180 / math.pi;
    final (crosses, falls) = switch (angle) {
      _ when angle > tolerance && angle < 90 - tolerance => (true, true),
      _ when angle > tolerance - 90 && angle <= tolerance => (true, false),
      _ when angle >= 90 - tolerance && angle < 180 - tolerance => (
        false,
        true,
      ),
      _ => (false, false),
    };
    if (!crosses && !falls) {
      return FloatingMediaLetGo.goes(
        nearest.isRight ? AxisDirection.right : AxisDirection.left,
      );
    }
    return FloatingMediaLetGo.rests(
      FloatingMediaPlace.corner(
        isRight: nearest.isRight != crosses,
        isBottom: nearest.isBottom != falls,
        area: nearest.area,
      ),
    );
  }
}

/// Thrown out by any edge it is mostly past; else the nearest place. Its speed
/// does not count.
@immutable
final class FloatingMediaRelease$Inside implements FloatingMediaRelease {
  /// See the fields.
  const FloatingMediaRelease$Inside({this.share = .5});

  /// It leaves with less than this share of it inside.
  final double share;

  @override
  FloatingMediaLetGo letGo(
    Rect box,
    Offset velocity,
    FloatingMediaLayout layout,
    FloatingMediaRest rest,
  ) {
    final past = {
      AxisDirection.left: -box.left / box.width,
      AxisDirection.up: -box.top / box.height,
      AxisDirection.right: (box.right - layout.size.width) / box.width,
      AxisDirection.down: (box.bottom - layout.size.height) / box.height,
    };
    final most = past.entries.reduce((a, b) => b.value > a.value ? b : a);
    return 1 - most.value < share
        ? FloatingMediaLetGo.goes(most.key)
        : FloatingMediaLetGo.rests(rest.nearestTo(box, layout));
  }
}
