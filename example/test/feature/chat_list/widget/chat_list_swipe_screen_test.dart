/// The chat list's swipe in the app: the user's action kept on the device
/// and picked in the settings, each commit through the chat list's
/// commands with its notice on the list, the first archive's hint, and the
/// demo's archive seed.
///
/// **Seam:** the app's own initialization with account sync on, the chat
/// list screen it opens on, and the demo server's update log behind it.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatSwipeAction;
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/archive_hint_setting.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/swipe_action_setting.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatListArchiveCell, ChatListSwipePreview;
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

  group('SwipeActionSetting', () {
    test('the default until picked; the choice is kept', () async {
      final store = FakeKeyValueStore();
      final setting = await SwipeActionSetting.load(store);
      expect(setting.action.value, isNull);
      await setting.set(ChatSwipeAction.mute);
      setting.dispose();
      final again = await SwipeActionSetting.load(store);
      expect(again.action.value, ChatSwipeAction.mute);
      again.dispose();
    });

    test('a record of another version or naming no action is the '
        'default', () async {
      for (final record in const [
        StoredValue('mute', version: 99),
        StoredValue('spin', version: SwipeActionSetting.version),
      ]) {
        final store = FakeKeyValueStore();
        await store.write(
          SwipeActionSetting.namespace,
          SwipeActionSetting.key,
          record,
        );
        final setting = await SwipeActionSetting.load(store);
        expect(setting.action.value, isNull);
        setting.dispose();
      }
    });
  });

  group('ArchiveHintSetting', () {
    test('not shown until marked; kept', () async {
      final store = FakeKeyValueStore();
      final hint = await ArchiveHintSetting.load(store);
      expect(hint.shown, isFalse);
      await hint.markShown();
      expect(hint.shown, isTrue);
      expect((await ArchiveHintSetting.load(store)).shown, isTrue);
    });
  });

  group('the swipe', () {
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
          ChatDemoApp(start: DemoStart.chatList, softKeyboard: keyboard),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)),
      );
      await _settle(tester);
    }

    Finder row(String id) => find.byKey(ValueKey<Object>(CachedChatId(id)));

    ChatListStrings stringsOf(WidgetTester tester) =>
        ChromeStringsScope.chatListOf(
          tester.element(find.byType(ChatListScreen).first),
        );

    // A finger drawn along chat [id]'s row toward its start, past the
    // threshold, and lifted.
    Future<void> swipe(WidgetTester tester, String id) async {
      final width = tester.getSize(row(id)).width;
      final gesture = await tester.startGesture(tester.getCenter(row(id)));
      for (var i = 0; i < 12; i++) {
        await gesture.moveBy(Offset(-width * 0.6 / 12, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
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

    final first = ChatListScreen.demoEntries[0].id;
    final second = ChatListScreen.demoEntries[1].id;

    testWidgets('the demo starts with its archived chats under the archive '
        'row, one unread', (tester) async {
      await pumpList(tester);
      expect(find.byType(ChatListArchiveCell), findsOneWidget);
      for (final entry in ChatListScreen.archivedDemoEntries) {
        expect(row(entry.id), findsNothing, reason: 'in the archive');
        expect(dependencies.accountSync!.log!.isArchived(entry.id), isTrue);
      }
      final log = dependencies.accountSync!.log!;
      expect(
        [
          for (final entry in ChatListScreen.archivedDemoEntries)
            if (log.isMarkedUnread(entry.id)) entry.id,
        ],
        [ChatListScreen.archivedUnreadDemoEntry],
      );
    });

    testWidgets('archive: the first time the hint without Undo, then the '
        'Undo; Undo brings the chat back', (tester) async {
      await pumpList(tester);
      // The demo has folders: the default pages them; archive is picked.
      await dependencies.swipeAction.set(ChatSwipeAction.archive);
      final strings = stringsOf(tester);
      await swipe(tester, first);
      expect(row(first), findsNothing);
      expect(find.text(strings.actions.archived(1)), findsOneWidget);
      expect(find.text(strings.archive.swipeToHide), findsOneWidget);
      expect(find.text(strings.actions.undo), findsNothing);
      expect(dependencies.archiveHint.shown, isTrue);

      await letServerAnswer(tester);
      await swipe(tester, second);
      expect(row(second), findsNothing);
      expect(find.text(strings.actions.undo), findsOneWidget);
      await tester.tap(find.text(strings.actions.undo).last);
      await _settle(tester);
      expect(row(second), findsOneWidget);
    });

    testWidgets('mute: for good, noticed, the server mutes it', (tester) async {
      await pumpList(tester);
      await dependencies.swipeAction.set(ChatSwipeAction.mute);
      await swipe(tester, second);
      expect(row(second), findsOneWidget, reason: 'springs back');
      expect(
        find.text(stringsOf(tester).actions.notificationsMuted),
        findsOneWidget,
      );
      await letServerAnswer(tester);
      expect(dependencies.accountSync!.log!.isMuted(second), isTrue);
      await _settle(tester);
    });

    testWidgets('pin: pinned without a notice', (tester) async {
      await pumpList(tester);
      await dependencies.swipeAction.set(ChatSwipeAction.pin);
      await swipe(tester, second);
      expect(
        find.text(stringsOf(tester).actions.pinLimitReached),
        findsNothing,
      );
      await letServerAnswer(tester);
      expect(dependencies.accountSync!.log!.isPinned(second), isTrue);
      await _settle(tester);
    });

    testWidgets('delete: the delete\'s question on a chrome alert', (
      tester,
    ) async {
      await pumpList(tester);
      await dependencies.swipeAction.set(ChatSwipeAction.delete);
      await swipe(tester, second);
      expect(find.byType(ChromeAlert), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('the archive row\'s own swipe hides it', (tester) async {
      await pumpList(tester);
      await dependencies.swipeAction.set(ChatSwipeAction.archive);
      await _settle(tester);
      final width = tester.getSize(find.byType(ChatListArchiveCell)).width;
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ChatListArchiveCell)),
      );
      for (var i = 0; i < 12; i++) {
        await gesture.moveBy(Offset(-width * 0.6 / 12, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await _settle(tester);
      expect(dependencies.archiveHidden.hidden.value, isTrue);
      expect(find.text(stringsOf(tester).archive.hidden), findsOneWidget);
    });

    testWidgets('the settings pick the action from a chrome menu, kept on '
        'the device, its preview showing it', (tester) async {
      await pumpList(tester);
      await tester.tap(find.byKey(ChatListScreen.settingsKey));
      await _settle(tester);
      final preview = find.descendant(
        of: find.byKey(SettingsPage.swipePreviewKey),
        matching: find.byType(ChatListSwipePreview),
      );
      await tester.scrollUntilVisible(
        find.byKey(SettingsPage.swipeActionKey),
        100,
        scrollable: find
            .descendant(
              of: find.byType(SettingsPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(preview, findsOneWidget);
      // Change folder, the default with the demo's folders: the rows
      // page, so the preview swipes nothing.
      expect(
        find.descendant(
          of: find.byKey(SettingsPage.swipeActionKey),
          matching: find.text('Change folder'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: preview,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is ChromeIcon && widget.id == ChromeIconId.archive,
          ),
        ),
        findsNothing,
      );
      // Clear of the header: in the middle of the page.
      await Scrollable.ensureVisible(
        tester.element(find.byKey(SettingsPage.swipeActionKey)),
        alignment: 0.5,
      );
      await tester.pump();
      await tester.tap(find.byKey(SettingsPage.swipeActionKey));
      await _settle(tester);
      final strings = ChromeStringsScope.chatListOf(
        tester.element(find.byType(SettingsPage)),
      ).swipe;
      await tester.tap(find.text(strings.mute).last);
      await _settle(tester);
      expect(dependencies.swipeAction.action.value, ChatSwipeAction.mute);
      expect(
        find.descendant(
          of: preview,
          matching: find.byWidgetPredicate(
            (widget) => widget is ChromeIcon && widget.id == ChromeIconId.mute,
          ),
        ),
        findsOneWidget,
      );
      expectChromeText(tester, within: find.byType(SettingsPage));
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
