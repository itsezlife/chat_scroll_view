/// The rows of an open chrome menu change under it: the menu shows the new
/// rows, fits itself around them, and a row chosen after is the new one.
///
/// **Seam:** `ChromeMenu.show` and `ChromeMenuHandle.replaceEntries` over a
/// real navigator.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> chosen;

  ChromeMenuEntry row(String id) => ChromeMenuEntry.action(
    id: id,
    label: 'Row $id',
    onSelected: () => chosen.add(id),
  );

  Future<ChromeMenuHandle> open(WidgetTester tester) async {
    chosen = [];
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
      entries: [row('a'), row('b'), row('c')],
      look: const ChromeMenuLook.classic(),
    );
    await tester.pumpAndSettle();
    return handle;
  }

  testWidgets('new rows show at once, the menu fits them, and a tap chooses '
      'the new row', (tester) async {
    final handle = await open(tester);
    final before = tester.getRect(find.text('Row a')).top;
    final bottom = tester.getRect(find.text('Row c')).bottom;

    handle.replaceEntries([row('a'), row('c')]);
    await tester.pump();

    expect(find.text('Row b'), findsNothing);
    expect(tester.getRect(find.text('Row a')).top, before);
    expect(tester.getRect(find.text('Row c')).bottom, lessThan(bottom));
    expectChromeText(tester);

    await tester.tap(find.text('Row c'));
    await tester.pumpAndSettle();
    expect(chosen, ['c']);
    expect(handle.isOpen, isFalse);
  });

  testWidgets('the menu tells where it is, and nothing once it has gone', (
    tester,
  ) async {
    final handle = await open(tester);
    final row = tester.getRect(find.text('Row b'));
    expect(handle.bounds.contains(row.center), isTrue);
    expect(handle.bounds.contains(const Offset(20, 700)), isFalse);
    handle.close();
    await tester.pumpAndSettle();
    expect(handle.bounds, Rect.zero);
  });

  testWidgets('a closing menu keeps its rows', (tester) async {
    final handle = await open(tester);
    handle
      ..close()
      ..replaceEntries([row('z')]);
    await tester.pump();
    expect(find.text('Row z'), findsNothing);
    await tester.pumpAndSettle();
  });
}
