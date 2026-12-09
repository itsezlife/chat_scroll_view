import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The chrome's alert: its answers, its slots (leading, rich message, the
/// check row), their layout and colours, and the chrome text root.
void main() {
  late BuildContext host;
  const palette = ChromePalette.light();

  Future<void> pumpHost(WidgetTester tester) => tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (c, _, _) => builder(c),
      ),
      builder: (context, navigator) => ChromeThemeScope(
        palette: palette,
        child: ChromeStringsScope(
          strings: ChromeStringsPresets.english,
          child: navigator!,
        ),
      ),
      home: Builder(
        builder: (context) {
          host = context;
          return const SizedBox.expand();
        },
      ),
    ),
  );

  Color colorOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style!.color!;

  testWidgets('show: confirmed, cancelled; the confirm in the destructive '
      'colour', (tester) async {
    await pumpHost(tester);
    final answer = ChromeAlert.show(
      host,
      title: 'Delete?',
      message: 'Sure?',
      confirm: 'Delete',
      cancel: 'Cancel',
    );
    await tester.pumpAndSettle();
    expectChromeText(tester, within: find.byType(ChromeAlert));
    expect(colorOf(tester, 'Delete'), palette.destructive);
    expect(colorOf(tester, 'Cancel'), palette.accent);
    expect(find.byKey(ChromeAlert.checkKey), findsNothing);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(await answer, isTrue);
  });

  testWidgets('showChecked: the row toggles, the answer carries it, a burst '
      'answers once', (tester) async {
    await pumpHost(tester);
    final answer = ChromeAlert.showChecked(
      host,
      title: 'Delete Chat',
      messageSpan: const TextSpan(
        children: [
          TextSpan(text: 'Delete the chat with '),
          TextSpan(
            text: 'Ada',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: '?'),
        ],
      ),
      leading: const ColoredBox(color: Color(0xFF00FF00)),
      checkLabel: 'Also delete for Ada',
      confirm: 'Delete Chat',
      cancel: 'Cancel',
    );
    await tester.pumpAndSettle();
    expectChromeText(tester, within: find.byType(ChromeAlert));
    expect(
      find.text('Delete the chat with Ada?', findRichText: true),
      findsOneWidget,
    );

    // The leading square, 30 across, 22 from the start, the title 13 after.
    final alert = tester.getRect(find.byKey(const ValueKey('chrome-alert')));
    final leading = tester.getRect(find.byType(ColoredBox).last);
    expect(leading.size, const Size.square(ChromeAlert.leadingSize));
    expect(leading.left - alert.left, 22);
    expect(
      tester.getRect(find.text('Delete Chat').first).left,
      leading.right + 13,
    );

    // The check row: 48 tall at least, unticked, then ticked by a tap.
    final row = tester.getRect(find.byKey(ChromeAlert.checkKey));
    expect(row.height, greaterThanOrEqualTo(48));
    expect(
      tester.getSemantics(find.byKey(ChromeAlert.checkKey)),
      isNot(matchesSemantics(isChecked: true)),
    );
    await tester.tap(find.text('Also delete for Ada'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ChromeAlert.checkKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ChromeAlert.checkKey));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('chrome-alert-confirm')));
    await tester.tap(
      find.byKey(const ValueKey('chrome-alert-confirm')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(await answer, (confirmed: true, checked: true));
    expect(find.byType(ChromeAlert), findsNothing);
  });

  testWidgets('showChecked cancelled: the row\'s state comes back too', (
    tester,
  ) async {
    await pumpHost(tester);
    final answer = ChromeAlert.showChecked(
      host,
      title: 'T',
      checkLabel: 'Check',
      checked: true,
      confirm: 'OK',
      cancel: 'Cancel',
      destructive: false,
    );
    await tester.pumpAndSettle();
    expect(colorOf(tester, 'OK'), palette.accent);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await answer, (confirmed: false, checked: true));
  });

  testWidgets('actions too wide for one row stack at the end, the '
      'confirming one on top', (tester) async {
    await pumpHost(tester);
    ChromeAlert.show(
      host,
      title: 'T',
      confirm: 'A very long confirming action',
      cancel: 'A long cancel',
    ).ignore();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final confirm = tester.getRect(
      find.byKey(const ValueKey('chrome-alert-confirm')),
    );
    final cancel = tester.getRect(
      find.byKey(const ValueKey('chrome-alert-cancel')),
    );
    expect(confirm.bottom, lessThanOrEqualTo(cancel.top));
    expect(confirm.right, cancel.right);
  });
}
