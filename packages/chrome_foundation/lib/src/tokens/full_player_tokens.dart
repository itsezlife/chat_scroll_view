import 'dart:ui' show Brightness, Color;

import 'package:chrome_foundation/src/palette/chrome_palette.dart';
import 'package:meta/meta.dart';

/// Colours of the full player: its sheet or panel, the track, its line and
/// controls, and the rows of its list.
///
/// Derived from a [ChromePalette] by [FullPlayerTokens.fromPalette].
@immutable
final class FullPlayerTokens {
  /// A token group with every colour given.
  const FullPlayerTokens({
    required this.sheet,
    required this.block,
    required this.ground,
    required this.handle,
    required this.divider,
    required this.scrim,
    required this.title,
    required this.second,
    required this.match,
    required this.icon,
    required this.iconIdle,
    required this.iconOff,
    required this.active,
    required this.line,
    required this.track,
    required this.ink,
    required this.cover,
    required this.onCover,
    required this.coverShade,
    required this.shadow,
    required this.panelShadow,
  });

  /// The group derived from [palette].
  factory FullPlayerTokens.fromPalette(ChromePalette palette) =>
      FullPlayerTokens(
        sheet: palette.surface,
        block: switch (palette.brightness) {
          Brightness.light => palette.surface,
          Brightness.dark => palette.surfaceRaised,
        },
        ground: palette.surfaceDim,
        handle: palette.onSurfaceMuted.withValues(alpha: 0.4),
        divider: palette.separator,
        scrim: const Color(0x80000000),
        title: palette.onSurface,
        second: palette.onSurfaceMuted,
        match: palette.accent,
        icon: palette.onSurface,
        iconIdle: palette.iconIdle,
        iconOff: palette.iconIdle.withValues(alpha: palette.iconIdle.a * 0.4),
        active: palette.accent,
        line: palette.accent,
        track: palette.iconIdle.withValues(alpha: 0.25),
        ink: palette.iconIdle.withValues(alpha: 0.1),
        cover: palette.accent,
        onCover: palette.onAccent,
        coverShade: const Color(0x40000000),
        shadow: const Color(0x1F000000),
        panelShadow: const Color(0x33000000),
      );

  /// Behind the list and the controls.
  final Color sheet;

  /// Behind the rows, where the list is a block of its own on the sheet.
  final Color block;

  /// Around such a block.
  final Color ground;

  /// The bar at the sheet's top.
  final Color handle;

  /// The hairlines.
  final Color divider;

  /// Over the screen behind the sheet.
  final Color scrim;

  /// What plays, a row's title and the sheet's.
  final Color title;

  /// Performers, times and other quiet words.
  final Color second;

  /// What the search found in a row.
  final Color match;

  /// The controls.
  final Color icon;

  /// A control that is off, and the smaller ones.
  final Color iconIdle;

  /// A control that leads nowhere now.
  final Color iconOff;

  /// A control that is on.
  final Color active;

  /// What was heard, in the accent.
  final Color line;

  /// The rest of the line.
  final Color track;

  /// A press on a control or a row.
  final Color ink;

  /// A track without a picture.
  final Color cover;

  /// The glyph on it, and on a picture.
  final Color onCover;

  /// Between a picture and the glyph on it.
  final Color coverShade;

  /// The controls' on the list over them.
  final Color shadow;

  /// Around a panel that stands over the chat.
  final Color panelShadow;

  /// A copy with the named fields replaced.
  FullPlayerTokens copyWith({
    Color? sheet,
    Color? block,
    Color? ground,
    Color? handle,
    Color? divider,
    Color? scrim,
    Color? title,
    Color? second,
    Color? match,
    Color? icon,
    Color? iconIdle,
    Color? iconOff,
    Color? active,
    Color? line,
    Color? track,
    Color? ink,
    Color? cover,
    Color? onCover,
    Color? coverShade,
    Color? shadow,
    Color? panelShadow,
  }) => FullPlayerTokens(
    sheet: sheet ?? this.sheet,
    block: block ?? this.block,
    ground: ground ?? this.ground,
    handle: handle ?? this.handle,
    divider: divider ?? this.divider,
    scrim: scrim ?? this.scrim,
    title: title ?? this.title,
    second: second ?? this.second,
    match: match ?? this.match,
    icon: icon ?? this.icon,
    iconIdle: iconIdle ?? this.iconIdle,
    iconOff: iconOff ?? this.iconOff,
    active: active ?? this.active,
    line: line ?? this.line,
    track: track ?? this.track,
    ink: ink ?? this.ink,
    cover: cover ?? this.cover,
    onCover: onCover ?? this.onCover,
    coverShade: coverShade ?? this.coverShade,
    shadow: shadow ?? this.shadow,
    panelShadow: panelShadow ?? this.panelShadow,
  );

  List<Color> get _colors => [
    sheet,
    block,
    ground,
    handle,
    divider,
    scrim,
    title,
    second,
    match,
    icon,
    iconIdle,
    iconOff,
    active,
    line,
    track,
    ink,
    cover,
    onCover,
    coverShade,
    shadow,
    panelShadow,
  ];

  /// Interpolates every field between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static FullPlayerTokens lerp(
    FullPlayerTokens a,
    FullPlayerTokens b,
    double t,
  ) => FullPlayerTokens(
    sheet: Color.lerp(a.sheet, b.sheet, t)!,
    block: Color.lerp(a.block, b.block, t)!,
    ground: Color.lerp(a.ground, b.ground, t)!,
    handle: Color.lerp(a.handle, b.handle, t)!,
    divider: Color.lerp(a.divider, b.divider, t)!,
    scrim: Color.lerp(a.scrim, b.scrim, t)!,
    title: Color.lerp(a.title, b.title, t)!,
    second: Color.lerp(a.second, b.second, t)!,
    match: Color.lerp(a.match, b.match, t)!,
    icon: Color.lerp(a.icon, b.icon, t)!,
    iconIdle: Color.lerp(a.iconIdle, b.iconIdle, t)!,
    iconOff: Color.lerp(a.iconOff, b.iconOff, t)!,
    active: Color.lerp(a.active, b.active, t)!,
    line: Color.lerp(a.line, b.line, t)!,
    track: Color.lerp(a.track, b.track, t)!,
    ink: Color.lerp(a.ink, b.ink, t)!,
    cover: Color.lerp(a.cover, b.cover, t)!,
    onCover: Color.lerp(a.onCover, b.onCover, t)!,
    coverShade: Color.lerp(a.coverShade, b.coverShade, t)!,
    shadow: Color.lerp(a.shadow, b.shadow, t)!,
    panelShadow: Color.lerp(a.panelShadow, b.panelShadow, t)!,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! FullPlayerTokens) return false;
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
  String toString() => 'FullPlayerTokens(sheet: $sheet, active: $active)';
}
