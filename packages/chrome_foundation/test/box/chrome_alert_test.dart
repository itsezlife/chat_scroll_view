import 'dart:io';

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart' show Theme, ThemeData;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The chrome's alert: its answers, its slots (leading, rich message, the
/// check row), their layout and colours, and the chrome text root.
void main() {
  late BuildContext host;
  const palette = ChromePalette.light();

  Future<void> pumpHost(WidgetTester tester, {String? fontFamily}) =>
      tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (c, _, _) => builder(c),
          ),
          builder: (context, navigator) => Theme(
            data: ThemeData(fontFamily: fontFamily),
            child: ChromeThemeScope(
              palette: palette,
              child: ChromeStringsScope(
                strings: ChromeStringsPresets.english,
                child: navigator!,
              ),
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

  testWidgets('open: a content slot, a cancel alone, a barrier that stays, '
      'a result of its own', (tester) async {
    await pumpHost(tester);
    final answer = ChromeAlert.open<String>(
      host,
      barrierDismissible: false,
      builder: (context) => ChromeAlert(
        title: 'Saving',
        message: 'Wait',
        content: const Text('40%'),
        cancel: 'Stop',
        onAnswer: (_) => Navigator.of(context).pop('stopped'),
      ),
    );
    await tester.pumpAndSettle();
    expectChromeText(tester, within: find.byType(ChromeAlert));
    expect(find.text('40%'), findsOneWidget);
    expect(find.byKey(const ValueKey('chrome-alert-confirm')), findsNothing);

    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    expect(find.byType(ChromeAlert), findsOneWidget);

    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(await answer, 'stopped');
  });

  testWidgets('content taller than the room scrolls between title and '
      'actions', (tester) async {
    await pumpHost(tester);
    ChromeAlert.show(
      host,
      title: 'T',
      confirm: 'OK',
      cancel: 'Cancel',
    ).ignore();
    await tester.pumpAndSettle();
    Navigator.of(host).pop();
    await tester.pumpAndSettle();
    ChromeAlert.open<void>(
      host,
      builder: (context) => ChromeAlert(
        title: 'Details',
        confirm: 'Copy',
        cancel: 'Close',
        onAnswer: (_) {},
        content: const SizedBox(height: 3000, child: Text('long')),
      ),
    ).ignore();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.byType(ChromeAlert)).height,
      lessThanOrEqualTo(tester.view.physicalSize.height),
    );
    expect(find.text('Copy'), findsOneWidget);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });

  testWidgets('actions too wide for one row stack, each across the alert, '
      'the confirming one on top', (tester) async {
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
    final alert = tester.getRect(find.byKey(const ValueKey('chrome-alert')));
    expect(cancel.top - confirm.bottom, ChromeAlert.stackedGap);
    expect(confirm.width, alert.width - 16);
    expect(cancel.width, alert.width - 16);
  });

  group('the actions with the face a phone draws', () {
    setUpAll(loadRobotoBold);

    // The words' widths in a real face (the flutter_test face is a square
    // per character, far wider than any real one).
    const face = TextStyle(
      inherit: false,
      fontFamily: alertFace,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    );

    // The row is the alert's width less its two 8 insets: the screen less
    // 64 on a phone.
    const cases = [
      // confirm, cancel, screen width, text scale, stacks
      ('Удалить чат', 'Отмена', 360.0, 1.0, false),
      ('Удалить чат', 'Отмена', 360.0, 1.3, false),
      ('Покинуть канал', 'Отмена', 360.0, 1.3, false),
      ('Delete chat', 'Cancel', 320.0, 1.3, false),
      ('Удалить чат', 'Отмена', 240.0, 1.0, true),
      ('A very long confirming action', 'A long cancel', 360.0, 1.0, true),
    ];
    for (final (confirm, cancel, screen, scale, stacks) in cases) {
      test('$confirm / $cancel at $screen × $scale: '
          '${stacks ? 'stacked' : 'one row'}', () {
        expect(
          ChromeAlert.stacksActions(
            [confirm, cancel],
            style: face,
            textScaler: TextScaler.linear(scale),
            available: screen - 64,
          ),
          stacks,
        );
      });
    }

    testWidgets('the delete question at a phone\'s width and 1.3 text: '
        'Cancel then the confirming action, in one row at the end', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(360, 740)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpHost(tester, fontFamily: alertFace);
      ChromeAlert.show(
        host,
        title: 'Удалить чат',
        message: 'Вы точно хотите удалить чат?',
        leading: const ColoredBox(color: Color(0xFF00FF00)),
        confirm: 'Удалить чат',
        cancel: 'Отмена',
      ).ignore();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.widget<Text>(find.text('Отмена')).style!.fontFamily,
        alertFace,
      );
      final alert = tester.getRect(find.byKey(const ValueKey('chrome-alert')));
      final confirm = tester.getRect(
        find.byKey(const ValueKey('chrome-alert-confirm')),
      );
      final cancel = tester.getRect(
        find.byKey(const ValueKey('chrome-alert-cancel')),
      );
      expect(confirm.top, cancel.top);
      expect(confirm.height, ChromeAlert.actionHeight);
      expect(confirm.right, alert.right - 8);
      expect(confirm.left - cancel.right, ChromeAlert.actionGap);
    });
  });
}

/// The family the Flutter SDK's Roboto Bold is registered under here: a
/// name of its own, so that the other tests in the process keep the test
/// face for `Roboto`.
const String alertFace = 'ChromeAlertTestRoboto';

/// Registers the Flutter SDK's Roboto Bold under [alertFace]; nothing when
/// the SDK's fonts are not there.
Future<void> loadRobotoBold() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final file = File('$root/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf');
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  await (FontLoader(
    alertFace,
  )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
}
