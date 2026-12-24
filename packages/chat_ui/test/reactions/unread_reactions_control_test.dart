import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reaction_support.dart';
import 'unread_reactions_support.dart';

void main() {
  late UnreadReactionsBench bench;
  setUp(() {
    bench = UnreadReactionsBench()..server.value = 3;
    bench.source.unread[bench.chat] = {9, 20, 21};
  });

  final control = find.byType(UnreadReactionsControl);
  final readAll = find.text(ChromeStringsPresets.english.reaction.readAll);

  Future<void> show(WidgetTester tester) => tester.pumpWidget(
    reactionHost(
      SizedBox(
        width: 300,
        height: 500,
        child: Align(
          alignment: Alignment.bottomRight,
          child: UnreadReactionsControl(controller: bench.controller),
        ),
      ),
    ),
  );

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(UnreadReactionsController.confirmedFor);
    bench.dispose();
  }

  int shown(WidgetTester tester) =>
      tester.widget<ChromeCounterBadge>(find.byType(ChromeCounterBadge)).count;

  testWidgets('the real count, rolling as a side control\'s, and its name', (
    tester,
  ) async {
    await show(tester);
    expect(shown(tester), 3);
    expect(
      tester.widget<ChromeCounterBadge>(find.byType(ChromeCounterBadge)).motion,
      ChromeCounterMotion.sideControl,
    );
    expect(find.bySemanticsLabel('3 unread reactions'), findsOneWidget);
    expect(
      tester.getSize(control),
      const Size(
        UnreadReactionsControl.extent,
        UnreadReactionsControl.frameHeight,
      ),
    );
    bench.server.value = 1;
    await tester.pumpAndSettle();
    expect(shown(tester), 1);
    expect(find.bySemanticsLabel('1 unread reaction'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a burst of presses goes to the next one once', (tester) async {
    final arrived = bench.host.going = Completer<void>();
    await show(tester);
    for (var i = 0; i < 6; i++) {
      await tester.tap(control);
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(bench.source.requests, hasLength(1));
    expect(bench.host.gone, [9]);
    arrived.complete();
    await tester.pumpAndSettle();
    await tester.tap(control);
    await tester.pumpAndSettle();
    expect(bench.host.gone, [9, 9]);
    await close(tester);
  });

  testWidgets(
    'a long press opens a menu of one entry that reads them all; the lift is '
    'no press',
    (tester) async {
      await show(tester);
      await tester.longPress(control);
      await tester.pumpAndSettle();
      expect(readAll, findsOneWidget);
      expect(find.byType(ChromeIcon), findsNWidgets(2));
      expectChromeText(tester, within: find.byType(ChromeTextRoot));
      expect(bench.host.gone, isEmpty);

      await tester.tap(readAll);
      await tester.tap(readAll, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(bench.host.allReads, 1);
      expect(shown(tester), 0);
      expect(readAll, findsNothing);

      await tester.tap(control, warnIfMissed: false);
      await tester.pump();
      expect(bench.host.gone, isEmpty, reason: 'nothing left to go to');
      await close(tester);
    },
    variant: TargetPlatformVariant.mobile(),
  );

  testWidgets(
    'a secondary click opens the same menu above the control',
    (tester) async {
      await show(tester);
      await tester.tap(control, buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(readAll, findsOneWidget);
      expect(
        tester.getBottomLeft(readAll).dy,
        lessThanOrEqualTo(tester.getTopLeft(control).dy + 8),
      );
      expect(bench.host.gone, isEmpty);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(readAll, findsNothing);
      expect(bench.host.allReads, 0);
      await close(tester);
    },
    variant: TargetPlatformVariant.desktop(),
  );
}
