/// The screen under a chrome sheet takes a tap on the first frame after the
/// sheet's close has settled: nothing of the sheet (its route, its barrier)
/// outlives its close.
///
/// **Seams:** [ChromeSheetRoute.show] over a page that counts its taps; the
/// sheet closed by a pull through its drag sink, by a pop, and by a tap on
/// its barrier; and [ChromeBoxLayer.open], closed by a pop.
library;

import 'dart:async';

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const frame = Duration(microseconds: 16667);
  const close = Duration(milliseconds: 250);
  const sheetKey = ValueKey('sheet');
  late BuildContext home;
  late ChromeSheetDragSink sink;
  late int taps;

  Future<void> pumpHome(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    taps = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(400, 800)),
          child: ChromeThemeScope(
            palette: const ChromePalette.light(),
            child: Navigator(
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (context, _, _) {
                  home = context;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => taps++,
                    child: const SizedBox.expand(),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> openSheet(WidgetTester tester) async {
    unawaited(
      ChromeSheetRoute.show<void>(
        home,
        opening: const ChromeSheetOpening.slide(
          open: Duration(milliseconds: 400),
          close: close,
        ),
        barrierColor: const Color(0x33000000),
        drag: const ChromeSheetDragSpec(
          dismissDistance: 50,
          dismissVelocity: 3500,
          springBack: close,
        ),
        builder: (context) {
          sink = ChromeSheetDrag.maybeOf(context)!;
          return const SizedBox(key: sheetKey, height: 300);
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(sheetKey), findsOneWidget);
  }

  /// Pumps the close through to its end, then one frame, and taps the page.
  Future<void> expectTapAfterClose(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(close);
    await tester.pump(frame);
    await tester.tapAt(const Offset(200, 100));
    expect(taps, 1, reason: 'the tap reached the page');
    expect(find.byKey(sheetKey), findsNothing);
  }

  group('a chrome sheet', () {
    testWidgets('closed by a pull', (tester) async {
      await pumpHome(tester);
      await openSheet(tester);
      sink
        ..start()
        ..take(80);
      expect(sink.release(0), isTrue);
      await expectTapAfterClose(tester);
    });

    testWidgets('closed by a pop', (tester) async {
      await pumpHome(tester);
      await openSheet(tester);
      Navigator.of(home).pop();
      await expectTapAfterClose(tester);
    });

    testWidgets('closed by a tap on its barrier', (tester) async {
      await pumpHome(tester);
      await openSheet(tester);
      await tester.tapAt(const Offset(200, 100));
      expect(taps, 0, reason: 'the barrier took the tap');
      await expectTapAfterClose(tester);
    });
  });

  testWidgets('a box layer closed by a pop', (tester) async {
    await pumpHome(tester);
    unawaited(
      ChromeBoxLayer.open<void>(
        home,
        barrierColor: const Color(0x7F000000),
        transitionDuration: close,
        builder: (_) => const SizedBox(key: sheetKey, width: 200, height: 200),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(sheetKey), findsOneWidget);
    Navigator.of(home).pop();
    await expectTapAfterClose(tester);
  });
}
