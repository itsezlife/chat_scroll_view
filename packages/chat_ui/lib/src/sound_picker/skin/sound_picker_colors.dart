import 'dart:ui' show Brightness, Color;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

/// Makes a sound picker's colours of the palette it stands in.
typedef SoundPickerPalette = SoundPickerColors Function(ChromePalette palette);

/// The colours of a sound picker.
@immutable
final class SoundPickerColors extends Equatable {
  /// Colours, each given.
  const SoundPickerColors({
    required this.ground,
    required this.card,
    required this.heading,
    required this.sectionTitle,
    required this.text,
    required this.second,
    required this.band,
    required this.accent,
    required this.onAccent,
    required this.idle,
    required this.divider,
    required this.track,
    required this.danger,
    required this.onDanger,
    required this.press,
    required this.hover,
    required this.barrier,
  });

  /// Rows on cards over a dimmer ground, the words over them in the accent.
  factory SoundPickerColors.cards(ChromePalette palette) =>
      SoundPickerColors._on(
        palette,
        ground: palette.surfaceDim,
        card: switch (palette.brightness) {
          Brightness.light => palette.surface,
          Brightness.dark => palette.surfaceRaised,
        },
        sectionTitle: palette.accent,
      );

  /// The same with quiet words over the cards.
  factory SoundPickerColors.quietCards(ChromePalette palette) =>
      SoundPickerColors.cards(
        palette,
      ).copyWith(sectionTitle: palette.onSurfaceMuted);

  /// Rows straight on the surface.
  factory SoundPickerColors.plain(ChromePalette palette) =>
      SoundPickerColors._on(
        palette,
        ground: palette.surface,
        card: palette.surface,
        sectionTitle: palette.accent,
      );

  factory SoundPickerColors._on(
    ChromePalette palette, {
    required Color ground,
    required Color card,
    required Color sectionTitle,
  }) => SoundPickerColors(
    ground: ground,
    card: card,
    heading: palette.onSurface,
    sectionTitle: sectionTitle,
    text: palette.onSurface,
    second: palette.onSurfaceMuted,
    band: palette.surfaceDim,
    accent: palette.accent,
    onAccent: palette.onAccent,
    idle: palette.iconIdle,
    divider: palette.separator,
    track: palette.iconIdle.withValues(alpha: 0.25),
    danger: palette.destructive,
    onDanger: const Color(0xFFFFFFFF),
    press: ChromeButtonInks.pressOf(palette),
    hover: ChromeButtonInks.hoverOf(palette),
    barrier: const Color(0x66000000),
  );

  /// Behind everything.
  final Color ground;

  /// Behind the rows.
  final Color card;

  /// The surface's title and its buttons.
  final Color heading;

  /// The words over a section.
  final Color sectionTitle;

  /// A row's words.
  final Color text;

  /// Quiet words.
  final Color second;

  /// Behind a note that is a band of its own.
  final Color band;

  /// What is chosen and what can be done.
  final Color accent;

  /// On the accent.
  final Color onAccent;

  /// A mark that is not chosen.
  final Color idle;

  /// The hairlines.
  final Color divider;

  /// The rest of the volume's line.
  final Color track;

  /// Deleting.
  final Color danger;

  /// On [danger].
  final Color onDanger;

  /// A press.
  final Color press;

  /// Under a mouse.
  final Color hover;

  /// Over the screen behind a sheet or a box.
  final Color barrier;

  /// These colours with the given ones replaced.
  SoundPickerColors copyWith({
    Color? ground,
    Color? card,
    Color? heading,
    Color? sectionTitle,
    Color? text,
    Color? second,
    Color? band,
    Color? accent,
    Color? onAccent,
    Color? idle,
    Color? divider,
    Color? track,
    Color? danger,
    Color? onDanger,
    Color? press,
    Color? hover,
    Color? barrier,
  }) => SoundPickerColors(
    ground: ground ?? this.ground,
    card: card ?? this.card,
    heading: heading ?? this.heading,
    sectionTitle: sectionTitle ?? this.sectionTitle,
    text: text ?? this.text,
    second: second ?? this.second,
    band: band ?? this.band,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    idle: idle ?? this.idle,
    divider: divider ?? this.divider,
    track: track ?? this.track,
    danger: danger ?? this.danger,
    onDanger: onDanger ?? this.onDanger,
    press: press ?? this.press,
    hover: hover ?? this.hover,
    barrier: barrier ?? this.barrier,
  );

  @override
  List<Object?> get props => [
    ground,
    card,
    heading,
    sectionTitle,
    text,
    second,
    band,
    accent,
    onAccent,
    idle,
    divider,
    track,
    danger,
    onDanger,
    press,
    hover,
    barrier,
  ];
}
