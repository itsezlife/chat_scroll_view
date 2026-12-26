import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Where a floating picture is at one moment, against its place at rest.
@immutable
final class FloatingMediaFrame {
  /// [shift] away, [scale]d around its middle, at [opacity].
  const FloatingMediaFrame({
    this.shift = Offset.zero,
    this.scale = 1,
    this.opacity = 1,
  });

  /// How far its middle is from where it rests.
  final Offset shift;

  /// Its size against that at rest.
  final double scale;

  /// Its opacity.
  final double opacity;

  @override
  bool operator ==(Object other) =>
      other is FloatingMediaFrame &&
      other.shift == shift &&
      other.scale == scale &&
      other.opacity == opacity;

  @override
  int get hashCode => Object.hash(shift, scale, opacity);

  @override
  String toString() => 'FloatingMediaFrame($shift, $scale, $opacity)';
}

/// What a passage is between: the float's place and what is around it.
@immutable
final class FloatingMediaScene {
  /// A float that rests at [box] in [window].
  const FloatingMediaScene({
    required this.box,
    required this.window,
    this.room = 0,
    this.row,
  });

  /// Its whole box at rest.
  final Rect box;

  /// The window's size.
  final Size window;

  /// The space in [box] around the picture.
  final double room;

  /// Where the row had the picture last; null when no row did.
  final Rect? row;
}

/// How a floating picture comes in and goes. A host with a motion of its own
/// writes another.
abstract interface class FloatingMediaPassage {
  /// The float [presence] of the way in: 0 is away, 1 is at rest.
  FloatingMediaFrame frameAt(double presence, FloatingMediaScene scene);
}

/// It grows in its place, and fades in.
@immutable
final class FloatingMediaPassage$Grow implements FloatingMediaPassage {
  /// From [from] of its size.
  const FloatingMediaPassage$Grow({this.from = .1});

  /// The size it starts at.
  final double from;

  @override
  FloatingMediaFrame frameAt(double presence, FloatingMediaScene scene) =>
      FloatingMediaFrame(
        scale: from + (1 - from) * presence,
        opacity: presence.clamp(0, 1).toDouble(),
      );
}

/// It slides in from past the nearest edge of the window.
@immutable
final class FloatingMediaPassage$Slide implements FloatingMediaPassage {
  /// See the fields.
  const FloatingMediaPassage$Slide({
    this.sidesOnly = true,
    this.past = 0,
    this.fades = false,
  });

  /// Whether it comes by the left and right edges only.
  final bool sidesOnly;

  /// How far past the edge it starts.
  final double past;

  /// Whether it fades in, with the square of the way.
  final bool fades;

  @override
  FloatingMediaFrame frameAt(double presence, FloatingMediaScene scene) {
    final FloatingMediaScene(:box, :window) = scene;
    final ways = {
      Offset(-box.right - past, 0),
      Offset(window.width + past - box.left, 0),
      if (!sidesOnly) ...{
        Offset(0, -box.bottom - past),
        Offset(0, window.height + past - box.top),
      },
    };
    final away = ways.reduce((a, b) => b.distance < a.distance ? b : a);
    return FloatingMediaFrame(
      shift: away * (1 - presence),
      opacity: fades ? (presence * presence).clamp(0, 1).toDouble() : 1,
    );
  }
}

/// It flies between its place and the row's picture, one picture for the eye.
@immutable
final class FloatingMediaPassage$Flight implements FloatingMediaPassage {
  /// A flight; [otherwise] is the passage when no row had the picture.
  const FloatingMediaPassage$Flight({
    this.otherwise = const FloatingMediaPassage$Grow(),
  });

  /// The passage without a row.
  final FloatingMediaPassage otherwise;

  @override
  FloatingMediaFrame frameAt(double presence, FloatingMediaScene scene) {
    final row = scene.row;
    if (row == null) return otherwise.frameAt(presence, scene);
    final picture = scene.box.deflate(scene.room);
    final away = 1 - presence;
    return FloatingMediaFrame(
      shift: (row.center - picture.center) * away,
      scale: 1 + (row.width / picture.width - 1) * away,
    );
  }
}
