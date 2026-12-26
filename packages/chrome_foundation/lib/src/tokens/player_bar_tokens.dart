import 'dart:ui' show Brightness, Color;

import 'package:chrome_foundation/src/palette/chrome_palette.dart';
import 'package:meta/meta.dart';

/// Colours of the player bar's row: what plays, its controls and the line that
/// tells how far it is.
///
/// Derived from a [ChromePalette] by [PlayerBarTokens.fromPalette].
@immutable
final class PlayerBarTokens {
  /// A token group with every colour given.
  const PlayerBarTokens({
    required this.title,
    required this.strong,
    required this.time,
    required this.toggle,
    required this.icon,
    required this.iconOff,
    required this.active,
    required this.plate,
    required this.line,
    required this.track,
    required this.ink,
    required this.inkActive,
    required this.surfaceOver,
  });

  /// The group derived from [palette].
  factory PlayerBarTokens.fromPalette(ChromePalette palette) => PlayerBarTokens(
    title: switch (palette.brightness) {
      Brightness.light => palette.onSurface,
      Brightness.dark => palette.onSurfaceMuted,
    },
    strong: palette.onSurface,
    time: palette.onSurfaceMuted,
    toggle: palette.accent,
    icon: palette.iconIdle,
    iconOff: palette.iconIdle.withValues(alpha: palette.iconIdle.a * 0.4),
    active: palette.accent,
    plate: palette.iconIdle.withValues(alpha: 0.12),
    line: palette.accent,
    track: palette.accent.withValues(alpha: 0.25),
    ink: palette.iconIdle.withValues(alpha: 0.1),
    inkActive: palette.accent.withValues(alpha: 0.1),
    surfaceOver: palette.iconIdle.withValues(alpha: 0.08),
  );

  /// What plays, beside its name.
  final Color title;

  /// The name that stands out: a sender, a performer.
  final Color strong;

  /// The running time and a second line.
  final Color time;

  /// Play and pause.
  final Color toggle;

  /// The other controls.
  final Color icon;

  /// A control that leads nowhere now.
  final Color iconOff;

  /// A control that is on: another speed than 1, a repeat.
  final Color active;

  /// Behind a control that is on, where the platform has a plate.
  final Color plate;

  /// How far the item is.
  final Color line;

  /// The rest of the line, while a pointer is over it.
  final Color track;

  /// A press on a control.
  final Color ink;

  /// A press on play and on a control that is on.
  final Color inkActive;

  /// Behind a control or the text under a pointer.
  final Color surfaceOver;

  /// A copy with the named fields replaced.
  PlayerBarTokens copyWith({
    Color? title,
    Color? strong,
    Color? time,
    Color? toggle,
    Color? icon,
    Color? iconOff,
    Color? active,
    Color? plate,
    Color? line,
    Color? track,
    Color? ink,
    Color? inkActive,
    Color? surfaceOver,
  }) => PlayerBarTokens(
    title: title ?? this.title,
    strong: strong ?? this.strong,
    time: time ?? this.time,
    toggle: toggle ?? this.toggle,
    icon: icon ?? this.icon,
    iconOff: iconOff ?? this.iconOff,
    active: active ?? this.active,
    plate: plate ?? this.plate,
    line: line ?? this.line,
    track: track ?? this.track,
    ink: ink ?? this.ink,
    inkActive: inkActive ?? this.inkActive,
    surfaceOver: surfaceOver ?? this.surfaceOver,
  );

  List<Color> get _colors => [
    title,
    strong,
    time,
    toggle,
    icon,
    iconOff,
    active,
    plate,
    line,
    track,
    ink,
    inkActive,
    surfaceOver,
  ];

  /// Interpolates every field between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static PlayerBarTokens lerp(PlayerBarTokens a, PlayerBarTokens b, double t) =>
      PlayerBarTokens(
        title: Color.lerp(a.title, b.title, t)!,
        strong: Color.lerp(a.strong, b.strong, t)!,
        time: Color.lerp(a.time, b.time, t)!,
        toggle: Color.lerp(a.toggle, b.toggle, t)!,
        icon: Color.lerp(a.icon, b.icon, t)!,
        iconOff: Color.lerp(a.iconOff, b.iconOff, t)!,
        active: Color.lerp(a.active, b.active, t)!,
        plate: Color.lerp(a.plate, b.plate, t)!,
        line: Color.lerp(a.line, b.line, t)!,
        track: Color.lerp(a.track, b.track, t)!,
        ink: Color.lerp(a.ink, b.ink, t)!,
        inkActive: Color.lerp(a.inkActive, b.inkActive, t)!,
        surfaceOver: Color.lerp(a.surfaceOver, b.surfaceOver, t)!,
      );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! PlayerBarTokens) return false;
    final mine = _colors;
    final others = other._colors;
    for (var i = 0; i < mine.length; i++) {
      if (mine[i] != others[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_colors);

  @override
  String toString() => 'PlayerBarTokens(toggle: $toggle)';
}
