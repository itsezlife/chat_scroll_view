import 'dart:ui' show lerpDouble;

import 'package:chat_ui/src/view_once/skin/view_once_style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// Where a view-once message is in the chat: what the surface takes it from
/// and gives it back to. Both are in the window's coordinates.
@immutable
final class ViewOnceAnchor {
  /// A message at [rect], of whose chat [viewport] shows.
  const ViewOnceAnchor({required this.rect, required this.viewport});

  /// The anchor of the message drawn by [message], in the chat drawn by
  /// [chat]; null once either is gone or the message is off the screen.
  ///
  /// [part] is what of the message goes to the surface, in its coordinates:
  /// what else its bubble holds (the sender's name, a caption) stays in the
  /// row. Without it the whole message goes.
  static ViewOnceAnchor? between(
    RenderObject? message,
    RenderObject? chat, {
    Rect? part,
  }) {
    if (message is! RenderBox || !message.attached || !message.hasSize) {
      return null;
    }
    if (chat is! RenderBox || !chat.attached || !chat.hasSize) return null;
    final rect = MatrixUtils.transformRect(
      message.getTransformTo(null),
      part ?? Offset.zero & message.size,
    );
    final viewport = chat.localToGlobal(Offset.zero) & chat.size;
    if (!rect.overlaps(viewport)) return null;
    return ViewOnceAnchor(rect: rect, viewport: viewport);
  }

  /// The voice message, with the bubble's inset around it, or the round
  /// video's circle: exactly what flies.
  final Rect rect;

  /// What of the window the chat's rows show in.
  final Rect viewport;

  @override
  bool operator ==(Object other) =>
      other is ViewOnceAnchor &&
      other.rect == rect &&
      other.viewport == viewport;

  @override
  int get hashCode => Object.hash(rect, viewport);

  @override
  String toString() => 'ViewOnceAnchor($rect in $viewport)';
}

/// Where the message is as the surface comes or goes: a pure function of how
/// far it has come.
@immutable
final class ViewOnceFrame {
  const ViewOnceFrame._({required this.message, required this.clip});

  /// The frame [open] of the way (0 at the row, 1 there) in [window],
  /// whose edges the system's [bars] cover.
  factory ViewOnceFrame.at(
    double open, {
    required ViewOnceAnchor anchor,
    required Size window,
    required ViewOnceStyle style,
    required bool isRound,
    EdgeInsets bars = EdgeInsets.zero,
  }) {
    final ViewOnceAnchor(:rect, :viewport) = anchor;
    final ViewOnceStyle(:place, :round) = style;
    final centre = window.center(Offset.zero);
    final middle = place.isBetweenBars
        ? centre.translate(0, (bars.top - bars.bottom) / 2)
        : centre;
    final Rect there;
    if (isRound) {
      final size = round.size?.diameterIn(window) ?? rect.shortestSide;
      there = Rect.fromCenter(center: middle, width: size, height: size);
    } else {
      final held = rect.center.dy.clamp(
        window.height * place.band,
        window.height * (1 - place.band),
      );
      there = Rect.fromCenter(
        center: Offset(
          place.isCentred ? middle.dx : rect.center.dx,
          middle.dy + (held - centre.dy) * place.pull,
        ),
        width: rect.width,
        height: rect.height,
      );
    }
    return ViewOnceFrame._(
      message: Rect.lerp(rect, there, open)!,
      // Only the chat's edges above and under the row hide it.
      clip: Rect.fromLTRB(
        0,
        lerpDouble(viewport.top, 0, open)!,
        window.width,
        lerpDouble(viewport.bottom, window.height, open)!,
      ),
    );
  }

  /// Where the message is.
  final Rect message;

  /// What of it shows: a row half under the header comes out from under it.
  final Rect clip;
}

/// What of a round video's row still lies over the moving picture as the
/// surface comes or goes: a pure function of how far it has come. At the row
/// it is all of the row, so that the two hand over unseen.
///
/// | Part | At the row | There |
/// | --- | --- | --- |
/// | [still] | whole | gone, with the way |
/// | [hole] | none | as wide as the circle, with the ring |
/// | [veil] | whole | where it opens, whole around the hole; else gone |
/// | [control] | whole | gone, with the way |
@immutable
final class ViewOnceRoundFrame {
  const ViewOnceRoundFrame._({
    required this.still,
    required this.hole,
    required this.veil,
    required this.control,
  });

  /// The frame [open] of the way, the ring [ring] of its own, of a veil that
  /// [opens] from its middle or fades.
  factory ViewOnceRoundFrame.at(
    double open,
    double ring, {
    required bool opens,
  }) {
    final left = 1 - open.clamp(0.0, 1.0);
    return ViewOnceRoundFrame._(
      still: opens ? left : 1,
      hole: opens ? ring.clamp(0.0, 1.0) : 0,
      veil: opens ? 1 : left,
      control: left,
    );
  }

  /// Nothing of the row: a round video that does not come from it.
  static const ViewOnceRoundFrame there = ViewOnceRoundFrame._(
    still: 1,
    hole: 1,
    veil: 0,
    control: 0,
  );

  /// How opaque the still picture is.
  final double still;

  /// How wide the hole in the veil is, a share of the circle.
  final double hole;

  /// How opaque the veil is around it.
  final double veil;

  /// How opaque what stands in the circle's middle is.
  final double control;

  /// Whether anything of the veil is left.
  bool get isVeiled => hole < 1 && veil > 0;
}

/// How far the parts that drain have turned into their draining form.
abstract final class ViewOnceDrain {
  /// At [open] of the way, coming or going [back].
  static double at(double open, ViewOnceMotion motion, {required bool back}) =>
      (back ? motion.drainBack : motion.drainOpen).transform(
        (open * motion.drainHaste).clamp(0.0, 1.0),
      );
}
