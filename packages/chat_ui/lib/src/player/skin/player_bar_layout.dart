import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chat_ui/src/player/skin/player_bar_style.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/rendering.dart';

/// What the player bar's row lays out beside its parts.
enum PlayerBarLayer {
  /// What a press opens the item through.
  surface,

  /// The lines of text.
  text,

  /// The line that tells how far the item is.
  line,
}

/// Puts the row's parts, its text and its line in their places: from the start
/// and from the end inwards, the text in what is left.
final class PlayerBarLayout extends MultiChildLayoutDelegate {
  /// The places in [style] of the parts in [present]. The [collapsed] ones
  /// leave the text their room until they are [revealed], 0 to 1.
  PlayerBarLayout({
    required this.style,
    required this.present,
    required this.direction,
    this.collapsed = const {},
    this.revealed = 1,
  });

  /// The sizes.
  final PlayerBarStyle style;

  /// The parts the bar has now.
  final Set<PlayerBarPart> present;

  /// Where the row starts.
  final TextDirection direction;

  /// The parts that are there under a pointer only.
  final Set<PlayerBarPart> collapsed;

  /// How much of them is there.
  final double revealed;

  @override
  Size getSize(BoxConstraints constraints) =>
      constraints.constrain(Size(constraints.maxWidth, style.extent));

  /// Lays out [parts] from one side; gives the room they take from the text,
  /// with the collapsed ones and without.
  ({double all, double kept}) _side(
    Size size,
    List<PlayerBarPartSpec> parts, {
    required bool isLeft,
    double inset = 0,
  }) {
    var edge = inset;
    var all = 0.0;
    var kept = 0.0;
    for (final spec in parts) {
      if (!present.contains(spec.part)) continue;
      final box = layoutChild(
        spec.part,
        spec.width == 0
            ? BoxConstraints(
                maxWidth: size.width,
                minHeight: spec.height,
                maxHeight: spec.height,
              )
            : BoxConstraints.tight(Size(spec.width, spec.height)),
      );
      final start = edge + spec.gap;
      edge = start + box.width;
      positionChild(
        spec.part,
        Offset(
          isLeft ? start : size.width - edge,
          (size.height - box.height) / 2 + spec.drop,
        ),
      );
      all = edge + spec.textGap;
      if (!collapsed.contains(spec.part)) kept = all;
    }
    return (all: all, kept: kept);
  }

  @override
  void performLayout(Size size) {
    final isLtr = direction == TextDirection.ltr;
    final start = _side(
      size,
      style.leading,
      isLeft: isLtr,
      inset: style.startInset,
    );
    final end = _side(size, style.trailing, isLeft: !isLtr);
    double inset(({double all, double kept}) side) =>
        lerpDouble(side.kept, side.all, revealed)!;
    var (left, right) = isLtr
        ? (inset(start), inset(end))
        : (inset(end), inset(start));
    if (style.text.isCentred) left = right = math.max(left, right);

    final width = math.max<double>(0, size.width - left - right);
    final text = layoutChild(
      PlayerBarLayer.text,
      BoxConstraints(minWidth: width, maxWidth: width, maxHeight: size.height),
    );
    final place = Offset(
      left,
      (size.height - text.height) / 2 + style.text.drop,
    );
    positionChild(PlayerBarLayer.text, place);

    final surface = style.text.fillsRow ? Offset.zero & size : place & text;
    layoutChild(PlayerBarLayer.surface, BoxConstraints.tight(surface.size));
    positionChild(PlayerBarLayer.surface, surface.topLeft);

    if (hasChild(PlayerBarLayer.line)) {
      final height = math.max(style.line.hitHeight, style.line.heightOver);
      layoutChild(
        PlayerBarLayer.line,
        BoxConstraints.tight(Size(size.width, height)),
      );
      positionChild(PlayerBarLayer.line, Offset(0, size.height - height));
    }
  }

  @override
  bool shouldRelayout(PlayerBarLayout oldDelegate) =>
      oldDelegate.style != style ||
      !setEquals(oldDelegate.present, present) ||
      oldDelegate.direction != direction ||
      !setEquals(oldDelegate.collapsed, collapsed) ||
      oldDelegate.revealed != revealed;
}
