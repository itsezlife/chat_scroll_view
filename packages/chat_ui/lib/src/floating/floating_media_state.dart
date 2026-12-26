import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show AxisDirection;
import 'package:mpx_player/mpx_player.dart' show PlaybackItem;

/// How a floating picture went.
enum FloatingMediaEnd {
  /// Its row shows the picture again.
  toRow,

  /// Its item ended, or gave way to one without a picture.
  ended,

  /// The user threw it out.
  thrownOut,
}

/// Why a floating picture does not show for now, while its item plays on.
enum FloatingMediaHiddenBy {
  /// A round video is being recorded.
  recording,

  /// The player has no picture to show.
  noPicture,

  /// The host asked for it.
  host,
}

/// What floats over the app.
@immutable
sealed class FloatingMediaState {
  const FloatingMediaState();

  /// Nothing; [last] is how the one before went.
  const factory FloatingMediaState.absent({FloatingMediaEnd? last}) =
      FloatingMediaState$Absent;

  /// [item] floats, and is not seen for now.
  const factory FloatingMediaState.hidden(
    PlaybackItem item, {
    required FloatingMediaHiddenBy by,
  }) = FloatingMediaState$Hidden;

  /// [item] floats.
  const factory FloatingMediaState.shown(
    PlaybackItem item, {
    required bool isOn,
  }) = FloatingMediaState$Shown;

  /// [item] was thrown out and flies away past [edge].
  const factory FloatingMediaState.dismissing(
    PlaybackItem item, {
    required AxisDirection edge,
  }) = FloatingMediaState$Dismissing;

  /// What floats, seen or not.
  PlaybackItem? get item => null;

  List<Object?> get _parts;

  @override
  bool operator ==(Object other) =>
      other is FloatingMediaState &&
      other.runtimeType == runtimeType &&
      listEquals(other._parts, _parts);

  @override
  int get hashCode => Object.hash(runtimeType, Object.hashAll(_parts));

  String get _name => switch (this) {
    FloatingMediaState$Absent() => 'absent',
    FloatingMediaState$Hidden() => 'hidden',
    FloatingMediaState$Shown() => 'shown',
    FloatingMediaState$Dismissing() => 'dismissing',
  };

  @override
  String toString() => 'FloatingMediaState.$_name(${_parts.join(', ')})';
}

/// See [FloatingMediaState.absent].
final class FloatingMediaState$Absent extends FloatingMediaState {
  /// Nothing floats.
  const FloatingMediaState$Absent({this.last});

  /// How the one before went; null when there was none.
  final FloatingMediaEnd? last;

  @override
  List<Object?> get _parts => [last];
}

/// See [FloatingMediaState.hidden].
final class FloatingMediaState$Hidden extends FloatingMediaState {
  /// [item] is not seen for now.
  const FloatingMediaState$Hidden(this.item, {required this.by});

  @override
  final PlaybackItem item;

  /// Why.
  final FloatingMediaHiddenBy by;

  @override
  List<Object?> get _parts => [item, by];
}

/// See [FloatingMediaState.shown].
final class FloatingMediaState$Shown extends FloatingMediaState {
  /// [item] is seen.
  const FloatingMediaState$Shown(this.item, {required this.isOn});

  @override
  final PlaybackItem item;

  /// Whether it plays, or will as soon as it can.
  final bool isOn;

  @override
  List<Object?> get _parts => [item, isOn];
}

/// See [FloatingMediaState.dismissing].
final class FloatingMediaState$Dismissing extends FloatingMediaState {
  /// [item] flies away.
  const FloatingMediaState$Dismissing(this.item, {required this.edge});

  @override
  final PlaybackItem item;

  /// The window's edge it leaves by.
  final AxisDirection edge;

  @override
  List<Object?> get _parts => [item, edge];
}
