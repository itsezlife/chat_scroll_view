import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('names stand out, and in a dark theme the rest steps back', () {
    const light = ChromePalette.light();
    const dark = ChromePalette.dark();
    final onLight = PlayerBarTokens.fromPalette(light);
    final onDark = PlayerBarTokens.fromPalette(dark);
    expect(onLight.strong, light.onSurface);
    expect(onLight.title, light.onSurface);
    expect(onDark.strong, dark.onSurface);
    expect(onDark.title, dark.onSurfaceMuted);
  });

  test('what plays is in the accent, the other controls are not', () {
    for (final palette in const [ChromePalette.light(), ChromePalette.dark()]) {
      final tokens = PlayerBarTokens.fromPalette(palette);
      expect(tokens.toggle, palette.accent);
      expect(tokens.line, palette.accent);
      expect(tokens.active, palette.accent);
      expect(tokens.icon, palette.iconIdle);
      expect(tokens.iconOff.a, lessThan(tokens.icon.a));
    }
  });

  test('two groups interpolate from one to the other', () {
    final a = PlayerBarTokens.fromPalette(const ChromePalette.light());
    final b = PlayerBarTokens.fromPalette(const ChromePalette.dark());
    expect(PlayerBarTokens.lerp(a, b, 0), a);
    expect(PlayerBarTokens.lerp(a, b, 1), b);
    expect(a.copyWith(line: b.surfaceOver).line, b.surfaceOver);
    expect(a.copyWith(line: b.surfaceOver), isNot(a));
  });

  testWidgets('a scope that names only the player bar leaves the rest to the '
      'one above', (tester) async {
    late PlayerBarTokens seen;
    late ChromePalette palette;
    final own = PlayerBarTokens.fromPalette(
      const ChromePalette.dark(),
    ).copyWith(line: const Color(0xFF00FF00));
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: ChromeThemeScope(
          playerBar: own,
          child: Builder(
            builder: (context) {
              seen = ChromeThemeScope.playerBarOf(context);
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

  test('two themes interpolate the group too', () {
    final a = ChromeThemeData.fromPalette(const ChromePalette.light());
    final b = ChromeThemeData.fromPalette(const ChromePalette.dark());
    expect(ChromeThemeData.lerp(a, b, 1).playerBar, b.playerBar);
    expect(a.copyWith(playerBar: b.playerBar), isNot(a));
  });
}
