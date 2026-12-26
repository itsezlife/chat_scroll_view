import 'dart:math' as math;
import 'dart:ui' show Rect, Size, TextDirection;

import 'package:meta/meta.dart';

/// The side of its anchor a **chrome menu** stands on.
enum ChromeMenuSide {
  /// Below the anchor (or hanging from its top, when it covers it).
  below,

  /// Above the anchor (or standing on its bottom, when it covers it).
  above,
}

/// Which of the anchor's edges the menu lines up with across.
enum ChromeMenuAlign {
  /// The anchor's start edge (left in left-to-right text).
  start,

  /// The anchor's end edge: a menu of a control at the end of a bar.
  end,

  /// The anchor's centre.
  center,
}

/// Where a **chrome menu** stands against its anchor, before it is fitted to
/// the room on screen ([ChromeMenuFit]).
///
/// A menu on the [side] below its anchor puts its top [offset] below the
/// anchor's bottom, or, when it [covers] the anchor, [offset] above the
/// anchor's top; above, it puts its bottom [offset] above the anchor's top,
/// or [offset] below the anchor's bottom when it covers it. Across, it lines
/// up with [align]. A menu that [flips] goes to the other side when it does
/// not fit on its own but fits there, and to the roomier side when it fits
/// on neither.
@immutable
final class ChromeMenuPlacement {
  /// A placement; the default is a drop-down below the anchor's end.
  const ChromeMenuPlacement({
    this.side = ChromeMenuSide.below,
    this.covers = false,
    this.offset = 0,
    this.align = ChromeMenuAlign.end,
    this.flips = true,
    this.inset = 0,
  });

  /// The side the menu prefers.
  final ChromeMenuSide side;

  /// Whether the menu lies over its anchor rather than beside it.
  final bool covers;

  /// How far the menu's edge is from the anchor's.
  final double offset;

  /// The anchor's edge the menu lines up with.
  final ChromeMenuAlign align;

  /// Whether the menu may take the other side when it does not fit.
  final bool flips;

  /// How far inside the anchor's edge the menu's own stands, where it lines up
  /// with one.
  final double inset;

  @override
  bool operator ==(Object other) =>
      other is ChromeMenuPlacement &&
      other.side == side &&
      other.covers == covers &&
      other.offset == offset &&
      other.align == align &&
      other.flips == flips &&
      other.inset == inset;

  @override
  int get hashCode => Object.hash(side, covers, offset, align, flips, inset);
}

/// A fitted menu: its rectangle, and the side it ended up on.
typedef ChromeMenuFrame = ({Rect rect, ChromeMenuSide side});

/// Fits a menu to the room around its anchor: the anchored-overlay rule
/// every chrome menu (and any host's own overlay) uses.
///
/// Vertically the menu takes its [ChromeMenuPlacement.side], flipping as the
/// placement allows, and its height is cut to the room on the side it takes.
/// Across, it lines up with the placement's edge and then slides to stay
/// inside the bounds; one wider than the bounds takes their width.
abstract final class ChromeMenuFit {
  /// The frame of a menu of [size] at [anchor] inside [bounds] (the screen
  /// less its system bars, keyboard and margins), all in one coordinate
  /// space.
  static ChromeMenuFrame place({
    required Rect anchor,
    required Size size,
    required Rect bounds,
    ChromeMenuPlacement placement = const ChromeMenuPlacement(),
    TextDirection textDirection = TextDirection.ltr,
  }) {
    // The edge the menu grows from on each side, and the room from it.
    double edgeOf(ChromeMenuSide side) => switch ((side, placement.covers)) {
      (ChromeMenuSide.below, false) => anchor.bottom + placement.offset,
      (ChromeMenuSide.below, true) => anchor.top - placement.offset,
      (ChromeMenuSide.above, false) => anchor.top - placement.offset,
      (ChromeMenuSide.above, true) => anchor.bottom + placement.offset,
    };
    double roomOf(ChromeMenuSide side) => switch (side) {
      ChromeMenuSide.below =>
        bounds.bottom - math.max(bounds.top, edgeOf(side)),
      ChromeMenuSide.above =>
        math.min(bounds.bottom, edgeOf(side)) - bounds.top,
    };
    final preferred = placement.side;
    final other = switch (preferred) {
      ChromeMenuSide.below => ChromeMenuSide.above,
      ChromeMenuSide.above => ChromeMenuSide.below,
    };
    final side = switch (placement.flips) {
      false => preferred,
      true when roomOf(preferred) >= size.height => preferred,
      true when roomOf(other) >= size.height => other,
      true => roomOf(preferred) >= roomOf(other) ? preferred : other,
    };
    final room = roomOf(side);
    final height = math.min(size.height, math.max(room, 0).toDouble());
    final top = switch (side) {
      ChromeMenuSide.below => math.max(bounds.top, edgeOf(side)),
      ChromeMenuSide.above => math.min(bounds.bottom, edgeOf(side)) - height,
    };

    final width = math.min(size.width, bounds.width);
    final rtl = textDirection == TextDirection.rtl;
    final left = switch (placement.align) {
      ChromeMenuAlign.center => anchor.center.dx - width / 2,
      ChromeMenuAlign.end when rtl => anchor.left + placement.inset,
      ChromeMenuAlign.end => anchor.right - placement.inset - width,
      ChromeMenuAlign.start when rtl => anchor.right - placement.inset - width,
      ChromeMenuAlign.start => anchor.left + placement.inset,
    };
    // A menu lined up with an edge of a control near the screen's edge keeps
    // that edge: it goes no further out than the control itself.
    final edged = placement.align != ChromeMenuAlign.center;
    final minLeft = edged ? math.min(bounds.left, anchor.left) : bounds.left;
    final maxRight = edged
        ? math.max(bounds.right, anchor.right)
        : bounds.right;
    final fitted = left
        .clamp(minLeft, math.max(minLeft, maxRight - width))
        .toDouble();
    return (rect: Rect.fromLTWH(fitted, top, width, height), side: side);
  }
}
