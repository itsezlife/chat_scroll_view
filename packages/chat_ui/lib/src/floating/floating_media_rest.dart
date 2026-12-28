import 'dart:math' as math;

import 'package:chat_ui/src/floating/floating_media_layout.dart';
import 'package:chat_ui/src/floating/floating_media_place.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Where floating pictures may rest. A host with places of its own writes
/// another.
abstract interface class FloatingMediaRest {
  /// Where one comes the first time.
  FloatingMediaPlace firstPlace(Size box, FloatingMediaLayout layout);

  /// Where a [box] at [place] is in [layout]. It answers for a place of
  /// another rule and for one that no longer fits, too.
  Rect rectOf(FloatingMediaPlace place, Size box, FloatingMediaLayout layout);

  /// The place for a box left at [box].
  FloatingMediaPlace nearestTo(Rect box, FloatingMediaLayout layout);
}

/// The left and the right side of the window, at any height.
@immutable
final class FloatingMediaSides implements FloatingMediaRest {
  /// Sides [margin] away from the edges.
  const FloatingMediaSides({this.margin = 16, this.header = 56});

  /// The space to every edge of the safe area.
  final double margin;

  /// How much of the top a header takes, for the first place only.
  final double header;

  @override
  FloatingMediaPlace firstPlace(Size box, FloatingMediaLayout layout) =>
      FloatingMediaPlace.side(isRight: true, top: header + margin);

  @override
  Rect rectOf(FloatingMediaPlace place, Size box, FloatingMediaLayout layout) {
    final top = switch (place) {
      FloatingMediaPlace$Side(:final top) => top,
      FloatingMediaPlace$Corner(:final isBottom) =>
        isBottom ? double.infinity : header + margin,
    };
    return Offset(
          place.isRight
              ? layout.size.width - layout.safe.right - margin - box.width
              : layout.safe.left + margin,
          _heldInside(layout.safe.top + top, box, layout),
        ) &
        box;
  }

  @override
  FloatingMediaPlace nearestTo(Rect box, FloatingMediaLayout layout) =>
      FloatingMediaPlace.side(
        isRight: box.center.dx >= layout.size.width / 2,
        top: _heldInside(box.top, box.size, layout) - layout.safe.top,
      );

  double _heldInside(double top, Size box, FloatingMediaLayout layout) =>
      math.max(
        layout.safe.top + margin,
        math.min(
          top,
          layout.size.height - layout.safe.bottom - margin - box.height,
        ),
      );
}

/// The four corners of the window, or of every area in it.
@immutable
final class FloatingMediaCorners implements FloatingMediaRest {
  /// Corners [margin] away from the edges.
  const FloatingMediaCorners({
    this.margin = 0,
    this.header = 0,
    this.composer = 0,
    this.usesAreas = false,
  });

  /// The space to every edge.
  final double margin;

  /// How much of the window's top a header takes.
  final double header;

  /// How much of the window's bottom a composer takes, over the keyboard.
  final double composer;

  /// Whether the corners are those of the areas its screens report, not of
  /// the window; without any reported, they are the window's.
  final bool usesAreas;

  @override
  FloatingMediaPlace firstPlace(Size box, FloatingMediaLayout layout) =>
      FloatingMediaPlace.corner(
        isRight: true,
        isBottom: false,
        area: _mainOf(layout)?.id,
      );

  @override
  Rect rectOf(FloatingMediaPlace place, Size box, FloatingMediaLayout layout) {
    final (isBottom, area) = switch (place) {
      FloatingMediaPlace$Corner(:final isBottom, :final area) => (
        isBottom,
        area,
      ),
      FloatingMediaPlace$Side(:final top) => (
        layout.safe.top + top + box.height / 2 > layout.size.height / 2,
        null,
      ),
    };
    final room = _roomOf(area, layout);
    return Offset(
          place.isRight ? room.right - box.width : room.left,
          isBottom ? math.max(room.top, room.bottom - box.height) : room.top,
        ) &
        box;
  }

  @override
  FloatingMediaPlace nearestTo(Rect box, FloatingMediaLayout layout) {
    if (!usesAreas || layout.areas.isEmpty) {
      final middle = _roomOf(null, layout).center;
      return FloatingMediaPlace.corner(
        isRight: box.center.dx >= middle.dx,
        isBottom: box.center.dy >= middle.dy,
      );
    }
    final corners = [
      for (final area in layout.areas)
        for (final isBottom in const [false, true])
          for (final isRight in const [false, true])
            FloatingMediaPlace.corner(
              isRight: isRight,
              isBottom: isBottom,
              area: area.id,
            ),
    ];
    double wayTo(FloatingMediaPlace place) {
      final way = rectOf(place, box.size, layout).topLeft - box.topLeft;
      return way.dx.abs() + way.dy.abs();
    }

    return corners.reduce((a, b) => wayTo(b) < wayTo(a) ? b : a);
  }

  FloatingMediaArea? _mainOf(FloatingMediaLayout layout) => !usesAreas
      ? null
      : layout.areas.where((area) => area.isMain).firstOrNull ??
            layout.areas.firstOrNull;

  Rect _roomOf(String? id, FloatingMediaLayout layout) {
    final own = usesAreas && id != null
        ? layout.areas.where((area) => area.id == id).firstOrNull
        : null;
    if (own ?? _mainOf(layout) case final area?) {
      return area.rect.deflate(margin);
    }
    return Rect.fromLTRB(
      layout.safe.left + margin,
      layout.safe.top + header + margin,
      layout.size.width - layout.safe.right - margin,
      layout.size.height -
          math.max(layout.keyboard, layout.safe.bottom) -
          composer -
          margin,
    );
  }
}
