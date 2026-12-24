import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Lays a media group of a confirm box out: the places of pictures of [sizes]
/// (null for one not read yet) in a box [width] wide, one each, in order.
///
/// Only the places: the box draws the pictures in them, with their buttons,
/// menus and reorder, and asks again as a size gets known.
typedef ConfirmBoxGroupLayout =
    ConfirmBoxGroup Function(List<Size?> sizes, double width);

/// A media group laid out: the place of each picture, and its height.
@immutable
final class ConfirmBoxGroup {
  /// Pictures at [places].
  const ConfirmBoxGroup({required this.places, required this.height});

  /// Squares, five a row, 2 apart; larger ones when there are fewer.
  factory ConfirmBoxGroup.squares(List<Size?> sizes, double width) {
    const most = 5;
    const gap = 2.0;
    final columns = math.max(1, math.min(sizes.length, most));
    final side = (width - gap * (columns - 1)) / columns;
    final rows = (sizes.length / most).ceil();
    return ConfirmBoxGroup(
      places: [
        for (var i = 0; i < sizes.length; i++)
          Offset((i % most) * (side + gap), (i ~/ most) * (side + gap)) &
              Size.square(side),
      ],
      height: math.max(0, rows * (side + gap) - gap),
    );
  }

  /// Where each picture is, from the group's top left.
  final List<Rect> places;

  /// How tall the group is.
  final double height;

  /// The place nearest to [point], for a picture dragged there.
  int nearest(Offset point) {
    var best = 0;
    var distance = double.infinity;
    for (final (index, place) in places.indexed) {
      final next = (place.center - point).distanceSquared;
      if (next < distance) (best, distance) = (index, next);
    }
    return best;
  }
}
