import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  DateTime at(int minute) => DateTime.utc(2026, 12, 7, 10, minute);

  ChatTopMessage top(int minute, {int id = 1}) => ChatTopMessage(
    id: id,
    sender: 'u',
    date: at(minute),
    preview: MessagePreview.text('p'),
    outgoing: false,
  );

  ChatSummary summary(
    String chat, {
    int? topAt,
    int? draftAt,
    int? pinnedRank,
  }) => ChatSummary(
    chat: CachedChatId(chat),
    title: chat,
    topMessage: topAt == null ? null : top(topAt),
    draft: draftAt == null
        ? null
        : ChatDraft(text: RichText('d'), date: at(draftAt)),
    pinnedRank: pinnedRank,
  );

  List<String> ordered(List<ChatSummary> chats) => [
    for (final chat in [...chats]..sort(ChatSummary.compare)) chat.chat,
  ];

  group('ChatOrder', () {
    // Rows: the chats as the server sends them, and the list order.
    final table =
        <({String rule, List<ChatSummary> chats, List<String> order})>[
          (
            rule: 'newest top message first',
            chats: [summary('a', topAt: 1), summary('b', topAt: 3)],
            order: ['b', 'a'],
          ),
          (
            rule: 'pinned chats above every unpinned one, however old',
            chats: [
              summary('a', topAt: 50),
              summary('b', topAt: 1, pinnedRank: 0),
            ],
            order: ['b', 'a'],
          ),
          (
            rule: 'pinned chats by rank, not by date',
            chats: [
              summary('a', topAt: 50, pinnedRank: 1),
              summary('b', topAt: 1, pinnedRank: 0),
            ],
            order: ['b', 'a'],
          ),
          (
            rule: 'a newer draft lifts a chat',
            chats: [summary('a', topAt: 5), summary('b', topAt: 1, draftAt: 9)],
            order: ['b', 'a'],
          ),
          (
            rule: 'an older draft does not lower a chat',
            chats: [summary('a', topAt: 5), summary('b', topAt: 7, draftAt: 2)],
            order: ['b', 'a'],
          ),
          (
            rule: 'a draft alone dates a chat with no message',
            chats: [summary('a', topAt: 5), summary('b', draftAt: 6)],
            order: ['b', 'a'],
          ),
          (
            rule: 'a chat with no date goes after every dated one',
            chats: [summary('a'), summary('b', topAt: 0)],
            order: ['b', 'a'],
          ),
          (
            rule: 'equal dates fall back to the chat id, ascending',
            chats: [summary('b', topAt: 4), summary('a', topAt: 4)],
            order: ['a', 'b'],
          ),
          (
            rule: 'equal ranks fall back to the date, then the chat id',
            chats: [
              summary('c', topAt: 1, pinnedRank: 2),
              summary('b', topAt: 9, pinnedRank: 2),
              summary('a', topAt: 1, pinnedRank: 2),
            ],
            order: ['b', 'a', 'c'],
          ),
        ];

    for (final row in table) {
      test(row.rule, () {
        expect(ordered(row.chats), row.order);
        expect(ordered(row.chats.reversed.toList()), row.order);
      });
    }

    test('dates compare as instants, whatever their zone', () {
      final utc = summary('a', topAt: 30);
      final local = ChatSummary(
        chat: const CachedChatId('a'),
        title: 'a',
        topMessage: ChatTopMessage(
          id: 1,
          sender: 'u',
          date: at(30).toLocal(),
          preview: MessagePreview.text('p'),
          outgoing: false,
        ),
      );

      expect(local.order, utc.order);
      expect(local.order.compareTo(utc.order), 0);
    });

    test('is the order key of its summary', () {
      final chat = summary('a', topAt: 3, draftAt: 8, pinnedRank: 4);

      expect(chat.order.pinnedRank, 4);
      expect(chat.order.date, at(8));
      expect(chat.order.chat, 'a');
    });
  });

  group('ChatSummary', () {
    test('is a value', () {
      expect(
        summary('a', topAt: 1, draftAt: 2, pinnedRank: 0),
        summary('a', topAt: 1, draftAt: 2, pinnedRank: 0),
      );
      expect(summary('a', topAt: 1).hashCode, summary('a', topAt: 1).hashCode);
      expect(summary('a', topAt: 1), isNot(summary('a', topAt: 2)));
    });

    test('defaults: nothing unread, main folder, not muted', () {
      final chat = summary('a');

      expect(chat.unreadCount, 0);
      expect(chat.unreadMentions, 0);
      expect(chat.unreadReactions, 0);
      expect(chat.readInboxMaxId, 0);
      expect(chat.readOutboxMaxId, 0);
      expect(chat.markedUnread, isFalse);
      expect(chat.folder, ChatFolder.main);
      expect(chat.muted, isFalse);
      expect(chat.kind, ChatKind.direct);
    });

    test('rejects negative counters', () {
      expect(
        () => ChatSummary(
          chat: const CachedChatId('a'),
          title: 'a',
          unreadCount: -1,
        ),
        throwsArgumentError,
      );
      expect(
        () => ChatSummary(
          chat: const CachedChatId('a'),
          title: 'a',
          unreadMentions: -1,
        ),
        throwsArgumentError,
      );
    });

    test('keeps user content out of its text form', () {
      final chat = ChatSummary(
        chat: const CachedChatId('a'),
        title: 'Secret title',
        topMessage: ChatTopMessage(
          id: 1,
          sender: 'u',
          date: at(1),
          preview: MessagePreview.text('secret preview'),
          outgoing: false,
        ),
      );

      expect(chat.toString(), isNot(contains('Secret')));
      expect(chat.toString(), isNot(contains('secret')));
      expect(chat.topMessage.toString(), isNot(contains('secret')));
    });
  });

  group('copyWith', () {
    test('keeps every field left out and sets the ones given', () {
      final before = summary('a', topAt: 1, draftAt: 2, pinnedRank: 3);
      expect(before.copyWith(), before);
      final after = before.copyWith(
        unreadCount: 4,
        markedUnread: true,
        folder: ChatFolder.archive,
        muted: true,
        pinnedRank: () => null,
        draft: () => null,
      );
      expect(after.unreadCount, 4);
      expect(after.markedUnread, isTrue);
      expect(after.folder, ChatFolder.archive);
      expect(after.muted, isTrue);
      expect(after.pinnedRank, isNull);
      expect(after.draft, isNull);
      expect(after.topMessage, before.topMessage);
      expect(after.order.date, at(1));
    });

    test('sets and clears the peer, which takes part in equality', () {
      final before = summary('a');
      final direct = before.copyWith(peer: () => const UserId(7));
      expect(direct.peer, const UserId(7));
      expect(direct, isNot(before));
      expect(direct.copyWith().peer, const UserId(7));
      expect(direct.copyWith(peer: () => null), before);
    });
  });

  group('saved and the rights', () {
    test('are not said unless given', () {
      final chat = summary('a');

      expect(chat.saved, isFalse);
      expect(chat.rights, isNull);
    });

    test('are kept, set and cleared, and take part in equality', () {
      const rights = EncodedChatRights('{"writes":false}');
      final before = summary('a');
      final after = before.copyWith(saved: true, rights: () => rights);

      expect((after.saved, after.rights), (true, rights));
      expect(after, isNot(before));
      expect(after, isNot(before.copyWith(saved: true)));
      expect(after.copyWith(unreadCount: 1).rights, rights);
      expect(after.copyWith(saved: false, rights: () => null), before);
    });

    test('a change of the rest leaves them: they are the server\'s to tell '
        'again', () {
      const rights = EncodedChatRights('r');
      final patch =
          ChatListPatch({
            const CachedChatId('a'): summary(
              'a',
            ).copyWith(rights: () => rights),
          })..apply(
            const SyncUpdate.readInbox(
              CachedChatId('a'),
              maxId: 3,
              stillUnread: 0,
            ),
          );

      expect(patch.chats[const CachedChatId('a')]?.rights, rights);
    });
  });

  group('ChatMute', () {
    final now = DateTime.utc(2026, 12, 9);

    test('off, until a date, for a duration, forever', () {
      expect(const ChatMute.off().mutedAt(now), isFalse);
      expect(
        ChatMute.until(now.subtract(const Duration(seconds: 1))).mutedAt(now),
        isFalse,
      );
      expect(
        ChatMute.forDuration(const Duration(hours: 1), now: now).mutedAt(now),
        isTrue,
      );
      expect(ChatMute.forever.mutedAt(now), isTrue);
      expect(ChatMute.forever.isForever, isTrue);
      expect(
        ChatMute.forever.until!.millisecondsSinceEpoch ~/ 1000,
        0x7fffffff,
      );
      expect(const ChatMute.off(), const ChatMute.off());
      expect(ChatMute.until(now), ChatMute.until(now));
    });
  });
}
