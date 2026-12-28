/// The app's language: the device's unless the user picks one in the
/// settings, and every open surface follows the pick at once.
library;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/l10n/app_language.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_label.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/synced_chat_list.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

void main() {
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<Dependencies> pumpApp(
    WidgetTester tester,
    StartDestination start,
  ) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(
        accountSync: start == StartDestination.chatList,
      ),
    ))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        App(
          start: start,
          softKeyboard: keyboard,
          chats: ChatRepository$Lab(
            dependencies.chat,
            source: () async => GeneratedChatDataSource(messageCount: 20),
          ),
        ),
      ),
    );
    if (start == StartDestination.chatList) await SyncedChatList.load(tester);
    await settle(tester);
    return dependencies;
  }

  testWidgets('the settings switch the language, and the open page follows', (
    tester,
  ) async {
    final dependencies = await pumpApp(tester, StartDestination.chatList);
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

    expect(dependencies.language.value.value, AppLanguage.russian);
    expect(find.text('Язык'), findsOneWidget);
    expect(find.text('Language'), findsNothing);
  });

  testWidgets('the chat, its header menu, its message menu and the settings '
      'speak the language picked', (tester) async {
    final dependencies = await pumpApp(tester, StartDestination.chat);

    // The words of each surface, opened one after another and closed.
    Future<void> expectSpoken(AppLocalizations spoken) async {
      // The header.
      expect(
        find.descendant(
          of: find.byType(ChatHeader),
          matching: find.text(spoken.chatFallbackTitle),
        ),
        findsOneWidget,
      );

      // The message menu.
      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        mouse.down(
          tester.getCenter(find.byType(MessageBubble).last),
          buttons: kSecondaryButton,
        ),
      );
      await tester.sendEventToBinding(mouse.up());
      await settle(tester);
      expect(find.text(MessageMenuLabel.copy.text(spoken)), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);

      // A chrome menu.
      await tester.tap(find.byKey(ChatHeader.menuKey));
      await settle(tester);
      expect(find.text(spoken.pageDebugTools), findsOneWidget);
      await tester.tap(find.byKey(ChromeMenuRow.keyOf('settings')));
      await settle(tester);

      // The settings.
      expect(find.text(spoken.pageSettings), findsOneWidget);
      expect(find.text(spoken.settingsMessagesSection), findsOneWidget);
      await tester.tap(find.byKey(SettingsPage.backKey));
      await settle(tester);
    }

    await expectSpoken(TestL10n.en);
    await tester.runAsync(() => dependencies.language.set(AppLanguage.russian));
    await settle(tester);
    await expectSpoken(TestL10n.ru);
  });
}
