import 'dart:ui' show Color;

import 'package:chrome_foundation/src/palette/chrome_palette.dart';
import 'package:meta/meta.dart';

/// The colours of the reaction chips under a message.
///
/// Provisional: enough to draw a chip in each place, read with
/// [ReactionChipTokens.fromPalette] rather than from the theme scope, which
/// has no group for it yet.
@immutable
final class ReactionChipTokens {
  /// A token group.
  const ReactionChipTokens({
    required this.incoming,
    required this.outgoing,
    required this.outside,
  });

  /// The group derived from [palette].
  factory ReactionChipTokens.fromPalette(ChromePalette palette) =>
      ReactionChipTokens(
        incoming: ReactionChipColors(
          fill: palette.accent.withValues(alpha: _faint),
          text: palette.accent,
          chosenFill: palette.accent,
          chosenText: palette.onAccent,
        ),
        outgoing: ReactionChipColors(
          fill: palette.onAccent.withValues(alpha: _faint),
          text: palette.onAccent,
          chosenFill: palette.onAccent,
          chosenText: palette.accent,
        ),
        outside: ReactionChipColors(
          fill: const Color(0x66000000),
          text: const Color(0xFFFFFFFF),
          chosenFill: const Color(0xE6FFFFFF),
          chosenText: palette.accent,
        ),
      );

  static const double _faint = 0.156;

  /// In another user's bubble.
  final ReactionChipColors incoming;

  /// In the user's own bubble.
  final ReactionChipColors outgoing;

  /// Under a message without a bubble, over the wallpaper.
  final ReactionChipColors outside;

  @override
  bool operator ==(Object other) =>
      other is ReactionChipTokens &&
      other.incoming == incoming &&
      other.outgoing == outgoing &&
      other.outside == outside;

  @override
  int get hashCode => Object.hash(incoming, outgoing, outside);
}

/// The colours of a chip in one place.
@immutable
final class ReactionChipColors {
  /// Colours of a chip and of one the user chose.
  const ReactionChipColors({
    required this.fill,
    required this.text,
    required this.chosenFill,
    required this.chosenText,
  });

  /// The chip.
  final Color fill;

  /// Its count.
  final Color text;

  /// The chip of a reaction the user chose.
  final Color chosenFill;

  /// Its count.
  final Color chosenText;

  @override
  bool operator ==(Object other) =>
      other is ReactionChipColors &&
      other.fill == fill &&
      other.text == text &&
      other.chosenFill == chosenFill &&
      other.chosenText == chosenText;

  @override
  int get hashCode => Object.hash(fill, text, chosenFill, chosenText);
}
