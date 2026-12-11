import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

const _work = ChatFilterId(2);
const _unread = ChatFilterId(3);

ChatFilters _filters(List<ChatFilterId> ids) => ChatFilters([
  for (final id in ids)
    ChatFilter(id: id, title: 'F${id.value}', kinds: ChatFilterKinds.all),
]);

/// The pages of a chat list paging between folders, and the folder tabs'
/// edit mode: the state × trigger tables of `ChatListPages` and
/// `ChatListFilterTabsEditing`.
void main() {
  group('ChatListPages', () {
    late List<ChatListScope> made;
    late ChatListPages pages;

    setUp(() {
      made = [];
      pages = ChatListPages(
        create: (scope) {
          made.add(scope);
          return ChatListController(scope: scope);
        },
        filters: _filters([_work, _unread]),
      );
    });

    tearDown(() => pages.dispose());

    test('"All chats" first, then each filter in order', () {
      expect(pages.scopes, [
        ChatListScope.main,
        const ChatListScope.filter(_work),
        const ChatListScope.filter(_unread),
      ]);
      expect(pages.paged, isTrue);
      expect(pages.current, ChatListScope.main);
    });

    test('a controller per page, made on the first ask, for its scope', () {
      expect(made, isEmpty);
      final work = pages.controllerOf(const ChatListScope.filter(_work))!;
      expect(work.scope, const ChatListScope.filter(_work));
      expect(pages.controllerOf(const ChatListScope.filter(_work)), work);
      expect(made, [const ChatListScope.filter(_work)]);
      expect(
        pages.controllerOf(const ChatListScope.filter(ChatFilterId(9))),
        isNull,
      );
    });

    test('each page keeps its own offset', () {
      pages.controller.correctOffset(300);
      pages.selectAt(1);
      expect(pages.controller.offset, 0);
      pages.controller.correctOffset(80);
      pages.selectAt(0);
      expect(pages.controller.offset, 300);
    });

    test('select: the page shown changes, the page left ends its '
        'selection; the same page changes nothing', () {
      final heard = <ChatListScope>[];
      pages.addCurrentListener(heard.add);
      pages.controller.toggle(chatId(1));
      expect(pages.select(const ChatListScope.filter(_unread)), isTrue);
      expect(pages.index, 2);
      expect(pages.controllerAt(0).selecting, isFalse);
      expect(pages.select(const ChatListScope.filter(_unread)), isFalse);
      expect(pages.selectAt(7), isFalse);
      expect(heard, [const ChatListScope.filter(_unread)]);
    });

    test('back: selection first, then the first page, then the host', () {
      pages.selectAt(1);
      pages.controller.toggle(chatId(1));
      expect(pages.backStep, ChatListBackStep.endSelection);
      expect(pages.back(), isTrue);
      expect(pages.controller.selecting, isFalse);
      expect(pages.backStep, ChatListBackStep.allChats);
      expect(pages.back(), isTrue);
      expect(pages.current, ChatListScope.main);
      expect(pages.backStep, ChatListBackStep.leave);
      expect(pages.back(), isFalse);
    });

    test('filters changed: pages follow; the current kept by scope', () {
      final scopes = <List<ChatListScope>>[];
      final current = <ChatListScope>[];
      pages
        ..addScopesListener(scopes.add)
        ..addCurrentListener(current.add)
        ..select(const ChatListScope.filter(_unread))
        ..showFilters(_filters([_unread, _work]));
      expect(pages.index, 1);
      expect(pages.current, const ChatListScope.filter(_unread));
      expect(scopes, hasLength(1));
      expect(current, [const ChatListScope.filter(_unread)]);
      pages.showFilters(_filters([_unread, _work]));
      expect(scopes, hasLength(1), reason: 'the same pages: no one hears');
    });

    test('the current filter gone: the first page shown, its controller '
        'disposed', () {
      final current = <ChatListScope>[];
      pages
        ..addCurrentListener(current.add)
        ..select(const ChatListScope.filter(_work));
      final work = pages.controller;
      pages.showFilters(_filters([_unread]));
      expect(pages.current, ChatListScope.main);
      expect(work.isDisposed, isTrue);
      expect(current.last, ChatListScope.main);
    });

    test('no filters: one page, not paged', () {
      pages.showFilters(ChatFilters.empty);
      expect(pages.scopes, [ChatListScope.main]);
      expect(pages.paged, isFalse);
    });

    test('a list that starts elsewhere than the main list has one page', () {
      final archive = ChatListPages(
        create: (scope) => ChatListController(scope: scope),
        first: ChatListScope.archive,
        filters: _filters([_work]),
      );
      addTearDown(archive.dispose);
      expect(archive.scopes, [ChatListScope.archive]);
      archive.showFilters(_filters([_work, _unread]));
      expect(archive.scopes, [ChatListScope.archive]);
    });

    test('the swipe action goes to every page, and to pages made later', () {
      final main = pages.controller;
      pages.swipeAction = ChatSwipeAction.pin;
      expect(main.swipeAction, ChatSwipeAction.pin);
      expect(pages.controllerAt(2).swipeAction, ChatSwipeAction.pin);
    });

    test('dispose: controllers disposed, later calls silent', () {
      final main = pages.controller;
      final heard = <ChatListScope>[];
      pages
        ..addCurrentListener(heard.add)
        ..dispose();
      expect(main.isDisposed, isTrue);
      expect(pages.selectAt(1), isFalse);
      pages.showFilters(ChatFilters.empty);
      expect(heard, isEmpty);
      expect(pages.controllerAt(2).isDisposed, isTrue);
    });
  });

  group('ChatListFilterTabsEditing', () {
    const a = ChatFilterId(2);
    const b = ChatFilterId(3);
    const c = ChatFilterId(4);
    late ChatListFilterTabsEditing editing;
    late List<ChatListFilterTabsEdit?> heard;

    setUp(() {
      editing = ChatListFilterTabsEditing();
      heard = [];
      editing.addEditListener(heard.add);
    });

    tearDown(() => editing.dispose());

    test('enter: editing at the order; again: refused', () {
      expect(editing.enter([a, b, c]), isTrue);
      expect(editing.edit!.order, [a, b, c]);
      expect(editing.enter([c]), isFalse);
      expect(heard, hasLength(1));
    });

    test('lift, move, drop, finish: the order moved is sent', () {
      editing.enter([a, b, c]);
      expect(editing.lift(a), isTrue);
      expect(editing.lift(b), isFalse, reason: 'one held at a time');
      editing
        ..moveTo(2)
        ..moveTo(9);
      expect(editing.edit!.order, [b, c, a]);
      editing.drop();
      expect(editing.edit!.dragged, isNull);
      expect(editing.finish(), [b, c, a]);
      expect(editing.editing, isFalse);
      expect(heard.last, isNull);
    });

    test('an order back where it began sends nothing', () {
      editing
        ..enter([a, b])
        ..lift(a)
        ..moveTo(1)
        ..moveTo(0);
      expect(editing.finish(), isNull);
    });

    test('lift and move without an edit or a held tab do nothing', () {
      expect(editing.lift(a), isFalse);
      editing.moveTo(1);
      editing.enter([a, b]);
      editing.moveTo(1);
      expect(editing.edit!.order, [a, b]);
      expect(editing.lift(c), isFalse, reason: 'not a tab');
    });

    test('sync: gone out, new last, the server order compared', () {
      editing
        ..enter([a, b, c])
        ..lift(b)
        ..moveTo(0)
        ..sync([c, a, const ChatFilterId(5)]);
      expect(editing.edit!.order, [a, c, const ChatFilterId(5)]);
      expect(editing.edit!.dragged, isNull, reason: 'the held tab went');
      expect(editing.edit!.initial, [c, a, const ChatFilterId(5)]);
      expect(editing.finish(), [a, c, const ChatFilterId(5)]);
    });

    test('cancel: no order', () {
      editing
        ..enter([a, b])
        ..lift(a)
        ..moveTo(1)
        ..cancel();
      expect(editing.editing, isFalse);
      expect(editing.finish(), isNull);
    });

    test('dispose: silent', () {
      editing.dispose();
      expect(editing.enter([a]), isFalse);
      expect(heard, isEmpty);
    });
  });
}
