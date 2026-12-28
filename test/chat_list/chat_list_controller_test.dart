import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

void main() {
  group('listener contract', () {
    test('adding the same listener twice hears once', () {
      final controller = ChatListController();
      final heard = <ChatFolder>[];
      void listener(ChatFolder folder) => heard.add(folder);
      controller
        ..addFolderListener(listener)
        ..addFolderListener(listener)
        ..showFolder(ChatFolder.archive);
      expect(heard, [ChatFolder.archive]);
    });

    test('a listener may remove itself and add another while notified', () {
      final controller = ChatListController();
      final heard = <String>[];
      late void Function(Set<CachedChatId>) first;
      void second(Set<CachedChatId> _) => heard.add('second');
      first = (_) {
        heard.add('first');
        controller
          ..removeSelectionListener(first)
          ..addSelectionListener(second);
      };
      controller
        ..addSelectionListener(first)
        ..hold(chat(1));
      // The snapshot: the second was added during the dispatch.
      expect(heard, ['first']);
      controller.hold(chat(2));
      expect(heard, ['first', 'second']);
    });

    test('changes that change nothing notify no one', () {
      final controller = ChatListController();
      final heard = <Object>[];
      controller
        ..addFolderListener(heard.add)
        ..addJumpListener(heard.add)
        ..addSelectionListener(heard.add)
        ..addScrollToTopListener(() => heard.add('top'))
        ..addScrollingListener(heard.add)
        ..showFolder(ChatFolder.main)
        ..jumpTo(0)
        ..clearSelection()
        ..scrollToTop()
        ..reportScrolling(scrolling: false)
        ..correctOffset(300);
      expect(heard, isEmpty);
      expect(controller.offset, 300);
    });

    test('one row is lit for a drag at a time, each change heard once', () {
      final controller = ChatListController();
      final heard = <CachedChatId?>[];
      controller
        ..addDropTargetListener(heard.add)
        ..lightDropTarget(null)
        ..lightDropTarget(chat(1).chat)
        ..lightDropTarget(chat(1).chat)
        ..lightDropTarget(chat(2).chat);
      expect(controller.dropTarget, chat(2).chat);
      controller.lightDropTarget(null);
      expect(heard, [chat(1).chat, chat(2).chat, null]);
      controller
        ..dispose()
        ..lightDropTarget(chat(1).chat);
      expect(controller.dropTarget, isNull);
      expect(heard, hasLength(3));
    });

    test('a position is asked of the rows on screen, until they go', () {
      final controller = ChatListController();
      expect(controller.chatAt(Offset.zero), isNull);
      CachedChatId? first(Offset _) => chat(1).chat;
      CachedChatId? second(Offset _) => chat(2).chat;
      controller
        ..attachRows(first)
        ..attachRows(second)
        ..detachRows(first);
      expect(controller.chatAt(Offset.zero), chat(2).chat);
      controller.detachRows(second);
      expect(controller.chatAt(Offset.zero), isNull);
    });

    test('after dispose every call is silent', () {
      final controller = ChatListController(onOpen: (_) {});
      final heard = <Object>[];
      controller
        ..addFolderListener(heard.add)
        ..addOpenListener(heard.add)
        ..dispose()
        ..showFolder(ChatFolder.archive)
        ..jumpTo(10)
        ..hold(chat(1));
      expect(controller.activate(chat(1)), ChatListTapOutcome.ignored);
      expect(controller.isDisposed, isTrue);
      expect(heard, isEmpty);
      controller.dispose();
    });
  });

  group('opening', () {
    test('openWith runs another open under the same guard', () async {
      final running = Completer<void>();
      final opened = <int>[];
      final heard = <ChatSummary>[];
      final controller = ChatListController(onOpen: (_) => opened.add(0))
        ..addOpenListener(heard.add);
      var expands = 0;
      expect(
        controller.openWith(chat(1), () {
          expands++;
          return running.future;
        }),
        ChatListTapOutcome.opened,
      );
      expect(controller.activate(chat(2)), ChatListTapOutcome.busy);
      expect(
        controller.openWith(chat(1), () => expands++),
        ChatListTapOutcome.busy,
      );
      expect(expands, 1);
      expect(opened, isEmpty, reason: 'onOpen is not the way it opened');
      expect(heard, [chat(1)]);
      running.complete();
      await Future<void>.delayed(Duration.zero);
      expect(controller.opening, isFalse);
      controller.hold(chat(3));
      expect(
        controller.openWith(chat(1), () => expands++),
        ChatListTapOutcome.ignored,
        reason: 'not while selecting',
      );
    });

    test('a burst of taps while an open runs opens once', () async {
      final running = Completer<void>();
      final opened = <CachedChatId>[];
      final controller = ChatListController(
        onOpen: (chat) {
          opened.add(chat.chat);
          return running.future;
        },
      );
      final outcomes = [
        for (var i = 0; i < 5; i++) controller.activate(chat(i)),
      ];
      expect(outcomes.first, ChatListTapOutcome.opened);
      expect(outcomes.skip(1), everyElement(ChatListTapOutcome.busy));
      expect(opened, [chatId(0)]);
      running.complete();
      await Future<void>.delayed(Duration.zero);
      expect(controller.activate(chat(7)), ChatListTapOutcome.opened);
    });

    test('the open listeners hear the chat as its open starts', () {
      final heard = <CachedChatId>[];
      final controller = ChatListController(
        onOpen: (_) => Completer<void>().future,
      )..addOpenListener((chat) => heard.add(chat.chat));
      controller.activate(chat(3));
      expect(heard, [chatId(3)]);
    });

    test('the archive opens under the same guard', () {
      var archive = 0;
      final controller = ChatListController(
        onOpen: (_) => Completer<void>().future,
        onOpenArchive: () => archive++,
      )..activate(chat(1));
      expect(controller.openArchive(), isFalse);
      expect(archive, 0);
    });
  });

  group('selection', () {
    test('a hold selects, a tap then toggles instead of opening', () {
      final opened = <CachedChatId>[];
      final controller = ChatListController(
        onOpen: (chat) => opened.add(chat.chat),
      )..hold(chat(1));
      expect(controller.selecting, isTrue);
      expect(controller.activate(chat(2)), ChatListTapOutcome.toggled);
      expect(controller.selected, {chatId(1), chatId(2)});
      controller
        ..activate(chat(1))
        ..activate(chat(2));
      expect(controller.selecting, isFalse);
      expect(opened, isEmpty);
    });

    test('a hold while selecting flips its chat, as a tap does, and says '
        'it took', () {
      final controller = ChatListController();
      expect(controller.hold(chat(1)), isTrue);
      expect(controller.hold(chat(2)), isTrue);
      expect(controller.selected, {chatId(1), chatId(2)});
      expect(controller.hold(chat(1)), isTrue);
      expect(controller.selected, {chatId(2)});
      controller.dispose();
      expect(controller.hold(chat(3)), isFalse);
    });

    test('chats that left the list leave the selection', () {
      final controller = ChatListController()
        ..hold(chat(1))
        ..hold(chat(2))
        ..retainSelected({chatId(2)});
      expect(controller.selected, {chatId(2)});
    });

    test('the archive does not open while selecting', () {
      var archive = 0;
      final controller = ChatListController(onOpenArchive: () => archive++)
        ..hold(chat(1));
      expect(controller.openArchive(), isFalse);
    });
  });

  group('scrolling', () {
    test('a jump notifies with its offset and keeps it', () {
      final controller = ChatListController(initialOffset: 40);
      final heard = <double>[];
      controller
        ..addJumpListener(heard.add)
        ..jumpTo(120);
      expect(heard, [120]);
      expect(controller.offset, 120);
    });

    test('scroll to top is asked only away from the top', () {
      var asked = 0;
      ChatListController()
        ..addScrollToTopListener(() => asked++)
        ..scrollToTop()
        ..correctOffset(200)
        ..scrollToTop();
      expect(asked, 1);
    });

    test('the scrolling report notifies on a change only', () {
      final heard = <bool>[];
      ChatListController()
        ..addScrollingListener(heard.add)
        ..reportScrolling(scrolling: true)
        ..reportScrolling(scrolling: true)
        ..reportScrolling(scrolling: false);
      expect(heard, [true, false]);
    });
  });
}
