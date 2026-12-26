import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A part of the window a floating picture may rest in: what a screen or a
/// column shows between its bars.
@immutable
final class FloatingMediaArea {
  /// The area [id] at [rect], in the window's coordinates.
  const FloatingMediaArea({
    required this.id,
    required this.rect,
    this.isMain = false,
  });

  /// Its name, kept with a place in it: a column's.
  final String id;

  /// Where it is.
  final Rect rect;

  /// Whether a float comes here first, and when its own area is not there.
  final bool isMain;

  @override
  bool operator ==(Object other) =>
      other is FloatingMediaArea &&
      other.id == id &&
      other.rect == rect &&
      other.isMain == isMain;

  @override
  int get hashCode => Object.hash(id, rect, isMain);

  @override
  String toString() => 'FloatingMediaArea($id, $rect)';
}

/// The room floating pictures have: a window and what takes some of it.
@immutable
final class FloatingMediaLayout {
  /// A window of [size].
  const FloatingMediaLayout({
    required this.size,
    this.safe = EdgeInsets.zero,
    this.keyboard = 0,
    this.areas = const [],
  });

  /// The window's size.
  final Size size;

  /// What the system takes at its edges.
  final EdgeInsets safe;

  /// How high the keyboard stands from the window's lower edge.
  final double keyboard;

  /// The areas its screens report; empty for none.
  final List<FloatingMediaArea> areas;

  /// The window.
  Rect get window => Offset.zero & size;

  @override
  bool operator ==(Object other) =>
      other is FloatingMediaLayout &&
      other.size == size &&
      other.safe == safe &&
      other.keyboard == keyboard &&
      listEquals(other.areas, areas);

  @override
  int get hashCode => Object.hash(size, safe, keyboard, Object.hashAll(areas));
}
