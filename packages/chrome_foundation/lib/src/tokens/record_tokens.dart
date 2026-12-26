import 'dart:ui' show Brightness, Color;

import 'package:chrome_foundation/src/palette/chrome_palette.dart';
import 'package:chrome_foundation/src/tokens/record_preview_tokens.dart';
import 'package:chrome_foundation/src/tokens/record_round_tokens.dart';
import 'package:meta/meta.dart';

/// Colours of the **record control**: the button that grows under the finger,
/// the lock over it, and the row the composer shows meanwhile.
///
/// Derived from a [ChromePalette] by [RecordTokens.fromPalette]; a host
/// overrides single fields with [copyWith] or supplies the whole group to a
/// `ChromeThemeScope`.
@immutable
final class RecordTokens {
  /// A token group with every colour given.
  const RecordTokens({
    required this.button,
    required this.onButton,
    required this.buttonOutside,
    required this.dot,
    required this.time,
    required this.hint,
    required this.cancel,
    required this.bin,
    required this.lockFill,
    required this.lockRim,
    required this.lockShadow,
    required this.lockIcon,
    required this.sparkle,
    required this.pill,
    required this.wave,
    required this.round,
    required this.preview,
  });

  /// The group derived from [palette].
  factory RecordTokens.fromPalette(ChromePalette palette) => RecordTokens(
    button: palette.accent,
    onButton: palette.onAccent,
    buttonOutside: palette.destructive,
    dot: palette.destructive,
    time: palette.onSurface,
    hint: palette.onSurfaceMuted,
    cancel: palette.accent,
    bin: palette.iconIdle,
    lockFill: switch (palette.brightness) {
      Brightness.dark => const Color(0xE6262A30),
      Brightness.light => const Color(0xF2FFFFFF),
    },
    lockRim: switch (palette.brightness) {
      Brightness.dark => const Color(0x24FFFFFF),
      Brightness.light => const Color(0x17000000),
    },
    lockShadow: palette.shadow.withValues(
      alpha: palette.brightness == Brightness.dark ? 0.4 : 0.16,
    ),
    lockIcon: palette.iconIdle,
    sparkle: switch (palette.brightness) {
      Brightness.dark => const Color(0xFFFFFFFF),
      Brightness.light => const Color(0x00FFFFFF),
    },
    pill: palette.accent.withValues(alpha: 0.08),
    wave: palette.accent,
    round: RecordRoundTokens.fromPalette(palette),
    preview: RecordPreviewTokens.fromPalette(palette),
  );

  /// Behind the glyph of the held or locked button, and its waves.
  final Color button;

  /// The glyph on [button].
  final Color onButton;

  /// The button while a mouse is held outside the control, where the platform
  /// shows it.
  final Color buttonOutside;

  /// The dot beside the time.
  final Color dot;

  /// The time recorded.
  final Color time;

  /// The words and the arrow that tell to slide, and the arrow in the lock.
  final Color hint;

  /// The cancel action of a locked recording.
  final Color cancel;

  /// The bin a cancelled recording goes into.
  final Color bin;

  /// Behind the lock and the pause.
  final Color lockFill;

  /// The hairline around [lockFill].
  final Color lockRim;

  /// The shadow under [lockFill].
  final Color lockShadow;

  /// The lock and the pause themselves.
  final Color lockIcon;

  /// The few bright grains of a cancelled recording; transparent for none.
  final Color sparkle;

  /// Behind the dot, the bars and the time of a recording that runs in a bar.
  final Color pill;

  /// The bars of the voice there, as it is recorded.
  final Color wave;

  /// The picture of a round video.
  final RecordRoundTokens round;

  /// The row of a recorded voice message that waits to be sent.
  final RecordPreviewTokens preview;

  /// A copy with the named fields replaced.
  RecordTokens copyWith({
    Color? button,
    Color? onButton,
    Color? buttonOutside,
    Color? dot,
    Color? time,
    Color? hint,
    Color? cancel,
    Color? bin,
    Color? lockFill,
    Color? lockRim,
    Color? lockShadow,
    Color? lockIcon,
    Color? sparkle,
    Color? pill,
    Color? wave,
    RecordRoundTokens? round,
    RecordPreviewTokens? preview,
  }) => RecordTokens(
    button: button ?? this.button,
    onButton: onButton ?? this.onButton,
    buttonOutside: buttonOutside ?? this.buttonOutside,
    dot: dot ?? this.dot,
    time: time ?? this.time,
    hint: hint ?? this.hint,
    cancel: cancel ?? this.cancel,
    bin: bin ?? this.bin,
    lockFill: lockFill ?? this.lockFill,
    lockRim: lockRim ?? this.lockRim,
    lockShadow: lockShadow ?? this.lockShadow,
    lockIcon: lockIcon ?? this.lockIcon,
    sparkle: sparkle ?? this.sparkle,
    pill: pill ?? this.pill,
    wave: wave ?? this.wave,
    round: round ?? this.round,
    preview: preview ?? this.preview,
  );

  /// Interpolates every field between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static RecordTokens lerp(RecordTokens a, RecordTokens b, double t) =>
      RecordTokens(
        button: Color.lerp(a.button, b.button, t)!,
        onButton: Color.lerp(a.onButton, b.onButton, t)!,
        buttonOutside: Color.lerp(a.buttonOutside, b.buttonOutside, t)!,
        dot: Color.lerp(a.dot, b.dot, t)!,
        time: Color.lerp(a.time, b.time, t)!,
        hint: Color.lerp(a.hint, b.hint, t)!,
        cancel: Color.lerp(a.cancel, b.cancel, t)!,
        bin: Color.lerp(a.bin, b.bin, t)!,
        lockFill: Color.lerp(a.lockFill, b.lockFill, t)!,
        lockRim: Color.lerp(a.lockRim, b.lockRim, t)!,
        lockShadow: Color.lerp(a.lockShadow, b.lockShadow, t)!,
        lockIcon: Color.lerp(a.lockIcon, b.lockIcon, t)!,
        sparkle: Color.lerp(a.sparkle, b.sparkle, t)!,
        pill: Color.lerp(a.pill, b.pill, t)!,
        wave: Color.lerp(a.wave, b.wave, t)!,
        round: RecordRoundTokens.lerp(a.round, b.round, t),
        preview: RecordPreviewTokens.lerp(a.preview, b.preview, t),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RecordTokens &&
          button == other.button &&
          onButton == other.onButton &&
          buttonOutside == other.buttonOutside &&
          dot == other.dot &&
          time == other.time &&
          hint == other.hint &&
          cancel == other.cancel &&
          bin == other.bin &&
          lockFill == other.lockFill &&
          lockRim == other.lockRim &&
          lockShadow == other.lockShadow &&
          lockIcon == other.lockIcon &&
          sparkle == other.sparkle &&
          pill == other.pill &&
          wave == other.wave &&
          round == other.round &&
          preview == other.preview;

  @override
  int get hashCode => Object.hash(
    button,
    onButton,
    buttonOutside,
    dot,
    time,
    hint,
    cancel,
    bin,
    lockFill,
    lockRim,
    lockShadow,
    lockIcon,
    sparkle,
    pill,
    wave,
    round,
    preview,
  );

  @override
  String toString() => 'RecordTokens(button: $button)';
}
