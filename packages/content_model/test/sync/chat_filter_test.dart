import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

DateTime _at(int minute) => DateTime.utc(2026, 1, 1, 0, minute);

CachedChatId _id(int n) => CachedChatId('chat.$n');

ChatSummary _chat(
  int n, {
  ChatKind kind = ChatKind.direct,
  bool contact = false,
  bool bot = false,
  bool muted = false,
  bool archived = false,
  int unread = 0,
  int mentions = 0,
  bool marked = false,
  int? top,
  int? pinned,
}) => ChatSummary(
  chat: _id(n),
  title: 'title',
  kind: kind,
  contact: contact,
  bot: bot,
  muted: muted,
  folder: archived ? ChatFolder.archive : ChatFolder.main,
  unreadCount: unread,
  unreadMentions: mentions,
  markedUnread: marked,
  pinnedRank: pinned,
  topMessage: ChatTopMessage(
    id: top ?? n,
    sender: 'peer',
    date: _at(top ?? n),
    preview: MessagePreview.text('p'),
    outgoing: false,
  ),
);

ChatFilter _filter({
  ChatFilterKinds kinds = ChatFilterKinds.all,
  bool excludeMuted = false,
  bool excludeRead = false,
  bool excludeArchived = false,
  List<CachedChatId> always = const [],
  List<CachedChatId> never = const [],
  List<CachedChatId> pinned = const [],
}) => ChatFilter(
  id: const ChatFilterId(1),
  title: 'Folder',
  kinds: kinds,
  excludeMuted: excludeMuted,
  excludeRead: excludeRead,
  excludeArchived: excludeArchived,
  always: always,
  never: never,
  pinned: pinned,
);

void main() {
  group('ChatFilterKinds', () {
    test('a chat is of one kind', () {
      final rows = <(ChatSummary, ChatFilterKinds)>[
        (_chat(1), ChatFilterKinds.nonContacts),
        (_chat(1, contact: true), ChatFilterKinds.contacts),
        (_chat(1, bot: true), ChatFilterKinds.bots),
        (_chat(1, bot: true, contact: true), ChatFilterKinds.bots),
        (_chat(1, kind: ChatKind.group), ChatFilterKinds.groups),
        (_chat(1, kind: ChatKind.channel), ChatFilterKinds.channels),
        (_chat(1, kind: ChatKind.group, contact: true), ChatFilterKinds.groups),
      ];
      for (final (chat, kind) in rows) {
        expect(ChatFilterKinds.of(chat), kind, reason: '$chat');
      }
    });

    test('combines, contains, removes, and refuses unknown bits', () {
      final kinds = ChatFilterKinds.contacts | ChatFilterKinds.groups;
      expect(kinds.value, 0x05);
      expect(kinds.contains(ChatFilterKinds.groups), isTrue);
      expect(kinds.contains(ChatFilterKinds.bots), isFalse);
      expect(kinds.without(ChatFilterKinds.groups), ChatFilterKinds.contacts);
      expect(ChatFilterKinds.none.isEmpty, isTrue);
      expect(ChatFilterKinds(0x1f), ChatFilterKinds.all);
      expect(() => ChatFilterKinds(0x20), throwsArgumentError);
    });
  });

  group('ChatFilter.includes, rule by rule', () {
    final rows = <(String, ChatFilter, ChatSummary, bool)>[
      (
        'a chat named by always and never is always shown',
        _filter(always: [_id(1)], never: [_id(1)]),
        _chat(1),
        true,
      ),
      ('never out', _filter(never: [_id(1)]), _chat(1), false),
      (
        'always in, whatever the kind',
        _filter(kinds: ChatFilterKinds.none, always: [_id(1)]),
        _chat(1),
        true,
      ),
      (
        'pinned in, whatever the exclusions',
        _filter(excludeArchived: true, pinned: [_id(1)]),
        _chat(1, archived: true),
        true,
      ),
      (
        'archived out when archived is excluded',
        _filter(excludeArchived: true),
        _chat(1, archived: true),
        false,
      ),
      ('archived in otherwise', _filter(), _chat(1, archived: true), true),
      (
        'muted out when muted is excluded',
        _filter(excludeMuted: true),
        _chat(1, muted: true, unread: 3),
        false,
      ),
      (
        'muted with a mention kept',
        _filter(excludeMuted: true),
        _chat(1, muted: true, unread: 1, mentions: 1),
        true,
      ),
      (
        'read out when read is excluded',
        _filter(excludeRead: true),
        _chat(1),
        false,
      ),
      (
        'marked unread kept',
        _filter(excludeRead: true),
        _chat(1, marked: true),
        true,
      ),
      ('unread kept', _filter(excludeRead: true), _chat(1, unread: 2), true),
      (
        'a mention kept',
        _filter(excludeRead: true),
        _chat(1, mentions: 1),
        true,
      ),
      (
        'a contact by kind',
        _filter(kinds: ChatFilterKinds.contacts),
        _chat(1, contact: true),
        true,
      ),
      (
        'a non-contact is not a contact',
        _filter(kinds: ChatFilterKinds.contacts),
        _chat(1),
        false,
      ),
      (
        'a bot only by bots',
        _filter(kinds: ChatFilterKinds.contacts | ChatFilterKinds.nonContacts),
        _chat(1, bot: true),
        false,
      ),
      ('bots', _filter(kinds: ChatFilterKinds.bots), _chat(1, bot: true), true),
      (
        'groups',
        _filter(kinds: ChatFilterKinds.groups),
        _chat(1, kind: ChatKind.group),
        true,
      ),
      (
        'channels are not groups',
        _filter(kinds: ChatFilterKinds.groups),
        _chat(1, kind: ChatKind.channel),
        false,
      ),
      (
        'no kind, no set: nothing',
        _filter(kinds: ChatFilterKinds.none),
        _chat(1, contact: true),
        false,
      ),
    ];
    for (final (name, filter, chat, included) in rows) {
      test(name, () => expect(filter.includes(chat), included));
    }
  });

  group('ChatFilter', () {
    test('makes its sets canonical', () {
      final filter = _filter(
        always: [_id(1), _id(2)],
        never: [_id(2), _id(3), _id(4)],
        pinned: [_id(4), _id(1), _id(4)],
      );
      expect(filter.pinned, [_id(4), _id(1)]);
      expect(filter.always, {_id(2)});
      expect(filter.never, {_id(3)});
      expect(filter.namedCount, 3);
    });

    test('orders its own pins first, then the newest, ignoring the '
        'main list\'s pins', () {
      final filter = _filter(pinned: [_id(3), _id(1)]);
      final chats = [
        _chat(1, top: 1),
        _chat(2, top: 9),
        _chat(3, top: 2),
        _chat(4, top: 5, pinned: 0),
        _chat(5, top: 7),
      ];
      expect(
        [for (final chat in filter.select(chats)) chat.chat],
        [_id(3), _id(1), _id(2), _id(5), _id(4)],
      );
    });

    test('select leaves out what it does not include', () {
      final filter = _filter(kinds: ChatFilterKinds.groups);
      expect(
        filter.select([_chat(1), _chat(2, kind: ChatKind.group)]).single.chat,
        _id(2),
      );
    });

    test('equality is by value, sets unordered', () {
      expect(
        _filter(always: [_id(1), _id(2)]),
        _filter(always: [_id(2), _id(1)]),
      );
      expect(
        _filter(pinned: [_id(1), _id(2)]) == _filter(pinned: [_id(2), _id(1)]),
        isFalse,
      );
      expect(_filter().copyWith(title: 'Other'), isNot(_filter()));
    });

    test('keeps the title out of toString', () {
      expect('${_filter()}', isNot(contains('Folder')));
    });
  });

  group('ChatFilters', () {
    ChatFilter named(int id) => ChatFilter(id: ChatFilterId(id), title: 'F$id');

    test('refuses an id twice', () {
      expect(() => ChatFilters([named(1), named(1)]), throwsArgumentError);
    });

    test('puts in place or last, removes, reorders', () {
      final filters = ChatFilters([named(1), named(2), named(3)]);
      final renamed = named(2).copyWith(title: 'New');

      expect(filters.put(renamed).all, [named(1), renamed, named(3)]);
      expect(filters.put(named(4)).ids, [1, 2, 3, 4]);
      expect(filters.remove(const ChatFilterId(2)).ids, [1, 3]);
      expect(
        filters.reorder(const [ChatFilterId(3), ChatFilterId(1)]).ids,
        [2, 3, 1],
        reason: 'one it does not name stays first',
      );
      expect(filters.reorder(const [ChatFilterId(9), ChatFilterId(2)]).ids, [
        1,
        3,
        2,
      ]);
      expect(filters.byId(const ChatFilterId(9)), isNull);
    });
  });
}
