import 'package:flutter/foundation.dart';

/// Where a floating picture rests, apart from any window size: what is kept
/// of a place the user gave it.
@immutable
sealed class FloatingMediaPlace {
  const FloatingMediaPlace({required this.isRight});

  /// At a side of the window, [top] under its upper safe edge.
  const factory FloatingMediaPlace.side({
    required bool isRight,
    required double top,
  }) = FloatingMediaPlace$Side;

  /// In a corner of the window, or of the area named [area].
  const factory FloatingMediaPlace.corner({
    required bool isRight,
    required bool isBottom,
    String? area,
  }) = FloatingMediaPlace$Corner;

  /// Whether it is at the right side.
  final bool isRight;

  List<Object?> get _parts;

  @override
  bool operator ==(Object other) =>
      other is FloatingMediaPlace &&
      other.runtimeType == runtimeType &&
      listEquals(other._parts, _parts);

  @override
  int get hashCode => Object.hash(runtimeType, Object.hashAll(_parts));

  String get _name => switch (this) {
    FloatingMediaPlace$Side() => 'side',
    FloatingMediaPlace$Corner() => 'corner',
  };

  @override
  String toString() => 'FloatingMediaPlace.$_name(${_parts.join(', ')})';
}

/// See [FloatingMediaPlace.side].
final class FloatingMediaPlace$Side extends FloatingMediaPlace {
  /// At a side, [top] under the upper safe edge.
  const FloatingMediaPlace$Side({required super.isRight, required this.top});

  /// How far under the upper safe edge its box starts.
  final double top;

  @override
  List<Object?> get _parts => [isRight, top];
}

/// See [FloatingMediaPlace.corner].
final class FloatingMediaPlace$Corner extends FloatingMediaPlace {
  /// In a corner.
  const FloatingMediaPlace$Corner({
    required super.isRight,
    required this.isBottom,
    this.area,
  });

  /// Whether it is at the bottom.
  final bool isBottom;

  /// The area it is a corner of; null for the window.
  final String? area;

  @override
  List<Object?> get _parts => [isRight, isBottom, area];
}
