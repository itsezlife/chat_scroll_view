import 'dart:io';

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/src/icons/lucide/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morphnext/morphnext.dart';

import '../../tool/generate_lucide_glyphs.dart' as generator;
import 'lucide_font_support.dart';

IconData _fontGlyph(ChromeIconId id) =>
    switch (ChromeIconRegistry.stock.painterFor(id)) {
      ChromeIconPainter$Font(:final icon) => icon,
      _ => throw StateError('${id.value} is not a font glyph'),
    };

void main() {
  test('the checked-in font icons match a fresh generation', () {
    expect(
      generator.generateFontIcons(File('tool/lucide/codepoints.json')),
      File('lib/src/icons/lucide/lucide_icons.dart').readAsStringSync(),
      reason: 'run `dart tool/generate_lucide_glyphs.dart`',
    );
  });

  test('the stock glyphs are the bundled font, one glyph each', () {
    final glyphs = [
      for (final id in ChromeIconId.stockIds)
        if (!ChromeIconId.markIds.contains(id) &&
            !ChromeIconId.strokeIds.contains(id))
          _fontGlyph(id),
    ];
    // The sent mark shares the confirm's check.
    expect(glyphs.toSet(), hasLength(glyphs.length - 1));
    for (final glyph in glyphs) {
      expect(glyph.fontFamily, generator.fontFamily);
      expect(glyph.fontPackage, 'chrome_foundation');
    }
    expect(
      ChromeIconRegistry.fallback,
      const ChromeIconPainter.font(LucideIcons.circle),
    );
  });

  testWidgets('morphnext reads every stock glyph from the bundled font', (
    tester,
  ) async {
    // morphnext reads the outlines from the font asset the pubspec declares
    // (through the font manifest, here as a host's bundle has it). A glyph it cannot read falls back to a
    // swap of plain icons, and reports the failure, which fails this test.
    final glyphs = [
      for (final id in ChromeIconId.stockIds)
        if (!ChromeIconId.markIds.contains(id) &&
            !ChromeIconId.strokeIds.contains(id))
          _fontGlyph(id),
      LucideIcons.circle,
    ];
    final bundle = LucideHostBundle();
    for (var i = 0; i < glyphs.length; i++) {
      final from = glyphs[i];
      final to = glyphs[(i + 1) % glyphs.length];
      await tester.pumpWidget(
        withLucideHostBundle(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: MorphIcon(
                key: ValueKey(i),
                from: from,
                to: to,
                progress: const AlwaysStoppedAnimation(0.5),
                size: 24,
                color: const Color(0xFF000000),
              ),
            ),
          ),
          bundle,
        ),
      );
      // The font is read off the asset bundle: real I/O.
      for (var tries = 0; tries < 100; tries++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump();
        if (find.byType(Icon).evaluate().isEmpty) break;
      }
      expect(
        find.byType(Icon),
        findsNothing,
        reason: '$from to $to morphs as vectors, not a swap of plain icons',
      );
      expect(
        find.descendant(
          of: find.byType(MorphIcon),
          matching: find.byType(CustomPaint),
        ),
        findsOneWidget,
      );
    }
  });
}
