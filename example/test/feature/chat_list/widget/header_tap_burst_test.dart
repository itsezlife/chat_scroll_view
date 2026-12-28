/// Two taps in one frame on the shell's header buttons: each opens one page
/// or leaves one page, and a page that stopped the chat's animations as a
/// platform page still does.
///
/// **Seam:** the app from its chat list, with account sync on, and what its
/// navigator shows.
library;

import 'dart:async';

import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/widget/glass_header.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_folders_page.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/contacts/widget/contacts_page.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/widget/diagnostics_page.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page_frame.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatListArchiveCell, ChatListArchiveHelp;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/synced_chat_list.dart';
import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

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
    final sync = dependencies.accountSync;
    await SyncedChatList.until(
      tester,
      'the chats',
      () => sync.summaries.value.isNotEmpty,
    );
    await settle(tester);
  }

  // The handler of [button]'s tap: of the tappable in it, or of the one it
  // is the picture of.
  VoidCallback tapOf(WidgetTester tester, Finder button) {
    final tappable = find.byWidgetPredicate(
      (widget) =>
          (widget is GestureDetector && widget.onTap != null) ||
          (widget is ChromeInk && widget.onTap != null),
    );
    final inside = find.descendant(
      of: button,
      matching: tappable,
      matchRoot: true,
    );
    final around = find.ancestor(of: button, matching: tappable);
    final target = inside.evaluate().isEmpty ? around : inside;
    return switch (tester.widget(target.first)) {
      GestureDetector(:final onTap?) || ChromeInk(:final onTap?) => onTap,
      final other => throw StateError('$other takes no tap'),
    };
  }

  // Two taps handled with no frame between them. Handed to the button, not
  // sent as pointers: the navigator swallows a second pointer in the frame
  // of a push, which would pass without a guard of the app's.
  Future<void> tapTwice(WidgetTester tester, Finder button) async {
    tapOf(tester, button)
      ..call()
      ..call();
    await settle(tester);
  }

  Finder backOf(Type page) => find.descendant(
    of: find.byType(page),
    matching: find.byType(HeaderBackArrow),
  );

  // Scrolls the settings to the row of [key], clear of the header.
  Future<void> showRow(WidgetTester tester, Key key) async {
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

  testWidgets('the settings button opens one page, and its back leaves it '
      'alone', (tester) async {
    await pumpList(tester);
    await tapTwice(tester, find.byKey(ChatListScreen.settingsKey));
    expect(find.byType(SettingsPage, skipOffstage: false), findsOneWidget);

    await tapTwice(tester, find.byKey(SettingsPage.backKey));
    expect(find.byType(SettingsPage, skipOffstage: false), findsNothing);
    expect(find.byType(ChatListScreen), findsOneWidget);
  });

  testWidgets('the folders and the contacts open once each, and each back '
      'leaves one page', (tester) async {
    await pumpList(tester);
    await tester.tap(find.byKey(ChatListScreen.settingsKey));
    await settle(tester);
    await showRow(tester, SettingsPage.foldersKey);
    await tapTwice(tester, find.byKey(SettingsPage.foldersKey));
    expect(find.byType(ChatFoldersPage, skipOffstage: false), findsOneWidget);

    await tapTwice(tester, find.byKey(ChatFoldersPage.contactsKey));
    expect(find.byType(ContactsPage, skipOffstage: false), findsOneWidget);

    await tapTwice(tester, backOf(ContactsPage));
    expect(find.byType(ContactsPage, skipOffstage: false), findsNothing);
    expect(find.byType(ChatFoldersPage), findsOneWidget);

    // The folders are an answer of their own, after the chats.
    final folder = find.byKey(ChatFoldersPage.rowKey(const ChatFilterId(2)));
    await SyncedChatList.until(
      tester,
      'the folders',
      () => folder.evaluate().isNotEmpty,
    );
    await tapTwice(tester, folder);
    expect(
      find.byType(ChatFolderNamePage, skipOffstage: false),
      findsOneWidget,
    );
    expectChromeText(tester, within: find.byType(ChatFolderNamePage));
    await tapTwice(tester, backOf(ChatFolderNamePage));
    expect(find.byType(ChatFoldersPage), findsOneWidget);
    await tapTwice(tester, backOf(ChatFoldersPage));
    expect(find.byType(SettingsPageFrame, skipOffstage: false), findsOneWidget);
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets("a contact's removal asks once", (tester) async {
    await pumpList(tester);
    await tester.tap(find.byKey(ChatListScreen.settingsKey));
    await settle(tester);
    await showRow(tester, SettingsPage.contactsKey);
    await tapTwice(tester, find.byKey(SettingsPage.contactsKey));
    await tapTwice(
      tester,
      find.byKey(ContactsPage.removeKey(const CachedChatId('ada'))),
    );
    expect(find.byType(ChromeAlert, skipOffstage: false), findsOneWidget);
  });

  testWidgets('the delete of the selection asks once', (tester) async {
    await pumpList(tester);
    await tester.longPress(
      find.byKey(const ValueKey<Object>(CachedChatId('ada'))),
    );
    await settle(tester);
    await tapTwice(tester, find.byKey(ChatListScreen.actionKey('delete')));
    expect(find.byType(ChromeAlert, skipOffstage: false), findsOneWidget);
  });

  testWidgets("the archive's back leaves the archive alone", (tester) async {
    await pumpList(tester);
    await tapTwice(tester, find.byType(ChatListArchiveCell));
    expect(find.byKey(ChatListScreen.archiveBackKey), findsOneWidget);
    await tester.tap(find.byKey(ChatListArchiveHelp.doneKey));
    await settle(tester);

    await tapTwice(tester, find.byKey(ChatListScreen.archiveBackKey));
    expect(find.byKey(ChatListScreen.archiveBackKey), findsNothing);
    expect(find.byType(ChatListScreen), findsOneWidget);
  });

  testWidgets('a logs page holds the animations under it while it is open; '
      'the settings do not', (tester) async {
    await pumpList(tester);
    bool held() => dependencies.assets.clock.pausedLayers.contains(
      PlaybackPauseLayer.overlayShown,
    );
    await tester.tap(find.byKey(ChatListScreen.settingsKey));
    await settle(tester);
    expect(held(), isFalse);

    final settings = tester.element(find.byType(SettingsPage));
    unawaited(
      AppNavigator.push(
        settings,
        DiagnosticsPage.route(journal: dependencies.journal),
      ),
    );
    await settle(tester);
    expect(find.byType(DiagnosticsPage), findsOneWidget);
    expect(held(), isTrue);

    unawaited(AppNavigator.back(tester.element(find.byType(DiagnosticsPage))));
    await settle(tester);
    expect(held(), isFalse);
  });
}
