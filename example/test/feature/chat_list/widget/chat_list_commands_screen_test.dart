/// The chat list's commands from the selection's header, composed with
/// account sync: shown at once over the server's list, sent through the
/// outbox's action log to the demo server's account log, and the reference's
/// refusal and Undo.
///
/// **Seam:** the app's own initialization with account sync on, the chat
/// list screen it opens on, and the demo server's update log behind it.
library;

import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatListLocalSlot, ChatListWrite;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_list_action_log.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeAlert, ChromeIcon, ChromeIconId, ChromeStringsScope, PeekTiming;
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_md/flutter_md.dart' show MarkdownWidget;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/chat_list_rig.dart';
import '../../../support/fake_soft_keyboard.dart';
import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ChatListActionLog', () {
    // Write, the action it is, the slot its end settles.
    final rows = <(ChatListWrite, ChatAction, ChatListLocalSlot)>[
      (
        const ChatListWrite.readUpTo(7),
        const ChatAction.readMark(7),
        ChatListLocalSlot.read,
      ),
      (
        const ChatListWrite.unreadMark(marked: true),
        const ChatAction.markUnread(unread: true),
        ChatListLocalSlot.read,
      ),
      (
        const ChatListWrite.pinned(pinned: false),
        const ChatAction.pinChat(pinned: false),
        ChatListLocalSlot.pin,
      ),
      (
        ChatListWrite.mute(ChatMute.forever),
        ChatAction.mute(ChatMute.forever),
        ChatListLocalSlot.mute,
      ),
      (
        const ChatListWrite.archived(archived: true),
        const ChatAction.archive(archived: true),
        ChatListLocalSlot.folder,
      ),
      (
        const ChatListWrite.delete(ChatDeletion.leave),
        const ChatAction.deleteChat(ChatDeletion.leave),
        ChatListLocalSlot.presence,
      ),
    ];
    for (final (write, action, slot) in rows) {
      test('$write: $action, settles ${slot.name}', () {
        expect(ChatListActionLog.actionOf(write), action);
        expect(ChatListActionLog.slotOf(action), slot);
      });
    }

    test('a folder\'s pinned order is logged under the folder, not a chat', () {
      final main = ChatListActionLog.pinnedOrderChatOf(ChatFolder.main);
      final archive = ChatListActionLog.pinnedOrderChatOf(ChatFolder.archive);
      expect(main, isNot(archive));
      expect('$main', isNot(contains(':')));
      expect(int.tryParse('$main'), isNull, reason: 'no chat id');
      final action = ChatAction.pinnedOrder(ChatFolder.main, const ['2', '1']);
      expect(ChatListActionLog.slotOf(action), isNull);
    });

    test('a message\'s action settles nothing', () {
      expect(
        ChatListActionLog.slotOf(
          const ChatAction.delete(EditTarget.sent(1), forEveryone: true),
        ),
        isNull,
      );
    });
  });

  group('the selection\'s commands', () {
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

    Future<void> select(WidgetTester tester, List<String> ids) async {
      await tester.longPress(row(ids.first));
      await _settle(tester);
      for (final id in ids.skip(1)) {
        await tester.tap(row(id));
        await _settle(tester);
      }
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

    testWidgets('pinning past the limit: refused with a notice, nothing '
        'pinned, the selection kept', (tester) async {
      await pumpList(tester);
      final ids = [for (final e in BundledAccount.chats.take(6)) e.id];
      await select(tester, ids);
      await tester.tap(find.byKey(ChatListScreen.actionKey('pin')));
      await _settle(tester);

      final strings = ChromeStringsScope.chatListOf(
        tester.element(find.byType(ChatListScreen)),
      ).actions;
      expect(find.text(strings.pinLimitReached), findsOneWidget);
      expect(dependencies.accountSync!.log!.isPinned(ids.first), isFalse);
      expect(find.byKey(ChatListScreen.actionKey('pin')), findsOneWidget);
    });

    testWidgets('delete: the reference\'s question, the row gone at once, '
        'Undo brings it back', (tester) async {
      await pumpList(tester);
      final ada = BundledAccount.chats[1].id;
      await select(tester, [ada]);
      await tester.tap(find.byKey(ChatListScreen.actionKey('delete')));
      await _settle(tester);
      expect(find.byType(ChromeAlert), findsOneWidget);
      expect(find.byKey(ChromeAlert.checkKey), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('chrome-alert-confirm')));
      await _settle(tester);
      expect(row(ada), findsNothing, reason: 'gone before the server has it');

      final strings = ChromeStringsScope.chatListOf(
        tester.element(find.byType(ChatListScreen)),
      ).actions;
      expect(find.text(strings.chatDeleted), findsOneWidget);
      await tester.tap(find.text(strings.undo).last);
      await _settle(tester);
      expect(row(ada), findsOneWidget);
      expect(dependencies.accountSync!.log!.isGone(ada), isFalse);
    });

    testWidgets('mute from the header: shown at once, the server mutes it', (
      tester,
    ) async {
      await pumpList(tester);
      final ids = [BundledAccount.chats[0].id, BundledAccount.chats[2].id];
      await select(tester, ids);
      await tester.tap(find.byKey(ChatListScreen.actionKey('mute')));
      await _settle(tester);
      final strings = ChromeStringsScope.chatListOf(
        tester.element(find.byType(ChatListScreen)),
      ).actions;
      expect(find.text(strings.notificationsMuted), findsOneWidget);

      await letServerAnswer(tester);
      final log = dependencies.accountSync!.log!;
      expect(log.isMuted(ids.first), isTrue);
      expect(log.isMuted(ids.last), isTrue);
      await _settle(tester);
    });

    // The back policy's rows for the chat list: with chats selected a back
    // (the system's, or the header's close) ends the selection and the
    // page stays.
    for (final (name, back) in <(String, Future<void> Function(WidgetTester))>[
      ('the system back', (tester) => tester.binding.handlePopRoute()),
      (
        'the header\'s close',
        (tester) => tester.tap(
          find.bySemanticsLabel(
            ChromeStringsScope.chatListOf(
              tester.element(find.byType(ChatListScreen)),
            ).actions.clearSelection,
          ),
        ),
      ),
    ]) {
      testWidgets('$name with chats selected ends the selection', (
        tester,
      ) async {
        await pumpList(tester);
        await select(tester, [BundledAccount.chats[1].id]);
        expect(find.byKey(ChatListScreen.selectedCountKey), findsOneWidget);
        await back(tester);
        await _settle(tester);
        expect(find.byKey(ChatListScreen.selectedCountKey), findsNothing);
        expect(find.byType(ChatListScreen), findsOneWidget);
      });
    }

    testWidgets('a pinned chat dragged while selecting: shown at once, the '
        'server takes the order', (tester) async {
      await pumpList(tester);
      final log = dependencies.accountSync!.log!;
      final first = BundledAccount.chats[3].id;
      final second = BundledAccount.chats[4].id;
      log
        ..setPinned(first, pinned: true)
        ..setPinned(second, pinned: true);
      await letServerAnswer(tester);
      await _settle(tester);
      expect(log.pinned.take(2), [second, first]);

      // A chat on screen under the folder tabs.
      await select(tester, [BundledAccount.chats[0].id]);
      final extent = tester.getSize(row(second)).height;
      final gesture = await tester.startGesture(tester.getCenter(row(second)));
      await tester.pump(PeekTiming.rowHold);
      await tester.pump();
      for (var i = 0; i < 3; i++) {
        await gesture.moveBy(Offset(0, extent / 2));
        await tester.pump();
      }
      await gesture.up();
      await _settle(tester);
      expect(
        tester.getTopLeft(row(first)).dy,
        lessThan(tester.getTopLeft(row(second)).dy),
        reason: 'shown at once',
      );
      await letServerAnswer(tester);
      expect(log.pinned.take(2), [first, second]);
      await _settle(tester);
    });

    testWidgets('a message on its way is the row\'s top message, with the '
        'clock, until the server\'s copy takes its place', (tester) async {
      await pumpList(tester);
      final chat = BundledAccount.chats[1].id;
      final tops = ValueNotifier<Map<ChatId, ChatTopMessage>>({});
      addTearDown(tops.dispose);
      final sent = <String>{};
      await tester.pumpWidget(
        dependencies.inject(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) =>
                AppChrome(dependencies: dependencies, child: child!),
            home: ChatListScreen(
              chat: (_, _) => const SizedBox(),
              dependencies: await ChatListRig.dependenciesOver(
                chatList: dependencies.accountSync!.chatList,
                unsent: ChatListUnsent(
                  statusOf: (id) => tops.value.containsKey(id)
                      ? const OutgoingStatus.publishing()
                      : null,
                  tops: () => tops.value,
                  wasSent: sent.contains,
                  changes: tops,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)),
      );
      await _settle(tester);
      tops.value = {
        chat: ChatTopMessage(
          id: 1 << 40,
          sender: 'Me',
          date: DateTime.now().toUtc(),
          preview: MessagePreview.text('on its way'),
          outgoing: true,
        ),
      };
      await _settle(tester);
      expect(
        find.descendant(of: row(chat), matching: _preview('on its way')),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: row(chat),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is ChromeIcon && widget.id == ChromeIconId.sending,
          ),
        ),
        findsOneWidget,
      );
      // Sent: the row keeps the message until the server's copy lands, so
      // it never flicks back to the older one.
      sent.add(chat);
      tops.value = {};
      await _settle(tester);
      expect(
        find.descendant(of: row(chat), matching: _preview('on its way')),
        findsWidgets,
      );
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

// The preview line whose words are [text]: the markdown the row hands its
// engine.
Finder _preview(String text) => find.byWidgetPredicate(
  (widget) => widget is MarkdownWidget && widget.markdown.markdown == text,
);
