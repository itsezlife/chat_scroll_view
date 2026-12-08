/// A chrome menu's rows in each look: the room above the first row and
/// below the last, and a toggle row drawn in the accent.
///
/// **Seam:** `ChromeMenu.show` over a real navigator, read through the
/// laid-out rects of the rows and of the list that holds them.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<BuildContext> _host(WidgetTester tester) async {
  tester.view
    ..physicalSize = const Size(400, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late BuildContext context;
  await tester.pumpWidget(
    ChromeThemeScope(
      palette: const ChromePalette.light(),
      child: ChromeMotionScope(
        speed: ChromeMotionSpeed.instant,
        child: MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    ),
  );
  return context;
}

ChromeMenuEntry _row(String id, {bool accented = false}) =>
    ChromeMenuEntry.action(
      id: id,
      label: 'Row $id',
      icon: const Icon(Icons.circle),
      accented: accented,
      onSelected: () {},
    );

void main() {
  group('the room above the first row and below the last', () {
    // (look, the room the look leaves).
    final table = <(String, ChromeMenuLook, double)>[
      ('classic', const ChromeMenuLook.classic(), 0),
      ('glass', const ChromeMenuLook.glass(), 5),
      (
        'classic with a site style',
        ChromeMenuLook.classic(
          style: ChromeMenuStyle.standard.copyWith(verticalPadding: 3),
        ),
        3,
      ),
    ];
    test('the styles: none on the classic popup, 5 on the glass menu', () {
      expect(ChromeMenuStyle.standard.verticalPadding, 0);
      expect(ChromeMenuStyle.glass.verticalPadding, 5);
      expect(
        ChromeMenuStyle.glass,
        ChromeMenuStyle.standard.copyWith(verticalPadding: 5),
      );
      expect(const ClassicMenuLook().style.verticalPadding, 0);
      expect(const GlassMenuLook().style.verticalPadding, 5);
    });

    for (final (name, look, room) in table) {
      testWidgets('$name: $room', (tester) async {
        final context = await _host(tester);
        final handle = ChromeMenu.show(
          context,
          anchor: const Rect.fromLTWH(300, 40, 48, 48),
          look: look,
          entries: [_row('a'), _row('b')],
        );
        await tester.pumpAndSettle();
        final first = find.byKey(ChromeMenuRow.keyOf('a'));
        final last = find.byKey(ChromeMenuRow.keyOf('b'));
        final list = find.ancestor(
          of: first,
          matching: find.byType(SingleChildScrollView),
        );
        final box = tester.getRect(list);
        expect(tester.getRect(first).top - box.top, room);
        expect(box.bottom - tester.getRect(last).bottom, room);
        expect(box.height, 2 * 48 + 2 * room);
        handle.close();
        await tester.pumpAndSettle();
      });
    }
  });

  testWidgets('an accented row takes the accent for its label and icon', (
    tester,
  ) async {
    final context = await _host(tester);
    ChromeMenu.show(
      context,
      anchor: const Rect.fromLTWH(300, 40, 48, 48),
      look: const ChromeMenuLook.classic(),
      entries: [_row('on', accented: true), _row('off')],
    );
    await tester.pumpAndSettle();
    const palette = ChromePalette.light();
    final colors = ChromeMenuColors.classic(palette);
    Color? labelOf(String id) => tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(ChromeMenuRow.keyOf(id)),
            matching: find.text('Row $id'),
          ),
        )
        .style
        ?.color;
    Color? iconOf(String id) => IconTheme.of(
      tester.element(
        find.descendant(
          of: find.byKey(ChromeMenuRow.keyOf(id)),
          matching: find.byType(Icon),
        ),
      ),
    ).color;
    expect(labelOf('on'), colors.accent);
    expect(iconOf('on'), colors.accent);
    expect(labelOf('off'), colors.text);
    expect(iconOf('off'), colors.icon);
  });
}
