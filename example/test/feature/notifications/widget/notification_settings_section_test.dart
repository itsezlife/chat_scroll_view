import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notification_access.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/widget/notification_settings_section.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Access implements NotificationAccessPort {
  NotificationAccess state = NotificationAccess.askable;
  int requests = 0;
  int settingsOpened = 0;

  @override
  Future<NotificationAccess> access() async => state;

  @override
  Future<NotificationAccess> request() async {
    requests++;
    return state = NotificationAccess.granted;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
}

void main() {
  late NotificationSettingsStore store;
  late _Access access;

  Future<void> pump(WidgetTester tester) async {
    store = (await tester.runAsync(
      () => NotificationSettingsStore.load(
        FakeKeyValueStore(),
        account: AccountCacheOwner.demo,
        defaults: NotificationPolicy.android.defaults,
      ),
    ))!;
    addTearDown(store.dispose);
    access = _Access();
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

  testWidgets('two taps on reset ask once', (tester) async {
    await pump(tester);
    final row = find.byKey(NotificationSettingsSections.resetKey);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();

    tester.widget<SettingsRow>(row).onTap!
      ..call()
      ..call();
    await tester.pumpAndSettle();
    expect(find.byType(ChromeAlert, skipOffstage: false), findsOneWidget);
  });
}
