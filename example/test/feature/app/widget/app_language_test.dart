/// The app's language: the device's unless the user picks one in the
/// settings, and every open surface follows the pick at once.
library;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/l10n/app_language_setting.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_soft_keyboard.dart';
import '../../../support/test_dependencies.dart';

void main() {
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<Dependencies> pumpApp(WidgetTester tester, DemoStart start) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final keyboard = FakeSoftKeyboard();
    addTearDown(keyboard.dispose);
    final dependencies = (await tester.runAsync(createTestDependencies))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        ChatDemoApp(
          start: start,
          softKeyboard: keyboard,
          chatDataSourceLoader: () async =>
              GeneratedChatDataSource(messageCount: 20),
        ),
      ),
    );
    await settle(tester);
    return dependencies;
  }

  testWidgets('the settings switch the language, and the open page follows', (
    tester,
  ) async {
    final dependencies = await pumpApp(tester, DemoStart.chatList);
    await tester.tap(find.byKey(ChatListScreen.settingsKey));
    await settle(tester);

    final russian = find.byKey(SettingsPage.languageKey(AppLanguage.russian));
    await tester.scrollUntilVisible(
      russian,
      200,
      scrollable: find
          .descendant(
            of: find.byType(SettingsPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await settle(tester);
    expect(find.text('Language'), findsOneWidget);

    await tester.tap(russian);
    await settle(tester);

    expect(dependencies.language.language.value, AppLanguage.russian);
    expect(find.text('Язык'), findsOneWidget);
    expect(find.text('Language'), findsNothing);
  });
}
