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

/// How far the parts that drain have turned into their draining form.
abstract final class ViewOnceDrain {
  /// At [open] of the way, coming or going [back].
  static double at(double open, ViewOnceMotion motion, {required bool back}) =>
      (back ? motion.drainBack : motion.drainOpen).transform(
        (open * motion.drainHaste).clamp(0.0, 1.0),
      );
}
