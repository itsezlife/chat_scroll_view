import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final palette in const [
    ChromePalette.light(),
    ChromePalette.dark(),
    ChromePalette.highContrastLight(),
    ChromePalette.highContrastDark(),
  ]) {
    test('what is drawn on a fill differs from it ($palette)', () {
      final tokens = RecordTokens.fromPalette(palette);
      expect(tokens.onButton, isNot(tokens.button));
      expect(tokens.buttonOutside, isNot(tokens.button));
      expect(tokens.lockIcon, isNot(tokens.lockFill));
    });
  }

  test('grains sparkle on a dark palette only', () {
    expect(RecordTokens.fromPalette(const ChromePalette.light()).sparkle.a, 0);
    expect(RecordTokens.fromPalette(const ChromePalette.dark()).sparkle.a, 1);
  });

  test('the round has colours of its own, seen over any picture', () {
    for (final palette in const [ChromePalette.light(), ChromePalette.dark()]) {
      final round = RecordTokens.fromPalette(palette).round;
      expect(round.veil.withValues(alpha: 1), palette.surface);
      expect(round.veil.a, closeTo(232 / 255, 0.002));
      expect(round.ring, const Color(0xFFFFFFFF));
      expect(round.cameraIcon, isNot(round.cameraFill));
    }
    final a = RecordTokens.fromPalette(const ChromePalette.light()).round;
    final b = RecordTokens.fromPalette(const ChromePalette.dark()).round;
    expect(RecordRoundTokens.lerp(a, b, 0), a);
    expect(RecordRoundTokens.lerp(a, b, 1), b);
    expect(a.copyWith(ring: a.veil).ring, a.veil);
    expect(a.copyWith(ring: a.veil), isNot(a));
  });

  test('two groups interpolate from one to the other', () {
    final a = RecordTokens.fromPalette(const ChromePalette.light());
    final b = RecordTokens.fromPalette(const ChromePalette.dark());
    expect(RecordTokens.lerp(a, b, 0), a);
    expect(RecordTokens.lerp(a, b, 1), b);
    expect(a.copyWith(dot: b.dot).dot, b.dot);
    expect(a.copyWith(dot: b.dot), isNot(a));
  });

  testWidgets('a scope that names only the record control leaves the rest to '
      'the one above', (tester) async {
    late RecordTokens seen;
    late ChromePalette palette;
    final own = RecordTokens.fromPalette(
      const ChromePalette.dark(),
    ).copyWith(button: const Color(0xFF00FF00));
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: ChromeThemeScope(
          record: own,
          child: Builder(
            builder: (context) {
              seen = ChromeThemeScope.recordOf(context);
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

  testWidgets('a host that records supplies the words', (tester) async {
    late RecordStrings seen;
    await tester.pumpWidget(
      ChromeStringsScope(
        strings: ChromeStringsPresets.english,
        child: Builder(
          builder: (context) {
            seen = ChromeStringsScope.recordOf(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(seen.slideToCancel.toLowerCase(), contains('cancel'));
    expect(seen.holdForRound, isNot(seen.holdForVoice));
    expect(seen.switchCamera, isNotEmpty);
  });
}
