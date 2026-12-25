import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('fromPalette', () {
    test('a black scrim and the sheet on the raised surface', () {
      for (final palette in [
        const ChromePalette.light(),
        const ChromePalette.dark(),
      ]) {
        final tokens = AttachTokens.fromPalette(palette);
        expect(tokens.scrim, const Color(0xFF000000));
        expect(tokens.background, palette.surfaceRaised);
        expect(tokens.header, palette.surfaceRaised);
      }
    });

    test('the grabber is the text colour at 7 % light and 20 % dark', () {
      const light = ChromePalette.light();
      const dark = ChromePalette.dark();
      expect(
        AttachTokens.fromPalette(light).grabber,
        light.onSurface.withValues(alpha: 0.07),
      );
      expect(
        AttachTokens.fromPalette(dark).grabber,
        dark.onSurface.withValues(alpha: 0.2),
      );
    });
  });

  test('tabs: the accent when shown, the text colour when not, a 9 % accent '
      'mark and a 6 % press', () {
    for (final palette in [
      const ChromePalette.light(),
      const ChromePalette.dark(),
    ]) {
      final tokens = AttachTokens.fromPalette(palette);
      expect(tokens.tabSelected, palette.accent);
      expect(tokens.tabSelectedLabel, palette.accent);
      expect(tokens.tabUnselected, palette.onSurface);
      expect(tokens.tabIndicator, palette.accent.withValues(alpha: 0.09));
      expect(tokens.tabPressed, palette.onSurface.withAlpha(0x0F));
    }
  });

  test('a drop card: the base surface, muted text, the accent under the '
      'pointer, readable on both palettes', () {
    for (final palette in [
      const ChromePalette.light(),
      const ChromePalette.dark(),
    ]) {
      final tokens = AttachTokens.fromPalette(palette);
      expect(tokens.dropCard, palette.surface);
      expect(tokens.dropText, palette.onSurfaceMuted);
      expect(tokens.dropTextTarget, palette.accent);
      final dark = tokens.copyWith(dropCard: const Color(0xFF000001));
      expect(dark.dropCard, const Color(0xFF000001));
      expect(dark.dropText, tokens.dropText);
      expect(dark, isNot(tokens));
    }
  });

  test('copyWith replaces only the named fields', () {
    final base = AttachTokens.fromPalette(const ChromePalette.light());
    final next = base.copyWith(background: const Color(0xFF010203));
    expect(next.background, const Color(0xFF010203));
    expect(next.scrim, base.scrim);
    expect(next.grabber, base.grabber);
    expect(next.copyWith(background: base.background), base);
    final tabs = base.copyWith(tabSelected: const Color(0xFF00FF00));
    expect(tabs.tabSelected, const Color(0xFF00FF00));
    expect(tabs.tabUnselected, base.tabUnselected);
    expect(tabs, isNot(base));
  });

  test('files: cards on the sheet, hues kept on every palette', () {
    final light = AttachTokens.fromPalette(const ChromePalette.light());
    final dark = AttachTokens.fromPalette(const ChromePalette.dark());
    for (final tokens in [light, dark]) {
      expect(tokens.files.background, tokens.background);
      expect(tokens.files.card, isNot(tokens.background));
      expect(tokens.files.onColor, const Color(0xFFFFFFFF));
    }
    expect(dark.files.storageDisc, light.files.storageDisc);
    expect(dark.files.badgeRed, light.files.badgeRed);

    final custom = light.copyWith(
      files: light.files.copyWith(card: const Color(0xFF010203)),
    );
    expect(custom.files.card, const Color(0xFF010203));
    expect(custom.files.divider, light.files.divider);
    expect(custom, isNot(light));
  });

  test('lerp ends at each side', () {
    final a = AttachTokens.fromPalette(const ChromePalette.light());
    final b = AttachTokens.fromPalette(const ChromePalette.dark());
    expect(AttachTokens.lerp(a, b, 0), a);
    expect(AttachTokens.lerp(a, b, 1), b);
  });

  test('the theme carries the group', () {
    const palette = ChromePalette.dark();
    final data = ChromeThemeData.fromPalette(palette);
    expect(data.attach, AttachTokens.fromPalette(palette));
    final custom = data.attach.copyWith(grabber: const Color(0xFF070809));
    expect(data.copyWith(attach: custom).attach, custom);
    expect(data.copyWith(attach: custom), isNot(data));
  });
}
