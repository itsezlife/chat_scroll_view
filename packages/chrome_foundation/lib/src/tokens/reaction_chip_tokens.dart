import 'dart:ui' show Brightness, Color;

import 'package:chrome_foundation/src/palette/chrome_palette.dart';
import 'package:meta/meta.dart';

/// The colours of the **reaction chips** under a message, one set per family
/// of chip: the phone's and the desktop's.
///
/// Which set a chip takes is the chip's to decide; the host changes colours
/// here and passes none to the chips.
@immutable
final class ReactionChipTokens {
  /// A token group.
  const ReactionChipTokens({required this.phone, required this.desktop});

  /// The default group: [day] on the light palette, the rest derived from
  /// [palette]'s roles.
  ///
  /// A derived group takes the user's own bubble to be filled with the
  /// palette's accent, and another user's with a surface. What is on that
  /// accent is white on a dark palette, whatever its
  /// [ChromePalette.onAccent] (which may be dark, for a button's label): a
  /// chip of the user's own in their own bubble is a white pill, its text
  /// the bubble's colour.
  factory ReactionChipTokens.fromPalette(ChromePalette palette) =>
      palette == const ChromePalette.light()
      ? day
      : ReactionChipTokens(
          phone: ReactionChipFamilyColors._derived(
            palette,
            incoming: 0.156,
            outgoing: 0.156,
          ),
          desktop: ReactionChipFamilyColors._derived(
            palette,
            incoming: 0.12,
            outgoing: 0.18,
          ),
        );

  /// The day colours, for a white bubble of another user and a light green
  /// one of the user's own.
  static const ReactionChipTokens day = ReactionChipTokens(
    phone: ReactionChipFamilyColors(
      incoming: ReactionChipColors(
        fill: Color(0x28229AF0),
        text: Color(0xFF298ACF),
        chosenFill: Color(0xFF229AF0),
        chosenText: Color(0xFFFFFFFF),
      ),
      outgoing: ReactionChipColors(
        fill: Color(0x2878C272),
        text: Color(0xFF55AB4F),
        chosenFill: Color(0xFF78C272),
        chosenText: Color(0xFFFFFFFF),
      ),
      outsideIncoming: ReactionChipColors(
        fill: Color(0x66000000),
        text: Color(0xFFFFFFFF),
        chosenFill: Color(0xFFFFFFFF),
        chosenText: Color(0xFF229AF0),
      ),
      outsideOutgoing: ReactionChipColors(
        fill: Color(0x66000000),
        text: Color(0xFFFFFFFF),
        chosenFill: Color(0xFFEFFFDE),
        chosenText: Color(0xFF78C272),
      ),
    ),
    desktop: ReactionChipFamilyColors(
      incoming: ReactionChipColors(
        fill: Color(0x1F40A7E3),
        text: Color(0xFF168ACD),
        chosenFill: Color(0xFF40A7E3),
        chosenText: Color(0xFFFFFFFF),
      ),
      outgoing: ReactionChipColors(
        fill: Color(0x2E5FBE67),
        text: Color(0xFF45A32D),
        chosenFill: Color(0xFF5FBE67),
        chosenText: Color(0xFFEFFDDE),
      ),
      outsideIncoming: _desktopOutside,
      outsideOutgoing: _desktopOutside,
    ),
  );

  static const ReactionChipColors _desktopOutside = ReactionChipColors(
    fill: Color(0x7F517C41),
    text: Color(0xFFFFFFFF),
    chosenFill: Color(0xFFFFFFFF),
    chosenText: Color(0xC0517C41),
  );

  /// The colours of a phone's chips.
  final ReactionChipFamilyColors phone;

  /// The colours of a desktop's chips.
  final ReactionChipFamilyColors desktop;

  /// A copy with the given sets replaced.
  ReactionChipTokens copyWith({
    ReactionChipFamilyColors? phone,
    ReactionChipFamilyColors? desktop,
  }) => ReactionChipTokens(
    phone: phone ?? this.phone,
    desktop: desktop ?? this.desktop,
  );

  /// Interpolates every colour between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static ReactionChipTokens lerp(
    ReactionChipTokens a,
    ReactionChipTokens b,
    double t,
  ) => ReactionChipTokens(
    phone: ReactionChipFamilyColors.lerp(a.phone, b.phone, t),
    desktop: ReactionChipFamilyColors.lerp(a.desktop, b.desktop, t),
  );

  @override
  bool operator ==(Object other) =>
      other is ReactionChipTokens &&
      other.phone == phone &&
      other.desktop == desktop;

  @override
  int get hashCode => Object.hash(phone, desktop);
}

/// One family's chip colours by where the message is.
@immutable
final class ReactionChipFamilyColors {
  /// The colours of each place.
  const ReactionChipFamilyColors({
    required this.incoming,
    required this.outgoing,
    required this.outsideIncoming,
    required this.outsideOutgoing,
  });

  factory ReactionChipFamilyColors._derived(
    ChromePalette palette, {
    required double incoming,
    required double outgoing,
  }) {
    const white = Color(0xFFFFFFFF);
    final onAccent = switch (palette.brightness) {
      Brightness.dark => white,
      Brightness.light => palette.onAccent,
    };
    ReactionChipColors outside(Color fill, Color text) => ReactionChipColors(
      fill: const Color(0x66000000),
      text: white,
      chosenFill: fill,
      chosenText: text,
    );
    return ReactionChipFamilyColors(
      incoming: ReactionChipColors(
        fill: palette.accent.withValues(alpha: incoming),
        text: palette.accent,
        chosenFill: palette.accent,
        chosenText: onAccent,
      ),
      outgoing: ReactionChipColors(
        fill: onAccent.withValues(alpha: outgoing),
        text: onAccent,
        chosenFill: onAccent,
        chosenText: palette.accent,
      ),
      outsideIncoming: outside(palette.surface, palette.accent),
      outsideOutgoing: outside(palette.accent, onAccent),
    );
  }

  /// In another user's bubble.
  final ReactionChipColors incoming;

  /// In the user's own bubble.
  final ReactionChipColors outgoing;

  /// Under another user's message without a bubble, over the wallpaper.
  final ReactionChipColors outsideIncoming;

  /// Under the user's own message without a bubble.
  final ReactionChipColors outsideOutgoing;

  /// The colours of a chip under a message of the user's own ([own]) or
  /// another's, in its bubble or [outside] of one.
  ReactionChipColors of({required bool own, required bool outside}) =>
      switch ((own, outside)) {
        (false, false) => incoming,
        (true, false) => outgoing,
        (false, true) => outsideIncoming,
        (true, true) => outsideOutgoing,
      };

  /// A copy with the given places replaced.
  ReactionChipFamilyColors copyWith({
    ReactionChipColors? incoming,
    ReactionChipColors? outgoing,
    ReactionChipColors? outsideIncoming,
    ReactionChipColors? outsideOutgoing,
  }) => ReactionChipFamilyColors(
    incoming: incoming ?? this.incoming,
    outgoing: outgoing ?? this.outgoing,
    outsideIncoming: outsideIncoming ?? this.outsideIncoming,
    outsideOutgoing: outsideOutgoing ?? this.outsideOutgoing,
  );

  /// Interpolates every colour between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static ReactionChipFamilyColors lerp(
    ReactionChipFamilyColors a,
    ReactionChipFamilyColors b,
    double t,
  ) => ReactionChipFamilyColors(
    incoming: ReactionChipColors.lerp(a.incoming, b.incoming, t),
    outgoing: ReactionChipColors.lerp(a.outgoing, b.outgoing, t),
    outsideIncoming: ReactionChipColors.lerp(
      a.outsideIncoming,
      b.outsideIncoming,
      t,
    ),
    outsideOutgoing: ReactionChipColors.lerp(
      a.outsideOutgoing,
      b.outsideOutgoing,
      t,
    ),
  );

  @override
  bool operator ==(Object other) =>
      other is ReactionChipFamilyColors &&
      other.incoming == incoming &&
      other.outgoing == outgoing &&
      other.outsideIncoming == outsideIncoming &&
      other.outsideOutgoing == outsideOutgoing;

  @override
  int get hashCode =>
      Object.hash(incoming, outgoing, outsideIncoming, outsideOutgoing);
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

  /// Its count, and a custom picture that takes a tint.
  final Color text;

  /// The chip of a reaction the user chose.
  final Color chosenFill;

  /// Its count, and a custom picture that takes a tint.
  final Color chosenText;

  /// A copy with the given colours replaced.
  ReactionChipColors copyWith({
    Color? fill,
    Color? text,
    Color? chosenFill,
    Color? chosenText,
  }) => ReactionChipColors(
    fill: fill ?? this.fill,
    text: text ?? this.text,
    chosenFill: chosenFill ?? this.chosenFill,
    chosenText: chosenText ?? this.chosenText,
  );

  /// Interpolates every colour between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static ReactionChipColors lerp(
    ReactionChipColors a,
    ReactionChipColors b,
    double t,
  ) => ReactionChipColors(
    fill: Color.lerp(a.fill, b.fill, t)!,
    text: Color.lerp(a.text, b.text, t)!,
    chosenFill: Color.lerp(a.chosenFill, b.chosenFill, t)!,
    chosenText: Color.lerp(a.chosenText, b.chosenText, t)!,
  );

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
