/// The screen under a pack sheet takes a tap on the first frame after the
/// sheet's close has settled: nothing of the sheet (its route, its barrier)
/// outlives its close, in either arrangement.
///
/// **Seam:** [PackSheet.show] over a page that counts its taps, the sheet
/// closed by a pop (its close button's and the back key's path) and by a
/// tap on its barrier.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_pages/panel_pages.dart';
import 'package:panel_shell/panel_shell.dart';
import 'package:panel_shell/testing.dart';

void main() {
  const frame = Duration(microseconds: 16667);
  const sheet = Key('sheet');
  late BuildContext home;
  late int taps;

  Future<void> pumpHome(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    taps = 0;
    return tester.pumpWidget(
      PanelShellTestScope(
        size: const Size(400, 800),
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
    );
  }

  Future<void> open(WidgetTester tester, PanelArrangement arrangement) async {
    unawaited(
      PackSheet.show(
        home,
        arrangement: arrangement,
        builder: (_) => const SizedBox(key: sheet, height: 200),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(sheet), findsOneWidget);
  }

  Future<void> expectTapAfterClose(
    WidgetTester tester,
    PanelArrangement arrangement,
  ) async {
    await tester.pump();
    await tester.pump(switch (arrangement) {
      PanelArrangement.touch => PackSheet.closeDuration,
      PanelArrangement.pointer => PackSheet.boxFade,
    });
    await tester.pump(frame);
    await tester.tapAt(const Offset(200, 5));
    expect(taps, 1, reason: 'the tap reached the page');
    expect(find.byKey(sheet), findsNothing);
  }

  for (final arrangement in PanelArrangement.values) {
    group('under ${arrangement.name}', () {
      testWidgets('closed by a pop', (tester) async {
        await pumpHome(tester);
        await open(tester, arrangement);
        await Navigator.maybePop(home);
        await expectTapAfterClose(tester, arrangement);
      });

      testWidgets('closed by a tap on its barrier', (tester) async {
        await pumpHome(tester);
        await open(tester, arrangement);
        await tester.tapAt(const Offset(200, 5));
        expect(taps, 0, reason: 'the barrier took the tap');
        await expectTapAfterClose(tester, arrangement);
      });
    });
  }
}
