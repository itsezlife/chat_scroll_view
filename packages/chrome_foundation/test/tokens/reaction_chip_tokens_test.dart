import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Iterable<ReactionChipColors> places(ReactionChipTokens tokens) => [
    for (final family in [tokens.phone, tokens.desktop])
      for (final own in [false, true])
        for (final outside in [false, true])
          family.of(own: own, outside: outside),
  ];

  for (final palette in const [
    ChromePalette.light(),
    ChromePalette.dark(),
    ChromePalette.highContrastLight(),
    ChromePalette.highContrastDark(),
  ]) {
    test('a chosen chip differs from the others in each place, and its count '
        'from its fill ($palette)', () {
      for (final colors in places(ReactionChipTokens.fromPalette(palette))) {
        expect(colors.chosenFill, isNot(colors.fill));
        expect(colors.chosenText, isNot(colors.chosenFill));
        expect(colors.text, isNot(colors.fill));
      }
    });
  }

  test('the light palette takes the day colours; a chip that is not chosen '
      'is the chosen fill, faint', () {
    final tokens = ReactionChipTokens.fromPalette(const ChromePalette.light());
    expect(tokens, ReactionChipTokens.day);
    for (final (colors, alpha) in [
      (tokens.phone.incoming, 0.156),
      (tokens.phone.outgoing, 0.156),
      (tokens.desktop.incoming, 0.12),
      (tokens.desktop.outgoing, 0.18),
    ]) {
      expect(colors.fill.a, closeTo(alpha, 0.003));
      expect(colors.fill.withValues(alpha: 1), colors.chosenFill);
    }
  });

  test('on a dark palette the user\'s own chip in their own bubble is a white '
      'pill with the bubble\'s colour on it, the others a faint white', () {
    const palette = ChromePalette.dark();
    const white = Color(0xFFFFFFFF);
    final tokens = ReactionChipTokens.fromPalette(palette);
    for (final (family, alpha) in [
      (tokens.phone, 0.156),
      (tokens.desktop, 0.18),
    ]) {
      expect(family.outgoing.chosenFill, white);
      expect(family.outgoing.chosenText, palette.accent);
      expect(family.outgoing.text, white);
      expect(family.outgoing.fill.a, closeTo(alpha, 0.003));
      expect(family.outgoing.fill.withValues(alpha: 1), white);
      expect(family.incoming.chosenFill, palette.accent);
      expect(family.incoming.chosenText, white);
      expect(family.outsideOutgoing.chosenText, white);
    }
  });

  test('two groups interpolate from one to the other', () {
    const a = ReactionChipTokens.day;
    final b = ReactionChipTokens.fromPalette(const ChromePalette.dark());
    expect(ReactionChipTokens.lerp(a, b, 0), a);
    expect(ReactionChipTokens.lerp(a, b, 1), b);
    expect(
      ReactionChipTokens.lerp(a, b, 0.5).phone.incoming.chosenFill,
      Color.lerp(a.phone.incoming.chosenFill, b.phone.incoming.chosenFill, 0.5),
    );
  });

  testWidgets('a scope that names only the chips leaves the rest to the one '
      'above', (tester) async {
    late ReactionChipTokens seen;
    late ChromePalette palette;
    final own = ReactionChipTokens.day.copyWith(
      phone: ReactionChipTokens.day.desktop,
    );
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: ChromeThemeScope(
          reactionChip: own,
          child: Builder(
            builder: (context) {
              seen = ChromeThemeScope.reactionChipOf(context);
              palette = ChromeThemeScope.paletteOf(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(seen, own);
    expect(palette, const ChromePalette.dark());
  });
}
