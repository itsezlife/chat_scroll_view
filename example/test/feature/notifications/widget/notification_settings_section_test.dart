import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/router/app_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/widget/notification_settings_section.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_notification_access.dart';

void main() {
  late NotificationSettingsStore store;
  late NotificationAccessPort$Fake access;

  Future<void> pump(WidgetTester tester) async {
    store = (await tester.runAsync(
      () => NotificationSettingsStore.load(
        FakeKeyValueStore(),
        defaults: NotificationPolicy.android.defaults,
      ),
    ))!;
    addTearDown(store.dispose);
    access = NotificationAccessPort$Fake();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: child!,
        ),
        home: Material(
          child: ChromeTextRoot(
            child: ListView(
              children: [
                NotificationSettingsSections(
                  store: store,
                  policy: NotificationPolicy.android,
                  access: access,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a kind\'s switch turns its notifications off', (tester) async {
    await pump(tester);

    await tester.tap(
      find.descendant(
        of: find.byKey(NotificationSettingsSections.kindKey(ChatKind.group)),
        matching: find.byType(Switch),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      store.value.value.forKind(ChatKind.group).enabledAt(DateTime.now()),
      isFalse,
    );
    expect(find.text('Off'), findsOneWidget);
    expectChromeText(tester);
  });

  testWidgets('a kind\'s sheet turns its preview off', (tester) async {
    await pump(tester);

    await tester.tap(
      find.byKey(NotificationSettingsSections.kindKey(ChatKind.channel)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(NotificationSettingsSections.previewKey), findsOneWidget);
    expectChromeText(
      tester,
      within: find.byKey(NotificationSettingsSections.previewKey),
    );

    await tester.tap(find.byKey(NotificationSettingsSections.previewKey));
    await tester.pumpAndSettle();

    expect(store.value.value.forKind(ChatKind.channel).preview, isFalse);
  });

  testWidgets('the permission row asks, and goes once granted', (tester) async {
    await pump(tester);
    expect(
      find.byKey(NotificationSettingsSections.permissionKey),
      findsOneWidget,
    );

    await tester.tap(find.byKey(NotificationSettingsSections.permissionKey));
    await tester.pumpAndSettle();

    expect(access.requests, 1);
    expect(
      find.byKey(NotificationSettingsSections.permissionKey),
      findsNothing,
    );
  });

  testWidgets('reset asks first, then puts every setting back', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(NotificationSettingsSections.inAppSoundKey));
    await tester.pumpAndSettle();
    expect(store.value.value.inApp.sound, isFalse);

    await tester.ensureVisible(
      find.byKey(NotificationSettingsSections.resetKey),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(NotificationSettingsSections.resetKey));
    await tester.pumpAndSettle();
    expect(find.byType(ChromeAlert), findsOneWidget);
    expectChromeText(tester, within: find.byType(ChromeAlert));

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    expect(store.value.value, NotificationPolicy.android.defaults);
  });

  testWidgets('a burst of taps asks one question, opens one sheet', (
    tester,
  ) async {
    await pump(tester);
    // Handlers called twice in a frame: the pointer's second tap would not
    // reach the row under a route on its way.
    void burst(Key key) {
      final onTap = tester.widget<SettingsRow>(_rowOf(key)).onTap!;
      onTap();
      onTap();
    }

    burst(NotificationSettingsSections.kindKey(ChatKind.group));
    await tester.pumpAndSettle();
    expect(find.byType(AppSheet), findsOneWidget);
    Navigator.of(tester.element(find.byType(AppSheet))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(AppSheet), findsNothing);

    await tester.scrollUntilVisible(
      find.byKey(NotificationSettingsSections.resetKey),
      200,
    );
    burst(NotificationSettingsSections.resetKey);
    await tester.pumpAndSettle();
    expect(find.byType(ChromeAlert), findsOneWidget);
  });
}

Finder _rowOf(Key key) => find.descendant(
  of: find.byKey(key),
  matching: find.byType(SettingsRow),
  matchRoot: true,
);
