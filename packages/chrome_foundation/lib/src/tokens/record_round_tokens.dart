import 'dart:ui' show Brightness, Color;

import 'package:chrome_foundation/src/palette/chrome_palette.dart';
import 'package:meta/meta.dart';

/// Colours of the picture a round video is recorded in: the circle with its
/// ring, what lies over the chat behind it, the buttons of the camera and the
/// trim line.
///
/// Derived from a [ChromePalette] by [RecordRoundTokens.fromPalette]; a part
/// of `RecordTokens`.
@immutable
final class RecordRoundTokens {
  /// A token group with every colour given.
  const RecordRoundTokens({
    required this.veil,
    required this.ring,
    required this.stand,
    required this.cover,
    required this.sheen,
    required this.sheenEdge,
    required this.shadow,
    required this.cameraFill,
    required this.cameraRim,
    required this.cameraIcon,
    required this.light,
    required this.trimStand,
    required this.trimVeil,
    required this.trimHandle,
  });

  /// The group derived from [palette].
  factory RecordRoundTokens.fromPalette(ChromePalette palette) {
    final isDark = palette.brightness == Brightness.dark;
    return RecordRoundTokens(
      veil: palette.contentFade.withValues(alpha: 232 / 255),
      ring: const Color(0xFFFFFFFF),
      stand: const Color(0xFF26292E),
      cover: const Color(0x28000000),
      sheen: const Color(0x40FFFFFF),
      sheenEdge: const Color(0xCCFFFFFF),
      shadow: const Color(0x80000000),
      cameraFill: isDark ? const Color(0xE6262A30) : const Color(0xF2FFFFFF),
      cameraRim: isDark ? const Color(0x24FFFFFF) : const Color(0x17000000),
      cameraIcon: isDark
          ? const Color(0xFFFFFFFF)
          : Color.lerp(palette.iconIdle, const Color(0xFF000000), 0.6)!,
      light: const Color(0xFFFFFFFF),
      trimStand: const Color(0xFF26292E),
      trimVeil: const Color(0x7F000000),
      trimHandle: const Color(0xFFFFFFFF),
    );
  }

  /// Over the chat while a round video is recorded: the colour the chat fades
  /// into at its edges, a little seen through.
  final Color veil;

  /// The line around the picture that fills with the time.
  final Color ring;

  /// Where the picture will be, while there is none.
  final Color stand;

  /// Over the blurred picture of a camera that is not there yet.
  final Color cover;

  /// The light that runs over the cover, at its brightest.
  final Color sheen;

  /// The same light on the edge of the circle.
  final Color sheenEdge;

  /// Under the circle, where the look has a shadow.
  final Color shadow;

  /// Behind the buttons of the camera.
  final Color cameraFill;

  /// The hairline around [cameraFill].
  final Color cameraRim;

  /// The buttons of the camera themselves.
  final Color cameraIcon;

  /// The screen as the light of a front camera.
  final Color light;

  /// Behind the pictures of the trim line, while there are none.
  final Color trimStand;

  /// Over the parts of the trim line that are cut off.
  final Color trimVeil;

  /// The handles of the trim line.
  final Color trimHandle;

  /// A copy with the named fields replaced.
  RecordRoundTokens copyWith({
    Color? veil,
    Color? ring,
    Color? stand,
    Color? cover,
    Color? sheen,
    Color? sheenEdge,
    Color? shadow,
    Color? cameraFill,
    Color? cameraRim,
    Color? cameraIcon,
    Color? light,
    Color? trimStand,
    Color? trimVeil,
    Color? trimHandle,
  }) => RecordRoundTokens(
    veil: veil ?? this.veil,
    ring: ring ?? this.ring,
    stand: stand ?? this.stand,
    cover: cover ?? this.cover,
    sheen: sheen ?? this.sheen,
    sheenEdge: sheenEdge ?? this.sheenEdge,
    shadow: shadow ?? this.shadow,
    cameraFill: cameraFill ?? this.cameraFill,
    cameraRim: cameraRim ?? this.cameraRim,
    cameraIcon: cameraIcon ?? this.cameraIcon,
    light: light ?? this.light,
    trimStand: trimStand ?? this.trimStand,
    trimVeil: trimVeil ?? this.trimVeil,
    trimHandle: trimHandle ?? this.trimHandle,
  );

  List<Color> get _colors => [
    veil,
    ring,
    stand,
    cover,
    sheen,
    sheenEdge,
    shadow,
    cameraFill,
    cameraRim,
    cameraIcon,
    light,
    trimStand,
    trimVeil,
    trimHandle,
  ];

  /// Interpolates every field between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static RecordRoundTokens lerp(
    RecordRoundTokens a,
    RecordRoundTokens b,
    double t,
  ) => RecordRoundTokens(
    veil: Color.lerp(a.veil, b.veil, t)!,
    ring: Color.lerp(a.ring, b.ring, t)!,
    stand: Color.lerp(a.stand, b.stand, t)!,
    cover: Color.lerp(a.cover, b.cover, t)!,
    sheen: Color.lerp(a.sheen, b.sheen, t)!,
    sheenEdge: Color.lerp(a.sheenEdge, b.sheenEdge, t)!,
    shadow: Color.lerp(a.shadow, b.shadow, t)!,
    cameraFill: Color.lerp(a.cameraFill, b.cameraFill, t)!,
    cameraRim: Color.lerp(a.cameraRim, b.cameraRim, t)!,
    cameraIcon: Color.lerp(a.cameraIcon, b.cameraIcon, t)!,
    light: Color.lerp(a.light, b.light, t)!,
    trimStand: Color.lerp(a.trimStand, b.trimStand, t)!,
    trimVeil: Color.lerp(a.trimVeil, b.trimVeil, t)!,
    trimHandle: Color.lerp(a.trimHandle, b.trimHandle, t)!,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! RecordRoundTokens) return false;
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
  String toString() => 'RecordRoundTokens(veil: $veil)';
}
