/// The embedded chrome menu: rows in a caller's own overlay, a held press
/// slid over them, a page and its back, and the owner told of a close or a
/// choice.
///
/// **Seam:** a `ChromeMenuBody` placed by the test in a page, driven through
/// its `ChromeMenuBodyController` (`track`, `release`, `back`) and taps.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> log;
  late ChromeMenuBodyController body;

  List<ChromeMenuEntry> entries() => [
    ChromeMenuEntry.action(
      id: 'a',
      label: 'Alpha',
      onSelected: () => log.add('alpha'),
    ),
    ChromeMenuEntry.page(
      id: 'p',
      label: 'Page',
      backLabel: 'Back',
      entries: [
        ChromeMenuEntry.action(
          id: 'b',
          label: 'Beta',
          onSelected: () => log.add('beta'),
        ),
      ],
    ),
  ];

  Future<void> pump(
    WidgetTester tester, {
    bool held = false,
    bool chooseThrough = false,
  }) async {
    log = [];
    body = ChromeMenuBodyController(
      entries: entries(),
      held: held,
      pinsOnLift: false,
      onClose: () => log.add('close'),
      onChoose: chooseThrough
          ? (work) {
              log.add('owner');
              work();
            }
          : null,
    );
    addTearDown(body.dispose);
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.light(),
        child: MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: ChromeMenuBody(controller: body),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('a tap chooses a row: the owner closes, then the work runs', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Alpha'));
    expect(log, ['close', 'alpha']);
    expect(body.isClosed, isTrue);
  });

  testWidgets('the owner may run the work itself', (tester) async {
    await pump(tester, chooseThrough: true);
    await tester.tap(find.text('Alpha'));
    expect(log, ['owner', 'alpha']);
  });

  testWidgets('a held press slid onto a row and lifted chooses it', (
    tester,
  ) async {
    await pump(tester, held: true);
    body.track(tester.getCenter(find.text('Alpha')));
    await tester.pump();
    expect(body.phase.value, isA<ChromeMenuPhase$Open>());
    body.release();
    expect(log, ['close', 'alpha']);
  });

  testWidgets('a held press lifted past the rows closes a menu that does '
      'not pin', (tester) async {
    await pump(tester, held: true);
    body
      ..track(const Offset(390, 590))
      ..release();
    expect(log, ['close']);
  });

  testWidgets('a page opens over the rows; back steps it back, then is the '
      "owner's", (tester) async {
    await pump(tester);
    await tester.tap(find.text('Page'));
    await tester.pumpAndSettle();
    expect(find.text('Beta'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);

    expect(body.back(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsOneWidget);
    expect(body.back(), isFalse, reason: 'on the root, the owner closes');
    expect(log, isEmpty);
  });

  testWidgets('it measures its rows: at least the style width, 48 a row', (
    tester,
  ) async {
    await pump(tester);
    final size = tester.getSize(find.byType(ChromeMenuBody));
    expect(size.width, greaterThanOrEqualTo(ChromeMenuStyle.standard.minWidth));
    expect(size.height, 2 * 48 + 2 * ChromeMenuStyle.standard.verticalPadding);
  });

  testWidgets('new rows replace the first ones in place', (tester) async {
    await pump(tester);
    body.replaceEntries([
      ChromeMenuEntry.action(id: 'g', label: 'Gamma', onSelected: () {}),
    ]);
    await tester.pump();
    expect(find.text('Gamma'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);
  });
}
