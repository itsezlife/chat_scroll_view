/// The app's chrome puts a text root above the navigator: a route a package
/// pushes without one of its own reads the chrome face, not the framework's
/// underlined debug style.
///
/// **Seam:** [AppChrome] as the app's builder, a bare route pushed over it,
/// read with `expectChromeText`.
library;

import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_dependencies.dart';

void main() {
  testWidgets('a bare route over the app reads the chrome face', (
    tester,
  ) async {
    final dependencies = (await tester.runAsync(createTestDependencies))!;
    addTearDown(dependencies.dispose);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorKey: navigator,
        builder: (context, child) =>
            AppChrome(dependencies: dependencies.chrome, child: child!),
        home: const SizedBox.expand(),
      ),
    );
    navigator.currentState!
        .push(
          PageRouteBuilder<void>(
            opaque: false,
            pageBuilder: (context, _, _) =>
                const Center(child: Text('a popup', key: ValueKey('popup'))),
          ),
        )
        .ignore();
    await tester.pumpAndSettle();

    expectChromeText(tester, within: find.byKey(const ValueKey('popup')));
  });
}
