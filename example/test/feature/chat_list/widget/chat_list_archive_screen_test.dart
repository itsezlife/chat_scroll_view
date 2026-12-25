/// The archive in the app: the archive row over the demo's archived chats
/// and the ones the user archives, the archive as a page of its own that
/// closes when an unarchive empties it, the row's menu, and the hidden flag
/// kept on the device.
///
/// **Seam:** the app's own initialization with account sync on, the chat
/// list screen it opens on, and the demo server's update log behind it.
library;

import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/archive_hidden_setting.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/archive_hint_setting.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatListArchiveCell, ChatListArchiveHelp;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_soft_keyboard.dart';
import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ArchiveHiddenSetting', () {
    test('pinned until hidden; the choice is kept', () async {
      final store = FakeKeyValueStore();
      final setting = await ArchiveHiddenSetting.load(store);
      expect(setting.hidden.value, isFalse);
      await setting.set(hidden: true);
      setting.dispose();
      final again = await ArchiveHiddenSetting.load(store);
      expect(again.hidden.value, isTrue);
      again.dispose();
    });

    test('a record of another version leaves it pinned', () async {
      final store = FakeKeyValueStore();
      await store.write(
        ArchiveHiddenSetting.namespace,
        ArchiveHiddenSetting.key,
        const StoredValue('hidden', version: 99),
      );
      final setting = await ArchiveHiddenSetting.load(store);
      expect(setting.hidden.value, isFalse);
      setting.dispose();
    });
  });

  test("ArchiveHintSetting: the help sheet's flag is kept apart", () async {
    final store = FakeKeyValueStore();
    final setting = await ArchiveHintSetting.load(store);
    expect(setting.helpShown, isFalse);
    await setting.markHelpShown();
    final again = await ArchiveHintSetting.load(store);
    expect(again.helpShown, isTrue);
    expect(again.shown, isFalse);
  });

  group('the archive', () {
    late Dependencies dependencies;

    Future<void> pumpList(WidgetTester tester) async {
      final keyboard = FakeSoftKeyboard();
      addTearDown(keyboard.dispose);
      dependencies = (await tester.runAsync(
        () => createTestDependencies(accountSync: true),
      ))!;
      addTearDown(dependencies.dispose);
      await tester.pumpWidget(
        dependencies.inject(
          ChatDemoApp(start: StartDestination.chatList, softKeyboard: keyboard),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)),
      );
      await _settle(tester);
    }

    Finder row(String id) => find.byKey(ValueKey<Object>(CachedChatId(id)));

    Finder chromeIcon(ChromeIconId id) => find.byWidgetPredicate(
      (widget) => widget is ChromeIcon && widget.id == id,
    );

    ChatListStrings stringsOf(WidgetTester tester) =>
        ChromeStringsScope.chatListOf(
          tester.element(find.byType(ChatListScreen).first),
        );

    // Archives [ids] from the selection's "more" menu.
    Future<void> archive(WidgetTester tester, List<String> ids) async {
      await tester.longPress(row(ids.first));
      await _settle(tester);
      for (final id in ids.skip(1)) {
        await tester.tap(row(id));
        await _settle(tester);
      }
      // The archive row's avatar draws the glyph too.
      final before = chromeIcon(ChromeIconId.archive).evaluate().length;
      await tester.tap(find.byKey(ChatListScreen.actionKey('more')));
      await _settle(tester);
      // The menu's rows are chrome glyphs, never Material icons.
      expect(chromeIcon(ChromeIconId.archive), findsNWidgets(before + 1));
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Icon && widget.icon?.fontFamily == 'MaterialIcons',
        ),
        findsNothing,
      );
      await tester.tap(find.text(stringsOf(tester).actions.archive));
      await _settle(tester);
    }

    final seeded = [
      for (final entry in ChatListScreen.archivedDemoEntries) entry.id,
    ];
    final ids = [
      ChatListScreen.demoEntries[0].id,
      ChatListScreen.demoEntries[1].id,
    ];

    testWidgets('archived chats make the row; it opens the archive, which '
        'closes once unarchived, the Undo on the list', (tester) async {
      await pumpList(tester);
      // The demo's archived chats.
      expect(find.byType(ChatListArchiveCell), findsOneWidget);
      await archive(tester, ids);
      expect(find.byType(ChatListArchiveCell), findsOneWidget);
      expect(row(ids.first), findsNothing);

      await tester.tap(find.byType(ChatListArchiveCell));
      await _settle(tester);
      expect(find.byKey(ChatListScreen.archiveBackKey), findsOneWidget);
      // The first time on the device, the help sheet says what it is.
      expect(find.byType(ChatListArchiveHelp), findsOneWidget);
      expectChromeText(tester, within: find.byType(ChatListArchiveHelp));
      expect(dependencies.archiveHint.helpShown, isTrue);
      await tester.tap(find.byKey(ChatListArchiveHelp.doneKey));
      await _settle(tester);
      expect(find.byType(ChatListArchiveHelp), findsNothing);
      final all = [...ids, ...seeded];
      for (final id in all) {
        expect(row(id), findsOneWidget);
      }
      expectChromeText(tester, within: find.byType(ChatListScreen).last);

      // Unarchive them all: the archive empties and its page closes.
      await tester.longPress(row(all.first));
      await _settle(tester);
      for (final id in all.skip(1)) {
        await tester.tap(row(id));
        await _settle(tester);
      }
      await tester.tap(find.byKey(ChatListScreen.actionKey('more')).last);
      await _settle(tester);
      expect(chromeIcon(ChromeIconId.unarchive), findsOneWidget);
      await tester.tap(find.text(stringsOf(tester).actions.unarchive).last);
      await _settle(tester);
      expect(find.byKey(ChatListScreen.archiveBackKey), findsNothing);
      expect(find.byType(ChatListArchiveCell), findsNothing);
      expect(row(ids.first), findsOneWidget);
      // The Undo is on the list.
      expect(
        find.text(stringsOf(tester).actions.unarchived(all.length)),
        findsOneWidget,
      );
    });

    testWidgets('the row\'s menu hides it, noticed and kept on the device', (
      tester,
    ) async {
      await pumpList(tester);
      await tester.longPress(find.byType(ChatListArchiveCell));
      await _settle(tester);
      final strings = stringsOf(tester).archive;
      expect(find.text(strings.hide), findsOneWidget);
      await tester.tap(find.text(strings.hide));
      await _settle(tester);
      expect(dependencies.archiveHidden.hidden.value, isTrue);
      expect(find.text(strings.hidden), findsOneWidget);
      expect(find.text(strings.hiddenHint), findsOneWidget);
    });

    testWidgets('unarchived one by one by swipe, the emptied archive '
        'closes back to the list', (tester) async {
      await pumpList(tester);
      await tester.tap(find.byType(ChatListArchiveCell));
      await _settle(tester);
      await tester.tap(find.byKey(ChatListArchiveHelp.doneKey));
      await _settle(tester);
      for (final id in seeded) {
        final width = tester.getSize(row(id)).width;
        final gesture = await tester.startGesture(tester.getCenter(row(id)));
        for (var i = 0; i < 12; i++) {
          await gesture.moveBy(Offset(-width * 0.6 / 12, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await gesture.up();
        await _settle(tester);
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 300)),
          );
          await tester.pump();
        }
        await _settle(tester);
      }
      expect(find.byKey(ChatListScreen.archiveBackKey), findsNothing);
      // Back on the list (a second close took the list itself away).
      expect(find.byType(ChatListScreen), findsOneWidget);
      expect(find.byType(ChatListArchiveCell), findsNothing);
    });

    testWidgets('the help sheet shows once per device', (tester) async {
      await pumpList(tester);
      await tester.tap(find.byType(ChatListArchiveCell));
      await _settle(tester);
      expect(find.byType(ChatListArchiveHelp), findsOneWidget);
      await tester.tap(find.byKey(ChatListArchiveHelp.doneKey));
      await _settle(tester);
      await tester.tap(find.byKey(ChatListScreen.archiveBackKey));
      await _settle(tester);
      await tester.tap(find.byType(ChatListArchiveCell));
      await _settle(tester);
      expect(find.byKey(ChatListScreen.archiveBackKey), findsOneWidget);
      expect(find.byType(ChatListArchiveHelp), findsNothing);
    });
  });
}

// A few frames: the list's moves and the surfaces' opens run to their end.
// Not pumpAndSettle: the connection's status line animates while the
// account updates.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
