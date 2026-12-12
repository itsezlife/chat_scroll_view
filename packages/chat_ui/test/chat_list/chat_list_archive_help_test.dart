import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The archive's help sheet: its words, "Got it" once in a burst, a pull
/// down closing it.
void main() {
  final strings = ChromeStringsPresets.english.chatList.archive.help;

  Widget host(Widget child) => MaterialApp(
    builder: (context, navigator) => ChromeThemeScope(
      palette: const ChromePalette.light(),
      child: ChromeStringsScope(
        strings: ChromeStringsPresets.english,
        child: navigator!,
      ),
    ),
    home: Scaffold(body: child),
  );

  Future<int Function()> pumpOpener(WidgetTester tester) async {
    var closed = 0;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              await ChatListArchiveHelp.show(context);
              closed++;
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return () => closed;
  }

  testWidgets('reads what the archive is; "Got it" closes it once', (
    tester,
  ) async {
    final closed = await pumpOpener(tester);
    for (final text in [
      strings.title,
      strings.subtitle,
      strings.archivedTitle,
      strings.archivedText,
      strings.hidingTitle,
      strings.hidingText,
      strings.done,
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expectChromeText(tester, within: find.byType(ChatListArchiveHelp));
    // A burst of taps closes once.
    final done = find.byKey(ChatListArchiveHelp.doneKey);
    await tester.tap(done);
    await tester.tap(done, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(ChatListArchiveHelp), findsNothing);
    expect(closed(), 1);
  });

  testWidgets('a pull down closes it', (tester) async {
    final closed = await pumpOpener(tester);
    await tester.drag(find.text(strings.title), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(find.byType(ChatListArchiveHelp), findsNothing);
    expect(closed(), 1);
  });
}
