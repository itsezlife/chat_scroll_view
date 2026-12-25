import 'dart:async';

import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notification_access.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/widget/notification_suggestion.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/notification_access_port_fake.dart';

void main() {
  late NotificationAccessPort$Fake access;

  setUp(() => access = NotificationAccessPort$Fake());

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeTextRoot(child: NotificationSuggestion(access: access)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final row = find.byKey(NotificationSuggestion.rowKey);

  testWidgets('it asks from a click and goes once answered; a burst of '
      'clicks shows one prompt', (tester) async {
    await pump(tester);
    expect(row, findsOneWidget);
    expectChromeText(tester);

    access.prompt = Completer<void>();
    for (var i = 0; i < 3; i++) {
      await tester.tap(row);
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(row, findsOneWidget, reason: 'the prompt is up');
    access.prompt!.complete();
    await tester.pumpAndSettle();

    expect(access.requests, 1);
    expect(row, findsNothing);
  });

  testWidgets('it does not show when the platform cannot ask', (tester) async {
    access.state = NotificationAccess.blocked;
    await pump(tester);

    expect(row, findsNothing);
  });
}
