import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

const _work = ChatFilterId(2);
const _unread = ChatFilterId(3);

ChatFilter _workFilter({
  List<CachedChatId> pinned = const [],
  List<CachedChatId> always = const [],
}) => ChatFilter(
  id: _work,
  title: 'Work',
  kinds: ChatFilterKinds.groups,
  pinned: pinned,
  always: always,
);

ChatFilter _unreadFilter() => ChatFilter(
  id: _unread,
  title: 'Unread',
  kinds: ChatFilterKinds.all,
  excludeRead: true,
);

/// User folders over the chat list: what a scope shows, what a tab counts,
/// the data source's filters, the local changes over them, the commands
/// in a filter and the controller's scope.
void main() {
  group('ChatListScope', () {
    final chats = [
      chat(1, ago: 1, kind: ChatKind.group),
      chat(2, ago: 2, pinned: 0),
      chat(3, ago: 3, kind: ChatKind.group, folder: ChatFolder.archive),
      chat(4, ago: 4, kind: ChatKind.group, pinned: 1),
    ];
    final filters = ChatFilters([
      _workFilter(pinned: [chatId(3)]),
    ]);

    test('a folder shows its own chats, the main list\'s pins kept', () {
      expect(
        [for (final c in ChatListScope.main.select(chats, filters)) c.chat],
        [chatId(1), chatId(2), chatId(4)],
      );
      expect(ChatListScope.main.select(chats, filters).last.pinnedRank, 1);
    });

    test('a filter shows what it includes, its own pins first, carrying '
        'its ranks in place of the main list\'s', () {
      final shown = const ChatListScope.filter(_work).select(chats, filters);
      expect(
        [for (final c in shown) c.chat],
        [chatId(3), chatId(1), chatId(4)],
      );
      expect([for (final c in shown) c.pinnedRank], [0, null, null]);
    });

    test('a filter the user does not have shows nothing', () {
      expect(
        const ChatListScope.filter(ChatFilterId(9)).select(chats, filters),
        isEmpty,
      );
    });

    test('equality by value', () {
      final folder = ChatFolder([0].single);
      expect(ChatListScope.folder(folder), equals(ChatListScope.main));
      expect(const ChatListScope.filter(_work), isNot(ChatListScope.main));
    });
  });

  group('ChatFilterCounter: unread chats, not messages', () {
    final filters = ChatFilters([_workFilter(), _unreadFilter()]);
    // (scope, chat, countMuted, counted)
    final rows = <(String, ChatListScope, ChatSummary, bool, bool)>[
      ('All: unread', ChatListScope.main, chat(1, unread: 3), false, true),
      ('All: read', ChatListScope.main, chat(1), false, false),
      (
        'All: marked unread',
        ChatListScope.main,
        chat(1, markedUnread: true),
        false,
        true,
      ),
      (
        'All: muted left out',
        ChatListScope.main,
        chat(1, unread: 3, muted: true),
        false,
        false,
      ),
      (
        'All: muted counted when the user counts them',
        ChatListScope.main,
        chat(1, unread: 3, muted: true),
        true,
        true,
      ),
      (
        'All: a muted chat with a mention counts',
        ChatListScope.main,
        chat(1, unread: 1, mentions: 1, muted: true),
        false,
        true,
      ),
      (
        'All: archived left out',
        ChatListScope.main,
        chat(1, unread: 3, folder: ChatFolder.archive),
        true,
        false,
      ),
      (
        'archive: archived, muted too',
        ChatListScope.archive,
        chat(1, unread: 3, muted: true, folder: ChatFolder.archive),
        false,
        true,
      ),
      (
        'a filter counts muted chats it includes',
        const ChatListScope.filter(_work),
        chat(1, unread: 3, muted: true, kind: ChatKind.group),
        false,
        true,
      ),
      (
        'a filter counts archived chats it includes',
        const ChatListScope.filter(_work),
        chat(1, unread: 3, kind: ChatKind.group, folder: ChatFolder.archive),
        false,
        true,
      ),
      (
        'a filter leaves out what it does not include',
        const ChatListScope.filter(_work),
        chat(1, unread: 3),
        false,
        false,
      ),
      (
        'an unknown filter counts nothing',
        const ChatListScope.filter(ChatFilterId(9)),
        chat(1, unread: 3),
        false,
        false,
      ),
    ];
    for (final (name, scope, summary, countMuted, counted) in rows) {
      test(name, () {
        expect(
          ChatFilterCounter(
            countMuted: countMuted,
          ).count(scope, [summary], filters: filters),
          counted ? 1 : 0,
        );
      });
    }

    test('counts chats, whatever their messages', () {
      expect(
        const ChatFilterCounter().count(ChatListScope.main, [
          chat(1, unread: 30),
          chat(2, unread: 1),
          chat(3),
        ]),
        2,
      );
    });
  });

  group('ChatListDataSource filters', () {
    test('notifies a change of the filters, never an equal one; a filter\'s '
        'chats follow its rule', () {
      final fake = FakeChatListCommands([
        chat(1, kind: ChatKind.group),
        chat(2),
      ]);
      addTearDown(fake.data.dispose);
      final heard = <ChatFilters>[];
      fake.data.addFiltersListener(heard.add);
      expect(fake.data.chatsOf(const ChatListScope.filter(_work)), isEmpty);

      fake.serverFilters = ChatFilters([_workFilter()]);
      fake.serverFilters = ChatFilters([_workFilter()]);

      expect(heard, hasLength(1));
      expect(
        [
          for (final c in fake.data.chatsOf(const ChatListScope.filter(_work)))
            c.chat,
        ],
        [chatId(1)],
      );
      expect(fake.data.chatsIn(ChatFolder.main), hasLength(2));
    });
  });

  group('ChatListLocalChanges filters', () {
    final server = ChatFilters([_workFilter()]);
    final shown = ChatFilters([_workFilter(), _unreadFilter()]);

    test('a put shows over the server\'s', () {
      final local = ChatListLocalChanges()..applyFilters(server);
      local.putFilters(shown);
      expect(local.applyFilters(server), shown);
      expect(local.isEmpty, isFalse);
    });

    test('refused: the server\'s show again at once', () {
      final local = ChatListLocalChanges()..applyFilters(server);
      var notified = 0;
      local
        ..addListener(() => notified++)
        ..putFilters(shown)
        ..settleFilters(applied: false);
      expect(local.applyFilters(server), server);
      expect(local.pendingFilters, isNull);
      expect(notified, 2);
    });

    test('applied: kept until the server\'s agree or next change', () {
      final local = ChatListLocalChanges()..applyFilters(server);
      local
        ..putFilters(shown)
        ..settleFilters(applied: true);
      expect(local.applyFilters(server), shown, reason: 'no flicker back');
      expect(local.applyFilters(shown), shown);
      expect(local.pendingFilters, isNull);
    });

    test('applied while the server agrees already: gone', () {
      final local = ChatListLocalChanges()..applyFilters(shown);
      local
        ..putFilters(shown)
        ..settleFilters(applied: true);
      expect(local.pendingFilters, isNull);
    });

    test('two writes: the first answer keeps the second\'s change', () {
      final local = ChatListLocalChanges()..applyFilters(server);
      local
        ..putFilters(shown)
        ..putFilters(ChatFilters([_unreadFilter()]))
        ..settleFilters(applied: true);
      expect(local.applyFilters(shown), ChatFilters([_unreadFilter()]));
      local.settleFilters(applied: true);
      expect(local.applyFilters(shown), ChatFilters([_unreadFilter()]));
      expect(
        local.applyFilters(ChatFilters([_unreadFilter()])),
        ChatFilters([_unreadFilter()]),
      );
      expect(local.pendingFilters, isNull);
    });
  });

  group('OptimisticChatListCommands in a filter', () {
    FakeChatListCommands commandsOf(
      ChatFilters filters, {
      ChatListActionPolicy policy = const ChatListActionPolicy(),
    }) {
      final fake = FakeChatListCommands(
        [
          chat(1, kind: ChatKind.group),
          chat(2, kind: ChatKind.group),
          chat(3, kind: ChatKind.group, pinned: 0),
        ],
        filters: filters,
        policy: policy,
      );
      addTearDown(fake.data.dispose);
      return fake;
    }

    const scope = ChatListScope.filter(_work);

    test('pins among the filter\'s own pins, new ones on top; the main '
        'list\'s pins untouched', () {
      final fake = commandsOf(
        ChatFilters([
          _workFilter(pinned: [chatId(1)]),
        ]),
      );
      expect(
        fake.setPinned([chatId(2)], pinned: true, scope: scope),
        const ChatListCommandResult.done(),
      );
      expect(fake.filterWrites, [
        ChatFilterWrite.pin(_work, chatId(2), pinned: true),
      ]);
      expect(fake.data.filters.byId(_work)!.pinned, [chatId(2), chatId(1)]);
      expect(
        [for (final c in fake.data.chatsOf(scope)) (c.chat, c.pinnedRank)],
        [(chatId(2), 0), (chatId(1), 1), (chatId(3), null)],
      );
      expect(fake.writes, isEmpty);
      expect(fake.data.chatOf(chatId(3))!.pinnedRank, 0);
    });

    test('unpins; a chat not pinned there writes nothing', () {
      final fake = commandsOf(
        ChatFilters([
          _workFilter(pinned: [chatId(1)]),
        ]),
      );
      fake
        ..setPinned([chatId(2)], pinned: false, scope: scope)
        ..setPinned([chatId(1)], pinned: false, scope: scope);
      expect(fake.filterWrites, [
        ChatFilterWrite.pin(_work, chatId(1), pinned: false),
      ]);
      expect(fake.data.filters.byId(_work)!.pinned, isEmpty);
    });

    test('pins up to the chats a filter names, less its always shown', () {
      final fake = commandsOf(
        ChatFilters([
          _workFilter(pinned: [chatId(1)], always: [chatId(3)]),
        ]),
        policy: const ChatListActionPolicy(filterChatLimit: 2),
      );
      expect(
        fake.setPinned([chatId(2)], pinned: true, scope: scope),
        const ChatListCommandResult.pinLimit(1),
      );
      expect(fake.filterWrites, isEmpty);
    });

    test('reorders the filter\'s pins; a chat not pinned there is refused', () {
      final fake = commandsOf(
        ChatFilters([
          _workFilter(pinned: [chatId(1), chatId(2), chatId(3)]),
        ]),
      );
      fake
        ..reorderPinned([chatId(3), chatId(1)], scope: scope)
        ..reorderPinned([chatId(9)], scope: scope);
      expect(fake.filterWrites, [
        ChatFilterWrite.pinnedOrder(_work, [chatId(2), chatId(3), chatId(1)]),
      ]);
    });

    test('a refused write shows the server\'s filters again', () {
      final filters = ChatFilters([_workFilter()]);
      final fake = commandsOf(filters)
        ..setPinned([chatId(1)], pinned: true, scope: scope);
      expect(fake.data.filters, isNot(filters));
      fake.settleFilters(applied: false);
      expect(fake.data.filters, filters);
    });
  });

  group('OptimisticChatListCommands on the filters', () {
    FakeChatListCommands commandsOf(
      ChatFilters filters, {
      ChatListActionPolicy policy = const ChatListActionPolicy(),
    }) {
      final fake = FakeChatListCommands(
        [chat(1), chat(2)],
        filters: filters,
        policy: policy,
      );
      addTearDown(fake.data.dispose);
      return fake;
    }

    test('saves a new filter last, and an edit in place', () {
      final fake = commandsOf(ChatFilters([_workFilter()]));
      final fresh = ChatFilter(
        id: fake.data.filters.nextId,
        title: 'Personal',
        kinds: ChatFilterKinds.contacts | ChatFilterKinds.nonContacts,
        excludeArchived: true,
      );
      fake
        ..saveFilter(fresh)
        ..saveFilter(_workFilter().copyWith(title: 'Job'));
      expect(fresh.id, const ChatFilterId(3));
      expect(fake.data.filters.ids, [_work, fresh.id]);
      expect(fake.data.filters.byId(_work)!.title, 'Job');
      expect(fake.filterWrites, [
        ChatFilterWrite.save(fresh),
        ChatFilterWrite.save(_workFilter().copyWith(title: 'Job')),
      ]);
    });

    test('a filter saved as it is writes nothing', () {
      final fake = commandsOf(ChatFilters([_workFilter()]))
        ..saveFilter(_workFilter());
      expect(fake.filterWrites, isEmpty);
    });

    test('refuses a filter past the account\'s limit and one naming too '
        'many chats', () {
      final fake = commandsOf(
        ChatFilters([_workFilter()]),
        policy: const ChatListActionPolicy(filterLimit: 1, filterChatLimit: 1),
      );
      expect(
        fake.saveFilter(_unreadFilter()),
        const ChatListCommandResult.filterLimit(1),
      );
      expect(
        fake.addToFilter([chatId(1), chatId(2)], _work),
        const ChatListCommandResult.filterChatLimit(1),
      );
      expect(fake.filterWrites, isEmpty);
    });

    test('refuses an empty title and one past the limit', () {
      final fake = commandsOf(ChatFilters.empty);
      expect(
        () => fake.saveFilter(ChatFilter(id: _work, title: '  ')),
        throwsArgumentError,
      );
      expect(
        () => fake.saveFilter(ChatFilter(id: _work, title: 'a' * 13)),
        throwsArgumentError,
      );
      fake.saveFilter(ChatFilter(id: _work, title: '\u{1F44D}' * 12));
      expect(fake.filterWrites, hasLength(1));
    });

    test('deletes and reorders', () {
      final fake = commandsOf(ChatFilters([_workFilter(), _unreadFilter()]))
        ..reorderFilters([_unread, _work])
        ..reorderFilters([_unread, _work])
        ..deleteFilter(_work)
        ..deleteFilter(_work);
      expect(fake.filterWrites, [
        const ChatFilterWrite.order([_unread, _work]),
        const ChatFilterWrite.delete(_work),
      ]);
      expect(fake.data.filters.ids, [_unread]);
    });

    test('adds chats always, and removes them for good', () {
      final fake = commandsOf(
        ChatFilters([
          _workFilter(pinned: [chatId(2)]),
        ]),
      )..addToFilter([chatId(1)], _work);
      expect(fake.data.filters.byId(_work)!.always, {chatId(1)});
      expect(
        fake.data.chatsOf(const ChatListScope.filter(_work)),
        hasLength(2),
      );

      fake.removeFromFilter([chatId(1), chatId(2)], _work);
      final filter = fake.data.filters.byId(_work)!;
      expect(filter.always, isEmpty);
      expect(filter.pinned, isEmpty);
      expect(filter.never, {chatId(1), chatId(2)});
      expect(fake.filterWrites, hasLength(2));
    });

    test('without a filter writer the commands change nothing', () {
      final local = ChatListLocalChanges();
      final data = FakeChatListData(
        [chat(1)],
        local: local,
        filters: ChatFilters([_workFilter()]),
      );
      addTearDown(data.dispose);
      final commands = OptimisticChatListCommands(
        data: data,
        local: local,
        write: (_, _) {},
        writePinnedOrder: (_, _) {},
      )..deleteFilter(_work);
      expect(commands.writeFilter, isNull);
      expect(data.filters.ids, [_work]);
    });
  });

  group('ChatListController scope', () {
    test('shows a filter; the folder listeners hear only a folder change', () {
      final controller = ChatListController(folder: ChatFolder.archive);
      addTearDown(controller.dispose);
      final scopes = <ChatListScope>[];
      final folders = <ChatFolder>[];
      controller
        ..addScopeListener(scopes.add)
        ..addFolderListener(folders.add)
        ..showScope(const ChatListScope.filter(_work))
        ..showScope(const ChatListScope.filter(_work))
        ..showScope(const ChatListScope.filter(_unread))
        ..showFolder(ChatFolder.main);
      expect(scopes, [
        const ChatListScope.filter(_work),
        const ChatListScope.filter(_unread),
        ChatListScope.main,
      ]);
      expect(folders, [ChatFolder.main]);
      expect(controller.folder, ChatFolder.main);
    });

    test('a back on a filter shows "All chats"; selection ends first', () {
      final controller = ChatListController(
        scope: const ChatListScope.filter(_work),
      );
      addTearDown(controller.dispose);
      controller.toggle(chatId(1));
      expect(controller.backStep, ChatListBackStep.endSelection);
      expect(controller.back(), isTrue);
      expect(controller.backStep, ChatListBackStep.allChats);
      expect(controller.back(), isTrue);
      expect(controller.scope, ChatListScope.main);
      expect(controller.backStep, ChatListBackStep.leave);
      expect(controller.back(), isFalse);
    });

    test('a row swipes in a filter as a filter\'s row', () {
      final controller = ChatListController(
        scope: const ChatListScope.filter(_work),
        swipeAction: ChatSwipeAction.archive,
      );
      addTearDown(controller.dispose);
      // Archive inside a user folder: the row does not swipe.
      expect(
        controller.swipeOf(chat(1), policy: ChatListSwipePolicy.$Android),
        isNull,
      );
    });
  });
}
