import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

const _a = CachedChatId('chat.a');
const _b = CachedChatId('chat.b');
const _absent = CachedChatId('chat.absent');

DateTime _at(int minute) => DateTime.utc(2026, 1, 1, 0, minute);

CachedMessage _message(int id, {int minute = 0}) => CachedMessage(
  id: id,
  sender: 'peer',
  createdAt: _at(minute == 0 ? id : minute),
  updatedAt: _at(minute == 0 ? id : minute),
  body: 'body $id',
);

ChatTopMessage _top(int id, {String preview = 'p', bool outgoing = false}) =>
    ChatTopMessage(
      id: id,
      sender: 'peer',
      date: _at(id),
      preview: MessagePreview.text(preview),
      outgoing: outgoing,
    );

final _draft = ChatDraft(text: const RichText.plain('draft'), date: _at(30));

ChatSummary _summary(
  CachedChatId chat, {
  ChatTopMessage? top,
  int unread = 0,
  int mentions = 0,
  int reactions = 0,
  int readInbox = 0,
  int readOutbox = 0,
  bool markedUnread = false,
  int? pinned,
  ChatDraft? draft,
}) => ChatSummary(
  chat: chat,
  title: 'title',
  topMessage: top,
  unreadCount: unread,
  unreadMentions: mentions,
  unreadReactions: reactions,
  readInboxMaxId: readInbox,
  readOutboxMaxId: readOutbox,
  markedUnread: markedUnread,
  pinnedRank: pinned,
  draft: draft,
);

/// One row: the list before, the update, and what the patch leaves.
typedef _Row = ({
  String name,
  List<ChatSummary> before,
  SyncUpdate update,
  List<ChatSummary> after,
  Set<CachedChatId> upserted,
  Set<CachedChatId> removed,
  Set<CachedChatId> toFetch,
});

// The chat list's patch table: update kind × chat present or absent.
final List<_Row> _table = [
  (
    name: 'newMessage incoming, present: top, unread +1',
    before: [_summary(_a, top: _top(5), unread: 1, readInbox: 4)],
    update: SyncUpdate.newMessage(
      _a,
      _message(6),
      preview: MessagePreview.text('six'),
    ),
    after: [
      _summary(_a, top: _top(6, preview: 'six'), unread: 2, readInbox: 4),
    ],
    upserted: {_a},
    removed: {},
    toFetch: {},
  ),
  (
    name: "newMessage incoming, present: the server's unread count wins",
    before: [_summary(_a, top: _top(5), unread: 1, readInbox: 4)],
    update: SyncUpdate.newMessage(
      _a,
      _message(6),
      preview: MessagePreview.text('six'),
      unreadCount: 7,
    ),
    after: [
      _summary(_a, top: _top(6, preview: 'six'), unread: 7, readInbox: 4),
    ],
    upserted: {_a},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'newMessage incoming mentioning the user: mentions +1',
    before: [_summary(_a, top: _top(5), readInbox: 5)],
    update: SyncUpdate.newMessage(
      _a,
      _message(6),
      preview: MessagePreview.text('six'),
      mentionsMe: true,
    ),
    after: [
      _summary(
        _a,
        top: _top(6, preview: 'six'),
        unread: 1,
        mentions: 1,
        readInbox: 5,
      ),
    ],
    upserted: {_a},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'newMessage older than the top: nothing changes',
    before: [_summary(_a, top: _top(9), unread: 1)],
    update: SyncUpdate.newMessage(
      _a,
      _message(6),
      preview: MessagePreview.text('six'),
    ),
    after: [_summary(_a, top: _top(9), unread: 1)],
    upserted: {},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'newMessage outgoing: top, unread untouched, draft cleared',
    before: [_summary(_a, top: _top(5), unread: 2, draft: _draft)],
    update: SyncUpdate.newMessage(
      _a,
      _message(6),
      preview: MessagePreview.text('six'),
      outgoing: true,
      clientMessageId: 'c1',
    ),
    after: [
      _summary(_a, top: _top(6, preview: 'six', outgoing: true), unread: 2),
    ],
    upserted: {_a},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'newMessage, absent: fetched',
    before: [_summary(_a)],
    update: SyncUpdate.newMessage(
      _absent,
      _message(1),
      preview: MessagePreview.text('one'),
    ),
    after: [_summary(_a)],
    upserted: {},
    removed: {},
    toFetch: {_absent},
  ),
  (
    name: "editMessage of the top: the top's preview",
    before: [_summary(_a, top: _top(5))],
    update: SyncUpdate.editMessage(
      _a,
      _message(5),
      preview: MessagePreview.text('edited'),
    ),
    after: [_summary(_a, top: _top(5, preview: 'edited'))],
    upserted: {_a},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'editMessage of another message: nothing changes',
    before: [_summary(_a, top: _top(5))],
    update: SyncUpdate.editMessage(
      _a,
      _message(3),
      preview: MessagePreview.text('edited'),
    ),
    after: [_summary(_a, top: _top(5))],
    upserted: {},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'editMessage, absent: fetched',
    before: [],
    update: SyncUpdate.editMessage(
      _absent,
      _message(3),
      preview: MessagePreview.text('edited'),
    ),
    after: [],
    upserted: {},
    removed: {},
    toFetch: {_absent},
  ),
  (
    name: "deleteMessages of the top: the server's new top and counts",
    before: [_summary(_a, top: _top(5), unread: 3, mentions: 1)],
    update: SyncUpdate.deleteMessages(
      _a,
      const [5],
      topChanged: true,
      newTop: _top(4),
      unreadCount: 2,
      unreadMentions: 0,
    ),
    after: [_summary(_a, top: _top(4), unread: 2)],
    upserted: {_a},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'deleteMessages emptying the chat: no top',
    before: [_summary(_a, top: _top(5))],
    update: const SyncUpdate.deleteMessages(_a, [5], topChanged: true),
    after: [_summary(_a)],
    upserted: {_a},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'deleteMessages below the top, no counts: nothing changes',
    before: [_summary(_a, top: _top(5), unread: 3)],
    update: const SyncUpdate.deleteMessages(_a, [2]),
    after: [_summary(_a, top: _top(5), unread: 3)],
    upserted: {},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'deleteMessages, absent: fetched',
    before: [],
    update: const SyncUpdate.deleteMessages(_absent, [2]),
    after: [],
    upserted: {},
    removed: {},
    toFetch: {_absent},
  ),
  (
    name: 'readInbox: mark raised, the server count, mentions capped',
    before: [_summary(_a, top: _top(9), unread: 5, mentions: 3, reactions: 1)],
    update: const SyncUpdate.readInbox(_a, maxId: 7, stillUnread: 2),
    after: [
      _summary(
        _a,
        top: _top(9),
        unread: 2,
        mentions: 2,
        reactions: 1,
        readInbox: 7,
      ),
    ],
    upserted: {_a},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'readInbox to the end: the manual mark cleared, the reactions stay',
    before: [
      _summary(
        _a,
        top: _top(9),
        unread: 5,
        mentions: 3,
        reactions: 1,
        markedUnread: true,
      ),
    ],
    update: const SyncUpdate.readInbox(_a, maxId: 9, stillUnread: 0),
    after: [_summary(_a, top: _top(9), reactions: 1, readInbox: 9)],
    upserted: {_a},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'readInbox below the mark: nothing changes',
    before: [_summary(_a, unread: 1, readInbox: 8)],
    update: const SyncUpdate.readInbox(_a, maxId: 7, stillUnread: 2),
    after: [_summary(_a, unread: 1, readInbox: 8)],
    upserted: {},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'readInbox, absent: fetched',
    before: [],
    update: const SyncUpdate.readInbox(_absent, maxId: 7, stillUnread: 0),
    after: [],
    upserted: {},
    removed: {},
    toFetch: {_absent},
  ),
  (
    name: 'readOutbox: mark raised',
    before: [_summary(_a, readOutbox: 3)],
    update: const SyncUpdate.readOutbox(_a, maxId: 6),
    after: [_summary(_a, readOutbox: 6)],
    upserted: {_a},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'readOutbox below the mark: nothing changes',
    before: [_summary(_a, readOutbox: 6)],
    update: const SyncUpdate.readOutbox(_a, maxId: 3),
    after: [_summary(_a, readOutbox: 6)],
    upserted: {},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'readOutbox, absent: fetched',
    before: [],
    update: const SyncUpdate.readOutbox(_absent, maxId: 3),
    after: [],
    upserted: {},
    removed: {},
    toFetch: {_absent},
  ),
  (
    name: 'chatSummary, present: replaced',
    before: [_summary(_a, unread: 1)],
    update: SyncUpdate.chatSummary(_summary(_a, pinned: 0)),
    after: [_summary(_a, pinned: 0)],
    upserted: {_a},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'chatSummary, absent: added',
    before: [],
    update: SyncUpdate.chatSummary(_summary(_b)),
    after: [_summary(_b)],
    upserted: {_b},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'chatRemoved, present: removed',
    before: [_summary(_a), _summary(_b)],
    update: const SyncUpdate.chatRemoved(_a),
    after: [_summary(_b)],
    upserted: {},
    removed: {_a},
    toFetch: {},
  ),
  (
    name: 'chatRemoved, absent: nothing',
    before: [_summary(_a)],
    update: const SyncUpdate.chatRemoved(_absent),
    after: [_summary(_a)],
    upserted: {},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'pinnedOrder: ranks set, the others unpinned, absent ones fetched',
    before: [_summary(_a, pinned: 0), _summary(_b)],
    update: const SyncUpdate.pinnedOrder([_b, _absent]),
    after: [_summary(_a), _summary(_b, pinned: 0)],
    upserted: {_a, _b},
    removed: {},
    toFetch: {_absent},
  ),
  (
    name: 'draft, present: set',
    before: [_summary(_a)],
    update: SyncUpdate.draft(_a, _draft),
    after: [_summary(_a, draft: _draft)],
    upserted: {_a},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'draft, present: cleared',
    before: [_summary(_a, draft: _draft)],
    update: const SyncUpdate.draft(_a, null),
    after: [_summary(_a)],
    upserted: {_a},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'draft, absent: fetched',
    before: [],
    update: SyncUpdate.draft(_absent, _draft),
    after: [],
    upserted: {},
    removed: {},
    toFetch: {_absent},
  ),
  (
    name: 'chatTooLong, present: fetched again',
    before: [_summary(_a)],
    update: const SyncUpdate.chatTooLong(_a),
    after: [_summary(_a)],
    upserted: {},
    removed: {},
    toFetch: {_a},
  ),
  (
    name: 'chatTooLong, absent: fetched',
    before: [],
    update: const SyncUpdate.chatTooLong(_absent),
    after: [],
    upserted: {},
    removed: {},
    toFetch: {_absent},
  ),
  (
    name: 'messageReactions, present: nothing, not fetched',
    before: [_summary(_a, top: _top(5))],
    update: SyncUpdate.messageReactions(
      _a,
      5,
      MessageReactions(const [ReactionCount(Reaction.emoji('👍'), count: 1)]),
    ),
    after: [_summary(_a, top: _top(5))],
    upserted: {},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'messageReactions, absent: nothing, not fetched',
    before: [],
    update: SyncUpdate.messageReactions(
      _absent,
      5,
      MessageReactions(const [ReactionCount(Reaction.emoji('👍'), count: 1)]),
    ),
    after: [],
    upserted: {},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'contentOpened, present: nothing, not fetched',
    before: [_summary(_a, top: _top(5))],
    update: const SyncUpdate.contentOpened(_a, [5]),
    after: [_summary(_a, top: _top(5))],
    upserted: {},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'contentOpened, absent: nothing, not fetched',
    before: [],
    update: const SyncUpdate.contentOpened(_absent, [5]),
    after: [],
    upserted: {},
    removed: {},
    toFetch: {},
  ),
  (
    name: 'unknown: nothing',
    before: [_summary(_a)],
    update: const SyncUpdate.unknown('future.kind'),
    after: [_summary(_a)],
    upserted: {},
    removed: {},
    toFetch: {},
  ),
];

void main() {
  group('ChatListPatch table', () {
    for (final row in _table) {
      test(row.name, () {
        final patch = ChatListPatch({
          for (final summary in row.before) summary.chat: summary,
        })..apply(row.update);

        expect(
          patch.chats.values.toList()..sort(ChatSummary.compare),
          row.after..sort(ChatSummary.compare),
        );
        expect({for (final s in patch.upserted) s.chat}, row.upserted);
        expect(patch.removed, row.removed);
        expect(patch.toFetch, row.toFetch);
      });
    }
  });

  group('ChatListPatch', () {
    test('never changes the map it was given', () {
      final before = {_a: _summary(_a)};

      ChatListPatch(before).apply(
        SyncUpdate.newMessage(
          _a,
          _message(1),
          preview: MessagePreview.text('one'),
        ),
      );

      expect(before, {_a: _summary(_a)});
    });

    test('a new message moves its chat up the list, a pinned one stays', () {
      final patch =
          ChatListPatch({
            _a: _summary(_a, top: _top(5)),
            _b: _summary(_b, top: _top(9)),
            _absent: _summary(_absent, pinned: 0),
          })..apply(
            SyncUpdate.newMessage(
              _a,
              _message(10),
              preview: MessagePreview.text('ten'),
            ),
          );

      final order = [
        for (final s in patch.chats.values.toList()..sort(ChatSummary.compare))
          s.chat,
      ];
      expect(order, [_absent, _a, _b]);
    });

    test('a draft dates its chat as a message would', () {
      final patch = ChatListPatch({
        _a: _summary(_a, top: _top(5)),
        _b: _summary(_b, top: _top(9)),
      })..apply(SyncUpdate.draft(_a, _draft));

      final order = [
        for (final s in patch.chats.values.toList()..sort(ChatSummary.compare))
          s.chat,
      ];
      expect(order, [_a, _b]);
    });

    test('a top message whose content went once opened is not told by it '
        'any more', () {
      final once = MessagePreview.of(
        const RichText.plain('listen'),
        media: [
          MediaItem(
            id: const MediaItemId('5.0'),
            descriptor: const ContentDescriptor(
              key: ContentKey.document('voice'),
            ),
            kind: MediaItemKind.voice,
            lifetime: MediaLifetime.once,
          ),
        ],
      );
      final patch = ChatListPatch({
        _a: _summary(
          _a,
          top: ChatTopMessage(
            id: 5,
            sender: 'peer',
            date: _at(5),
            preview: once,
            outgoing: false,
          ),
        ),
      });

      patch.apply(const SyncUpdate.contentOpened(_a, [4]));
      expect(patch.chats[_a]!.topMessage!.preview, once);
      patch.apply(const SyncUpdate.contentOpened(_a, [5]));
      expect(patch.chats[_a]!.topMessage!.preview, isNot(once));
      expect(patch.chats[_a]!.topMessage!.preview.text.plain, isEmpty);
      expect([for (final s in patch.upserted) s.chat], [_a]);
    });

    test(
      'a top message that stays for some seconds goes when they are over',
      () {
        const timed = MessagePreview(
          kind: MessagePreviewKind.photo,
          viewOnce: true,
          staysFor: Duration(seconds: 3),
        );
        final patch = ChatListPatch({
          _a: _summary(
            _a,
            top: ChatTopMessage(
              id: 5,
              sender: 'peer',
              date: _at(5),
              preview: timed,
              outgoing: false,
            ),
          ),
        })..apply(SyncUpdate.contentOpened(_a, const [5], at: _at(6)));

        final preview = patch.chats[_a]!.topMessage!.preview;
        expect(preview.spent, isFalse);
        expect(preview.goesAt, _at(6).add(const Duration(seconds: 3)));
        expect([for (final s in patch.upserted) s.chat], [_a]);
      },
    );

    test('removed then added again in one write: upserted, not removed', () {
      final patch = ChatListPatch({_a: _summary(_a)})
        ..apply(const SyncUpdate.chatRemoved(_a))
        ..apply(SyncUpdate.chatSummary(_summary(_a, unread: 1)));

      expect(patch.removed, isEmpty);
      expect([for (final s in patch.upserted) s.chat], [_a]);
    });

    test('added then removed in one write: removed, not upserted', () {
      final patch = ChatListPatch({})
        ..apply(SyncUpdate.chatSummary(_summary(_b)))
        ..apply(const SyncUpdate.chatRemoved(_b));

      expect(patch.upserted, isEmpty);
      expect(patch.removed, {_b});
      expect(patch.chats, isEmpty);
    });
  });
}
