/// The classic popup's own palette and a row's detail: a dark popup over a
/// light theme, and the words after a row's label.
///
/// **Seam:** `ChromeMenu.show` in a `ClassicMenuLook` over a real navigator,
/// read through the painted boxes and texts.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _dark = ChromePalette.dark();

void main() {
  Future<ChromeMenuHandle> open(
    WidgetTester tester, {
    required List<ChromeMenuEntry> entries,
    ChromePalette? palette,
  }) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BuildContext page;
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.light(),
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              page = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    final handle = ChromeMenu.show(
      page,
      anchor: const Rect.fromLTWH(340, 40, 48, 48),
      entries: entries,
      look: ChromeMenuLook.classic(palette: palette),
    );
    await tester.pumpAndSettle();
    return handle;
  }

  ChromeMenuEntry row(String id, {String? detail}) => ChromeMenuEntry.action(
    id: id,
    label: 'Row $id',
    detail: detail,
    onSelected: () {},
  );

  testWidgets('a popup palette colours the card, rows and custom rows', (
    tester,
  ) async {
    late ChromePalette seen;
    await open(
      tester,
      palette: _dark,
      entries: [
        row('a'),
        ChromeMenuEntry.custom(
          height: 44,
          builder: (context, menu) {
            seen = ChromeThemeScope.paletteOf(context);
            return const SizedBox.expand();
          },
        ),
      ],
    );

    expect(
      find.byWidgetPredicate(
        (widget) => widget is ColoredBox && widget.color == _dark.surface,
      ),
      findsWidgets,
    );
    final label = tester.widget<Text>(find.text('Row a'));
    expect(label.style?.color, _dark.onSurface);
    expect(seen, _dark);
    expectChromeText(tester);
  });

  testWidgets('without one the popup takes the theme palette', (tester) async {
    await open(tester, entries: [row('a')]);

    final label = tester.widget<Text>(find.text('Row a'));
    expect(label.style?.color, const ChromePalette.light().onSurface);
  });

  testWidgets('a detail follows the label, fainter and smaller, and widens '
      'the popup', (tester) async {
    await open(tester, entries: [row('a')]);
    final plain = tester.getSize(find.byKey(ChromeMenuRow.keyOf('a'))).width;
    await tester.pumpWidget(const SizedBox.shrink());

    await open(
      tester,
      entries: [
        ChromeMenuEntry.action(
          id: 'long',
          label: 'A rather long album name here',
          detail: '12345',
          onSelected: () {},
        ),
      ],
    );
    final label = tester.getRect(find.text('A rather long album name here'));
    final detail = tester.getRect(find.text('12345'));
    final style = tester.widget<Text>(find.text('12345')).style!;

    expect(detail.left, closeTo(label.right + 8, 0.5));
    expect(style.fontSize, ChromeMenuStyle.standard.detailFontSize);
    expect(style.color!.a, closeTo(0.4, 0.01));
    expect(
      tester.getSize(find.byKey(ChromeMenuRow.keyOf('long'))).width,
      greaterThan(plain),
    );
    expect(
      find.bySemanticsLabel('A rather long album name here, 12345'),
      findsOneWidget,
    );
  });
}
