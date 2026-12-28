/// The chat list's folders in the app: the tabs over the list at launch
/// (the demo's "Personal" and "Unread"), paging by a tab and by a swipe,
/// back to "All chats", a tab's menu and its edit mode, "Add to folder"
/// from the selection, the folders' page from the settings (a preset, a
/// rename, a delete) and the contacts' page.
///
/// **Seam:** the app's own initialization with account sync on, the chat
/// list screen it opens on, and the demo server's update log behind it.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatListPages, ChatListScope;
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_folders_page.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/contacts/widget/contacts_page.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatListFilterPager, ChatListFilterTabs;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';

const _personal = ChatListScope.filter(ChatFilterId(2));
const _unread = ChatListScope.filter(ChatFilterId(3));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;

  Finder row(String id) => find.byKey(ValueKey<Object>(CachedChatId(id)));

  Finder tab(ChatListScope scope) =>
      find.byKey(ChatListFilterTabs.tabKey(scope));

  Future<void> pumpList(WidgetTester tester) async {
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true),
    ))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        App(start: StartDestination.chatList, softKeyboard: keyboard),
      ),
    );
    // The chats and the folders come with the account's first answer, whenever
    // that is.
    await _until(
      tester,
      () =>
          tab(_unread).hitTestable().evaluate().isNotEmpty &&
          row('design-review').hitTestable().evaluate().isNotEmpty,
      what: 'the tabs and the chats',
    );
    await _settle(tester);
  }

  // The action log's call, the demo server's latency, the log's update
  // through the sync engine.
  Future<void> letServerAnswer(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
    }
  }

  ChatListStrings stringsOf(WidgetTester tester) =>
      ChromeStringsScope.chatListOf(
        tester.element(find.byType(ChatListScreen, skipOffstage: false).first),
      );

  // Scrolls the settings to the row of [key], clear of the header, and
  // opens it.
  Future<void> openSettingsRow(WidgetTester tester, Key key) async {
    await tester.scrollUntilVisible(
      find.byKey(key),
      200,
      scrollable: find
          .descendant(
            of: find.byType(SettingsPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await Scrollable.ensureVisible(
      tester.element(find.byKey(key)),
      alignment: 0.5,
    );
    await tester.pump();
  }

  ChatListPages pagesOf(WidgetTester tester) => tester
      .widget<ChatListFilterPager>(find.byType(ChatListFilterPager))
      .pages;

  testWidgets('the demo\'s folders show as tabs at launch, in the chrome '
      'text', (tester) async {
    await pumpList(tester);
    final strings = stringsOf(tester);
    expect(find.text(strings.folders.allChats), findsOneWidget);
    expect(find.text('Personal'), findsOneWidget);
    expect(find.text('Unread'), findsOneWidget);
    expect(find.byType(ChatListFilterPager), findsOneWidget);
    expectChromeText(tester, within: find.byType(ChatListFilterTabs));
  });

  testWidgets('a tab shows its folder; the system back goes to "All '
      'chats", then leaves', (tester) async {
    await pumpList(tester);
    await tester.tap(tab(_personal));
    await _until(
      tester,
      () =>
          pagesOf(tester).current == _personal &&
          row('design-review').evaluate().isEmpty,
      what: "the folder's page",
    );
    // Direct chats only.
    expect(row('ada'), findsOneWidget);
    expect(row('design-review'), findsNothing);
    await tester.binding.handlePopRoute();
    await _until(
      tester,
      () => pagesOf(tester).current == ChatListScope.main,
      what: 'all the chats again',
    );
    expect(find.byType(ChatListScreen), findsOneWidget);
  });

  Future<void> openPersonal(WidgetTester tester) async {
    await pumpList(tester);
    await tester.tap(tab(_personal));
    await _settle(tester);
    expect(pagesOf(tester).current, _personal);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await _settle(tester);
  }

  testWidgets("a tab's menu on another folder takes the back alone; two in "
      'a row close it, then go to "All chats"', (tester) async {
    await openPersonal(tester);
    await tester.longPress(tab(_personal));
    await _settle(tester);
    expect(find.byType(ChromeMenuRow), findsWidgets);
    await back(tester);
    expect(find.byType(ChromeMenuRow), findsNothing);
    expect(pagesOf(tester).current, _personal);

    await tester.longPress(tab(_personal));
    await _settle(tester);
    expect(find.byType(ChromeMenuRow), findsWidgets);
    await tester.binding.handlePopRoute();
    expect(pagesOf(tester).current, _personal);
    await back(tester);
    expect(find.byType(ChromeMenuRow), findsNothing);
    expect(pagesOf(tester).current, ChatListScope.main);
  });

  testWidgets("the header's menu while selecting on another folder: a back "
      'closes it, the next ends the selection, the next changes the folder', (
    tester,
  ) async {
    await openPersonal(tester);
    await tester.longPress(row('ada'));
    await _settle(tester);
    expect(pagesOf(tester).controller.selecting, isTrue);
    await tester.tap(find.byKey(ChatListScreen.actionKey('more')));
    await _settle(tester);
    expect(find.byType(ChromeMenuRow), findsWidgets);

    await back(tester);
    expect(find.byType(ChromeMenuRow), findsNothing);
    expect(pagesOf(tester).controller.selecting, isTrue);
    await back(tester);
    expect(pagesOf(tester).controller.selecting, isFalse);
    expect(pagesOf(tester).current, _personal);
    await back(tester);
    expect(pagesOf(tester).current, ChatListScope.main);
  });

  testWidgets('a chat preview on another folder: a back closes the card '
      'alone, the next goes to "All chats"', (tester) async {
    // Taller than wide: the card stays after the lift, with its menu.
    tester.view
      ..physicalSize = const Size(400, 860)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openPersonal(tester);
    final rect = tester.getRect(row('ada'));
    final gesture = await tester.startGesture(
      Offset(rect.left + 30, rect.center.dy),
    );
    await tester.pump(PeekTiming.rowHold);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await _settle(tester);
    await gesture.up();
    await _settle(tester);
    expect(dependencies.panel.packs.previews.isOpen.value, isTrue);

    await tester.binding.handlePopRoute();
    expect(dependencies.panel.packs.previews.isOpen.value, isFalse);
    expect(pagesOf(tester).current, _personal);
    await _settle(tester);
    expect(pagesOf(tester).current, _personal);
    await back(tester);
    expect(pagesOf(tester).current, ChatListScope.main);
  });

  testWidgets('a swipe pages (change folder, the default with folders)', (
    tester,
  ) async {
    await pumpList(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(row('design-review')),
    );
    for (var i = 0; i < 16; i++) {
      await gesture.moveBy(const Offset(-25, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await _settle(tester);
    expect(pagesOf(tester).current, _personal);
  });

  testWidgets('Reorder from a tab\'s menu, "Done" sends the order', (
    tester,
  ) async {
    await pumpList(tester);
    final strings = stringsOf(tester).folders;
    await tester.longPress(tab(_personal));
    await _settle(tester);
    await tester.tap(find.text(strings.reorder));
    await _settle(tester);
    expect(find.byKey(ChatListScreen.doneKey), findsOneWidget);
    final gesture = await tester.startGesture(tester.getCenter(tab(_personal)));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(tester.getCenter(tab(_unread)) + const Offset(40, 0));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await tester.tap(find.byKey(ChatListScreen.doneKey));
    await _settle(tester);
    await letServerAnswer(tester);
    expect(dependencies.serverLog.chatFilters.ids, [
      const ChatFilterId(3),
      const ChatFilterId(2),
    ]);
    expect(find.byKey(ChatListScreen.doneKey), findsNothing);
  });

  testWidgets('"Add to folder" from the selection: the chat always in it', (
    tester,
  ) async {
    await pumpList(tester);
    final strings = stringsOf(tester);
    await tester.longPress(row('design-review'));
    await _settle(tester);
    await tester.tap(find.byKey(ChatListScreen.actionKey('more')));
    await _settle(tester);
    await tester.tap(find.text(strings.folders.addToFolder));
    await _settle(tester);
    await tester.tap(find.text('Personal').last);
    await _settle(tester);
    expect(find.text(strings.folders.addedTo(1, 'Personal')), findsOneWidget);
    await letServerAnswer(tester);
    final personal = dependencies.serverLog.chatFilters.byId(
      const ChatFilterId(2),
    )!;
    expect(personal.always, contains(const CachedChatId('design-review')));
  });

  testWidgets('the folders\' page: a preset made, renamed, deleted after '
      'the question', (tester) async {
    await pumpList(tester);
    await tester.tap(find.byKey(ChatListScreen.settingsKey));
    await _settle(tester);
    await openSettingsRow(tester, SettingsPage.foldersKey);
    await tester.tap(find.byKey(SettingsPage.foldersKey));
    await _settle(tester);
    expect(find.byType(ChatFoldersPage), findsOneWidget);
    expectChromeText(tester, within: find.byType(ChatFoldersPage));

    await tester.tap(find.byKey(ChatFoldersPage.createKey));
    await _settle(tester);
    await tester.runAsync(
      () => Future<void>.delayed(
        ChromeMenu.doubleTapWindow + const Duration(milliseconds: 50),
      ),
    );
    await tester.tap(find.text('Groups').last);
    await _settle(tester);
    await letServerAnswer(tester);
    final log = dependencies.serverLog;
    final groups = log.chatFilters.all.last;
    expect(groups.title, 'Groups');
    expect(groups.kinds, ChatFilterKinds.groups);

    await tester.tap(find.byKey(ChatFoldersPage.rowKey(groups.id)));
    await _settle(tester);
    await tester.enterText(find.byKey(ChatFolderNamePage.fieldKey), 'Teams');
    await tester.pump();
    await tester.tap(find.byKey(ChatFolderNamePage.saveKey));
    await _settle(tester);
    await letServerAnswer(tester);
    expect(log.chatFilters.byId(groups.id)!.title, 'Teams');

    await tester.tap(find.byKey(ChatFoldersPage.menuKey(groups.id)));
    await _settle(tester);
    await tester.runAsync(
      () => Future<void>.delayed(
        ChromeMenu.doubleTapWindow + const Duration(milliseconds: 50),
      ),
    );
    final strings = stringsOf(tester).folders;
    await tester.tap(find.text(strings.delete).last);
    await _settle(tester);
    expect(find.text(strings.deleteTitle), findsOneWidget);
    await tester.tap(find.text(strings.delete).last);
    await _settle(tester);
    await letServerAnswer(tester);
    expect(log.chatFilters.byId(groups.id), isNull);
  });

  testWidgets('the contacts\' page: a contact removed after the question, '
      'and added back', (tester) async {
    await pumpList(tester);
    final log = dependencies.serverLog;
    expect(log.isContact(const ChatId('ada')), isTrue);
    await tester.tap(find.byKey(ChatListScreen.settingsKey));
    await _settle(tester);
    await openSettingsRow(tester, SettingsPage.contactsKey);
    await tester.tap(find.byKey(SettingsPage.contactsKey));
    await _settle(tester);
    expect(find.byType(ContactsPage), findsOneWidget);
    expectChromeText(tester, within: find.byType(ContactsPage));

    await tester.tap(
      find.byKey(ContactsPage.removeKey(const CachedChatId('ada'))),
    );
    await _settle(tester);
    expect(find.byType(ChromeAlert), findsOneWidget);
    await tester.tap(find.text('Remove').last);
    await _settle(tester);
    await letServerAnswer(tester);
    expect(log.isContact(const ChatId('ada')), isFalse);

    await tester.tap(find.byKey(ContactsPage.addKey));
    await _settle(tester);
    // The menu opens over its row; a tap there within the double tap
    // window (on the wall clock) would be the row's again.
    await tester.runAsync(
      () => Future<void>.delayed(
        ChromeMenu.doubleTapWindow + const Duration(milliseconds: 50),
      ),
    );
    await tester.tap(
      find.descendant(
        of: find.byType(ChromeMenuRow),
        matching: find.text('Ada'),
      ),
    );
    await _settle(tester);
    await letServerAnswer(tester);
    expect(log.isContact(const ChatId('ada')), isTrue);
  });
}

// Frames, and real time between them for the server, until [isThere].
Future<void> _until(
  WidgetTester tester,
  bool Function() isThere, {
  required String what,
}) async {
  for (var i = 0; !isThere(); i++) {
    if (i == 1000) fail('Never there: $what.');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
}

// A few frames: the list's moves and the surfaces' opens run to their end.
// Not pumpAndSettle: the connection's status line animates while the
// account updates.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
