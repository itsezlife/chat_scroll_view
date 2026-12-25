/// The chat's header in the app: the more-options menu opens the chat's
/// debug tools, each one tap away; the settings open from the chat list
/// and the menu, and what they change is kept and shows in the chat.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_search_field.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/debug_tools_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/capabilities_switcher_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/chat_debug_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/chat_server_script_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/outbox_debug_panel.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/save_debug_panel.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_ui/chat_ui.dart' show ChatListFilterTabs;
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeMenuRow;
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' show ChatFilterId;
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/synced_chat_list.dart';
import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SoftKeyboardPort$Fake keyboard;
  late FakeKeyValueStore storage;

  setUp(() {
    keyboard = SoftKeyboardPort$Fake();
    storage = FakeKeyValueStore();
  });
  tearDown(() async => keyboard.dispose());

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<Dependencies> pumpApp(
    WidgetTester tester, {
    StartDestination start = StartDestination.chat,
    Size size = const Size(412, 915),
  }) async {
    // A phone's window.
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(
        storage: storage,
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
            source: () async => GeneratedChatDataSource(messageCount: 60),
          ),
        ),
      ),
    );
    if (start == StartDestination.chatList) await SyncedChatList.load(tester);
    await settle(tester);
    return dependencies;
  }

  Future<void> openMenuRow(WidgetTester tester, String id) async {
    await tester.tap(find.byKey(ChatHeader.menuKey));
    await settle(tester);
    await tester.tap(find.byKey(ChromeMenuRow.keyOf(id)));
    await settle(tester);
  }

  Future<void> openTool(WidgetTester tester, String id) async {
    await openMenuRow(tester, 'debug');
    expect(find.byType(ChatDebugSheet), findsOneWidget);
    await tester.tap(find.byKey(ChatDebugSheet.toolKey(id)));
    await settle(tester);
    expect(
      find.byType(ChatDebugSheet),
      findsNothing,
      reason: 'the tool takes the sheet’s place',
    );
  }

  testWidgets('the header holds the chat and no debug buttons', (tester) async {
    await pumpApp(tester);

    expect(find.byType(ChatHeader), findsOneWidget);
    expect(find.text('Chat'), findsOneWidget);
    expect(find.byKey(ChatHeader.menuKey), findsOneWidget);
    expect(find.byKey(ChatServerScriptSheet.openKey), findsNothing);
    expect(find.byKey(OutboxDebugPanel.openKey), findsNothing);
    expect(find.byKey(SaveDebugPanel.openKey), findsNothing);
    // The chat is the app's first page: nothing to go back to.
    expect(find.byKey(ChatHeader.backKey), findsNothing);
    expectChromeText(tester, within: find.byType(ChatHeader));
  });

  testWidgets('the debug sheet lists every tool in the chrome text', (
    tester,
  ) async {
    await pumpApp(tester);

    await openMenuRow(tester, 'debug');

    for (final id in [
      ChatDebugToolId.fakeServer,
      ChatDebugToolId.outbox,
      ChatDebugToolId.chatRights,
      ChatDebugToolId.saves,
    ]) {
      expect(
        find.byKey(ChatDebugSheet.toolKey(id)),
        findsOneWidget,
        reason: id,
      );
    }
    expectChromeText(tester, within: find.byType(ChatDebugSheet));
  });

  testWidgets("the fake server's row opens its scripts", (tester) async {
    // The scripts' sheet is taller than a phone.
    await pumpApp(tester, size: const Size(412, 1600));

    await openTool(tester, ChatDebugToolId.fakeServer);

    expect(find.byType(ChatServerScriptSheet), findsOneWidget);
  });

  testWidgets("the outbox's row opens its panel on the chat", (tester) async {
    final dependencies = await pumpApp(tester);

    await openTool(tester, ChatDebugToolId.outbox);

    final panel = tester.widget<OutboxDebugPanel>(
      find.byType(OutboxDebugPanel),
    );
    expect(panel.chatId, 'chat');
    expect(
      panel.actions,
      same((dependencies.lab.debugTools! as DebugTools$Lab).outboxActions),
    );
  });

  testWidgets("the chat rights' row opens the switcher", (tester) async {
    await pumpApp(tester);

    await openTool(tester, ChatDebugToolId.chatRights);

    expect(find.byType(CapabilitiesSwitcherSheet), findsOneWidget);
  });

  testWidgets("the saves' row opens their panel", (tester) async {
    await pumpApp(tester);

    await openTool(tester, ChatDebugToolId.saves);

    expect(find.byType(SaveDebugPanel), findsOneWidget);
  });

  testWidgets("the menu's settings row opens the settings", (tester) async {
    await pumpApp(tester);

    await openMenuRow(tester, 'settings');

    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('the corners moved in the settings are kept and round the '
      "chat's bubbles; back leaves the chat", (tester) async {
    final dependencies = await pumpApp(
      tester,
      start: StartDestination.chatList,
    );

    await tester.tap(find.byKey(ChatListScreen.settingsKey));
    await settle(tester);
    expect(find.byType(SettingsPage), findsOneWidget);
    expectChromeText(tester, within: find.byType(SettingsPage));

    // The slider's start is 0: drag its thumb all the way there.
    final slider = find.descendant(
      of: find.byKey(SettingsPage.cornersKey),
      matching: find.byType(Slider),
    );
    await tester.drag(slider, const Offset(-2000, 0));
    await settle(tester);
    expect(dependencies.chatStores.messages.corners.value.value, 0);
    final stored = await tester.runAsync(
      () => storage.read('chat_settings', 'message_corners'),
    );
    expect(stored?.value, '0');

    await tester.tap(find.byKey(SettingsPage.backKey));
    await settle(tester);
    await tester.tap(SyncedChatList.row(BundledAccount.chats.first.id));
    await settle(tester);

    final chat = find.byType(ChatScrollView);
    expect(chat, findsOneWidget);
    expect(ChatScrollTheme.messageOf(tester.element(chat)).bubbleRadius, 0);

    await tester.tap(find.byKey(ChatHeader.backKey));
    await settle(tester);
    expect(find.byType(ChatScreen), findsNothing);
  });

  testWidgets('the large emoji switch is kept', (tester) async {
    final dependencies = await pumpApp(
      tester,
      start: StartDestination.chatList,
    );
    expect(dependencies.chatStores.messages.largeEmoji.value.value, isTrue);

    await tester.tap(find.byKey(ChatListScreen.settingsKey));
    await settle(tester);
    await tester.tap(find.byKey(SettingsPage.largeEmojiKey));
    await settle(tester);

    expect(dependencies.chatStores.messages.largeEmoji.value.value, isFalse);
  });

  testWidgets('a burst of taps on the settings button opens one page', (
    tester,
  ) async {
    await pumpApp(tester, start: StartDestination.chatList);

    final button = find.byKey(ChatListScreen.settingsKey);
    for (var i = 0; i < 4; i++) {
      await tester.tap(button, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await settle(tester);

    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('the settings and the chat list fit a phone at a large text '
      'scale', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpApp(
      tester,
      start: StartDestination.chatList,
      size: const Size(360, 640),
    );
    await SyncedChatList.until(
      tester,
      'the folder tabs',
      () => find
          .byKey(
            ChatListFilterTabs.tabKey(
              const ChatListScope.filter(ChatFilterId(2)),
            ),
          )
          .evaluate()
          .isNotEmpty,
    );
    await settle(tester);
    expect(tester.takeException(), isNull);
    expectChromeText(tester, within: find.byType(ChatListScreen));

    await tester.tap(find.byKey(ChatListScreen.settingsKey));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  // --- The header's modes and the back -------------------------------------

  Future<void> openChat(WidgetTester tester) async {
    await pumpApp(tester, start: StartDestination.chatList);
    await tester.tap(SyncedChatList.row(BundledAccount.chats.first.id));
    await settle(tester);
    expect(find.byType(ChatScreen), findsOneWidget);
  }

  ChatScrollView chatView(WidgetTester tester) =>
      tester.widget<ChatScrollView>(find.byType(ChatScrollView));

  Future<void> systemBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  testWidgets('the search opens in the header with the panel in place of '
      'the composer; in it a back lowers the keyboard, the next ends the '
      'search where the chat stands, and only the one after leaves', (
    tester,
  ) async {
    await openChat(tester);

    await tester.tap(find.byKey(ChatHeader.searchKey));
    await settle(tester);
    expect(find.byType(ChatSearchField), findsOneWidget);
    expect(find.byType(ChatSearchPanel), findsOneWidget);
    expectChromeText(tester, within: find.byType(ChatHeader));

    keyboard.rest(300);
    await settle(tester);
    final anchor = chatView(tester).controller.anchorMessageId;

    await systemBack(tester);
    expect(keyboard.hideCount, 1, reason: 'the keyboard goes first');
    expect(find.byType(ChatSearchField), findsOneWidget);

    keyboard.rest(0);
    await settle(tester);
    await systemBack(tester);
    expect(find.byType(ChatSearchField), findsNothing);
    expect(find.byType(ChatSearchPanel), findsNothing);
    expect(find.byType(ChatScreen), findsOneWidget);
    expect(chatView(tester).controller.anchorMessageId, anchor);

    await systemBack(tester);
    expect(find.byType(ChatScreen), findsNothing);
  });

  testWidgets("the search's back in the header ends the search, keyboard "
      'and all; the next leaves', (tester) async {
    await openChat(tester);
    await tester.tap(find.byKey(ChatHeader.searchKey));
    await settle(tester);
    keyboard.rest(300);
    await settle(tester);

    await tester.tap(find.byKey(ChatHeader.backKey));
    await settle(tester);
    expect(find.byType(ChatSearchField), findsNothing);
    expect(find.byType(ChatScreen), findsOneWidget);

    keyboard.rest(0);
    await settle(tester);
    await tester.tap(find.byKey(ChatHeader.backKey));
    await settle(tester);
    expect(find.byType(ChatScreen), findsNothing);
  });

  testWidgets('a back ends the message selection before the chat: the '
      'system back and the header X alike', (tester) async {
    await openChat(tester);
    final view = chatView(tester);
    final selection = view.selectionController!;
    final newest = view.dataSource.newestKnownId!;

    selection.startSelection(newest);
    await settle(tester);
    expect(find.byKey(ChatHeader.countKey), findsOneWidget);
    expectChromeText(tester, within: find.byType(ChatHeader));

    await systemBack(tester);
    expect(selection.isSelectionMode, isFalse);
    expect(find.byType(ChatScreen), findsOneWidget);

    selection.startSelection(newest);
    await settle(tester);
    await tester.tap(find.byKey(ChatHeader.backKey));
    await settle(tester);
    expect(selection.isSelectionMode, isFalse);
    expect(find.byType(ChatScreen), findsOneWidget);
  });

  testWidgets('a selection over the search ends first, then the search', (
    tester,
  ) async {
    await openChat(tester);
    await tester.tap(find.byKey(ChatHeader.searchKey));
    await settle(tester);
    final view = chatView(tester);
    view.selectionController!.startSelection(view.dataSource.newestKnownId!);
    await settle(tester);
    expect(find.byKey(ChatHeader.countKey), findsOneWidget);

    await systemBack(tester);
    expect(view.selectionController!.isSelectionMode, isFalse);
    expect(find.byType(ChatSearchField), findsOneWidget);

    await systemBack(tester);
    expect(find.byType(ChatSearchField), findsNothing);
    expect(find.byType(ChatScreen), findsOneWidget);
  });

  testWidgets('a back with the menu open closes the menu, not the chat', (
    tester,
  ) async {
    await openChat(tester);
    await tester.tap(find.byKey(ChatHeader.menuKey));
    await settle(tester);
    expect(find.byKey(ChromeMenuRow.keyOf('settings')), findsOneWidget);
    expectChromeText(
      tester,
      within: find.byKey(ChromeMenuRow.keyOf('settings')),
    );

    await systemBack(tester);
    expect(find.byKey(ChromeMenuRow.keyOf('settings')), findsNothing);
    expect(find.byType(ChatScreen), findsOneWidget);
  });

  testWidgets('a burst of taps on search opens one search', (tester) async {
    await openChat(tester);

    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(ChatHeader.searchKey), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await settle(tester);

    expect(find.byType(ChatSearchField), findsOneWidget);
    await systemBack(tester);
    expect(find.byType(ChatSearchField), findsNothing);
    expect(find.byType(ChatScreen), findsOneWidget);
  });
}
