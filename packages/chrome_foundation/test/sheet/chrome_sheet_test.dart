/// A chrome sheet closes on a pull down by default: from its body (short
/// content, and tall content that scrolls back to its top first) and from
/// its header; a short pull springs back; a sheet opened with
/// `draggable: false` stays put.
///
/// **Seams:** [ChromeSheetRoute.show] with no drag argument over a
/// [ChromeSheet] (and [ChromeSheet.builder]), driven by real drags.
library;

import 'dart:async';

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const sheetKey = ValueKey('sheet');
  const title = 'Sheet title';
  late BuildContext home;

  Future<void> pumpHome(WidgetTester tester, {double keyboard = 0}) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData(
            size: const Size(400, 800),
            viewInsets: EdgeInsets.only(bottom: keyboard),
          ),
          child: ChromeThemeScope(
            palette: const ChromePalette.light(),
            child: Navigator(
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (context, _, _) {
                  home = context;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget rows(int count) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < count; i++)
        SizedBox(height: 50, child: Text('Row $i')),
    ],
  );

  Future<void> open(
    WidgetTester tester, {
    int count = 3,
    bool draggable = true,
    bool builder = false,
  }) async {
    Widget sheet(BuildContext context) => builder
        ? ChromeSheet.builder(
            key: sheetKey,
            header: const Text(title),
            builder: (context, physics) => ListView.builder(
              physics: physics,
              shrinkWrap: true,
              itemCount: count,
              itemBuilder: (context, i) =>
                  SizedBox(height: 50, child: Text('Row $i')),
            ),
          )
        : ChromeSheet(
            key: sheetKey,
            grabHandle: true,
            header: const Text(title),
            child: rows(count),
          );
    const opening = ChromeSheetOpening.slide(
      open: Duration(milliseconds: 300),
      close: Duration(milliseconds: 200),
    );
    // The default is what is under test: no drag argument unless opting out.
    unawaited(
      draggable
          ? ChromeSheetRoute.show<void>(home, opening: opening, builder: sheet)
          : ChromeSheetRoute.show<void>(
              home,
              opening: opening,
              draggable: false,
              builder: sheet,
            ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(sheetKey), findsOneWidget);
  }

  double top(WidgetTester tester) => tester.getRect(find.byKey(sheetKey)).top;

  ScrollPosition position(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable)).position;

  testWidgets('reads the chrome face', (tester) async {
    await pumpHome(tester);
    await open(tester);
    expectChromeText(tester, within: find.byKey(sheetKey));
  });

  testWidgets('sits on a raised keyboard', (tester) async {
    await pumpHome(tester, keyboard: 300);
    await open(tester);
    expect(tester.getRect(find.byKey(sheetKey)).bottom, 500);
  });

  testWidgets('a pull from a short body closes it', (tester) async {
    await pumpHome(tester);
    await open(tester);
    await tester.drag(find.text('Row 1'), const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(find.byKey(sheetKey), findsNothing);
  });

  testWidgets('a pull from the header closes it', (tester) async {
    await pumpHome(tester);
    await open(tester);
    await tester.drag(find.text(title), const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(find.byKey(sheetKey), findsNothing);
  });

  testWidgets('a scrolled tall body scrolls back to its top, then pulls', (
    tester,
  ) async {
    await pumpHome(tester);
    await open(tester, count: 40);
    final rest = top(tester);
    expect(rest, ChromeSheet.topGap, reason: 'tall content fills the room');
    await tester.drag(find.text('Row 2'), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(position(tester).pixels, greaterThan(250));
    final scrolled = position(tester).pixels;

    final gesture = await tester.startGesture(const Offset(200, 400));
    for (var i = 0; i < 20; i++) {
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    // 400 px down: the content's scroll back took the first [scrolled] of
    // them (less the slop), so the sheet moved by the rest only.
    expect(position(tester).pixels, 0);
    expect(top(tester) - rest, inInclusiveRange(1, 400 - scrolled));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byKey(sheetKey), findsNothing);
  });

  testWidgets('a push back up gives the pull back before scrolling', (
    tester,
  ) async {
    await pumpHome(tester);
    await open(tester, count: 40);
    final rest = top(tester);
    final gesture = await tester.startGesture(const Offset(200, 400));
    for (var i = 0; i < 5; i++) {
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(top(tester), greaterThan(rest));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(top(tester), rest);
    expect(position(tester).pixels, greaterThan(0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byKey(sheetKey), findsOneWidget);
  });

  testWidgets('a short slow pull springs back', (tester) async {
    await pumpHome(tester);
    await open(tester);
    final rest = top(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Row 1')),
    );
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, 4));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(top(tester), greaterThan(rest));
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byKey(sheetKey), findsOneWidget);
    expect(top(tester), rest);
  });

  testWidgets('a pull from a builder body closes it', (tester) async {
    await pumpHome(tester);
    await open(tester, builder: true);
    await tester.drag(find.text('Row 1'), const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(find.byKey(sheetKey), findsNothing);
  });

  testWidgets('an opted-out sheet does not move', (tester) async {
    await pumpHome(tester);
    await open(tester, draggable: false);
    final rest = top(tester);
    for (final from in [find.text('Row 1'), find.text(title)]) {
      final gesture = await tester.startGesture(tester.getCenter(from));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, 30));
        await tester.pump(const Duration(milliseconds: 16));
        expect(top(tester), rest);
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byKey(sheetKey), findsOneWidget);
    }
  });
}
