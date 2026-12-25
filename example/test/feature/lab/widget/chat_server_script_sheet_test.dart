import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/router/app_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/chat_server_script_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_account.dart';

void main() {
  const chat = ChatId('c1');
  late ChatServer$Fake server;

  setUp(
    () =>
        server = ChatServer$Fake(seed: TestAccount.seed)..open(chat, nextId: 0),
  );
  tearDown(() => server.dispose());

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(800, 1600),
    double ratio = 1,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    tester.view.padding = FakeViewPadding(top: 32 * ratio, bottom: 24 * ratio);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: MaterialApp(
          home: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => ChatServerScriptSheet.show(
                  context,
                  server: server,
                  chatId: chat,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('reads the chrome face', (tester) async {
    await open(tester);
    expectChromeText(tester, within: find.byType(ChatServerScriptSheet));
  });

  testWidgets("a script's button arms it for the chat's next send", (
    tester,
  ) async {
    await open(tester);

    await tester.tap(
      find.byKey(ChatServerScriptSheet.scriptKey(ChatServerScript.conflict)),
    );
    await tester.pumpAndSettle();

    expect(server.armedOf(chat), ChatServerScript.conflict);
    expect(find.byType(ChatServerScriptSheet), findsNothing);
  });

  testWidgets('a peer posts now', (tester) async {
    await open(tester);

    await tester.tap(find.byKey(ChatServerScriptSheet.peerNowKey));
    await tester.pumpAndSettle();

    expect(server.nextIdOf(chat), 1);
  });

  for (final textScale in [1.0, 1.3, 2.0])
    testWidgets('on a phone (412 x 915) at text scale $textScale the sheet '
        'scrolls: nothing overflows and the last option is reached and '
        'tapped', (tester) async {
      await open(
        tester,
        size: const Size(412, 915),
        ratio: 2.625,
        textScale: textScale,
      );
      expect(tester.takeException(), isNull, reason: 'no overflow');

      expect(
        tester.getRect(find.byType(AppSheet)).top,
        greaterThanOrEqualTo(32),
        reason: 'below the status bar',
      );
      expect(
        tester.getRect(find.byType(AppSheet)).bottom,
        915,
        reason: 'on the bottom edge',
      );

      await tester.scrollUntilVisible(
        find.byKey(ChatServerScriptSheet.peerNowKey),
        100,
        scrollable: find.descendant(
          of: find.byType(AppSheet),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(find.byKey(ChatServerScriptSheet.peerNowKey));
      await tester.pumpAndSettle();

      expect(server.nextIdOf(chat), 1);
      expect(find.byType(ChatServerScriptSheet), findsNothing);
    });

  testWidgets("the hold script's button arms the held answer", (tester) async {
    await open(tester);

    await tester.tap(
      find.byKey(ChatServerScriptSheet.scriptKey(ChatServerScript.holdAnswer)),
    );
    await tester.pumpAndSettle();

    expect(server.armedOf(chat), ChatServerScript.holdAnswer);
  });

  testWidgets('a clock offset choice sets the server clock and keeps the '
      'sheet open', (tester) async {
    await open(tester);
    const behind = Duration(minutes: -5);

    await tester.tap(find.byKey(ChatServerScriptSheet.clockOffsetKey(behind)));
    await tester.pumpAndSettle();

    expect(server.clockOffset.value, behind);
    expect(find.byType(ChatServerScriptSheet), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(ChatServerScriptSheet.clockOffsetKey(behind)),
          )
          .selected,
      isTrue,
    );
  });
}
