import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('what is on is in the accent, what leads nowhere is fainter', () {
    for (final palette in const [ChromePalette.light(), ChromePalette.dark()]) {
      final tokens = FullPlayerTokens.fromPalette(palette);
      expect(tokens.active, palette.accent);
      expect(tokens.line, palette.accent);
      expect(tokens.icon, palette.onSurface);
      expect(tokens.iconOff.a, lessThan(tokens.iconIdle.a));
      expect(tokens.track.a, lessThan(tokens.line.a));
    }
  });

  test('two groups interpolate from one to the other', () {
    final a = FullPlayerTokens.fromPalette(const ChromePalette.light());
    final b = FullPlayerTokens.fromPalette(const ChromePalette.dark());
    expect(FullPlayerTokens.lerp(a, b, 0), a);
    expect(FullPlayerTokens.lerp(a, b, 1), b);
    expect(a.copyWith(line: b.sheet).line, b.sheet);
    expect(a.copyWith(line: b.sheet), isNot(a));
  });

  test('two themes interpolate the group too', () {
    final a = ChromeThemeData.fromPalette(const ChromePalette.light());
    final b = ChromeThemeData.fromPalette(const ChromePalette.dark());
    expect(ChromeThemeData.lerp(a, b, 1).fullPlayer, b.fullPlayer);
    expect(a.copyWith(fullPlayer: b.fullPlayer), isNot(a));
  });

  testWidgets('a scope that names only the full player leaves the rest to the '
      'one above', (tester) async {
    late FullPlayerTokens seen;
    late ChromePalette palette;
    final own = FullPlayerTokens.fromPalette(
      const ChromePalette.dark(),
    ).copyWith(line: const Color(0xFF00FF00));
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: ChromeThemeScope(
          fullPlayer: own,
          child: Builder(
            builder: (context) {
              seen = ChromeThemeScope.fullPlayerOf(context);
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
