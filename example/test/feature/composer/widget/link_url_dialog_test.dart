/// The link URL box: a chrome alert on the box layer holding a field, whose
/// trimmed text is the result.
library;

import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/link_url_dialog.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<Future<String?>> open(
    WidgetTester tester, {
    String? clipboard,
    String? currentUrl,
  }) async {
    late BuildContext host;
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: ChromeStringsScope(
          strings: ChromeStringsPresets.english,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) {
                host = context;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );
    final result = LinkUrlDialog.show(
      host,
      clipboardText: () async => clipboard,
      currentUrl: currentUrl,
    );
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('opens as a chrome alert, not a stock dialog', (tester) async {
    await open(tester);

    expect(find.byType(ChromeAlert), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    expectChromeText(tester, within: find.byType(ChromeAlert));
  });

  testWidgets('OK answers the trimmed text', (tester) async {
    final result = await open(tester);

    await tester.enterText(find.byType(TextField), '  https://a.test  ');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(await result, 'https://a.test');
    expect(find.byType(ChromeAlert), findsNothing);
  });

  testWidgets('a blank field and a cancel answer none', (tester) async {
    var result = await open(tester);
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(await result, isNull);

    result = await open(tester, currentUrl: 'https://b.test');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await result, isNull);
  });

  testWidgets('the Paste chip fills the field from the clipboard', (
    tester,
  ) async {
    final result = await open(tester, clipboard: 'https://c.test');

    await tester.tap(find.text('Paste'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(await result, 'https://c.test');
  });
}
