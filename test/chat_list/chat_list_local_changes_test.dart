import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// The optimistic patch of the chat list, one test per row of
/// `ChatListLocalChanges`' table.
void main() {
  const a = CachedChatId('a');
  const b = CachedChatId('b');

  ChatSummary chat(
    CachedChatId id, {
    int unread = 0,
    int? pinnedRank,
    bool muted = false,
    ChatFolder folder = ChatFolder.main,
  }) => ChatSummary(
    chat: id,
    title: id.value,
    unreadCount: unread,
    pinnedRank: pinnedRank,
    muted: muted,
    folder: folder,
  );

  ChatSummary? of(List<ChatSummary> chats, CachedChatId id) =>
      chats.where((summary) => summary.chat == id).firstOrNull;

  test('put: shown over the server at once, notifying', () {
    final local = ChatListLocalChanges();
    var heard = 0;
    local.addListener(() => heard++);
    local.put(a, const ChatListLocalChange.muted(muted: true));
    expect(heard, 1);
    expect(of(local.apply([chat(a)]), a)!.muted, isTrue);
  });

  test('a newer change of the same slot replaces the older', () {
    final local = ChatListLocalChanges()
      ..put(a, const ChatListLocalChange.read())
      ..put(a, const ChatListLocalChange.markedUnread());
    final shown = of(local.apply([chat(a, unread: 2)]), a)!;
    expect(shown.markedUnread, isTrue);
    expect(shown.unreadCount, 2);
  });

  test('read: nothing unread, read up to the top', () {
    final local = ChatListLocalChanges()
      ..put(a, const ChatListLocalChange.read());
    final shown = of(local.apply([chat(a, unread: 4)]), a)!;
    expect(shown.unreadCount, 0);
    expect(shown.unreadMentions, 0);
    expect(shown.markedUnread, isFalse);
  });

  test('no read of messages reads a reaction: the heart stays', () {
    final server = chat(a, unread: 4).copyWith(unreadReactions: 2);
    for (final read in const [
      ChatListLocalChange.read(),
      ChatListLocalChange.readUpTo(20),
    ]) {
      final local = ChatListLocalChanges()..put(a, read);
      expect(of(local.apply([server]), a)!.unreadReactions, 2);
    }
  });

  group('read up to, from inside the chat', () {
    // The server's summary: [unread] incoming past [mark], top at [top].
    ChatSummary server({required int unread, int mark = 10, int top = 20}) =>
        ChatSummary(
          chat: a,
          title: 'a',
          unreadCount: unread,
          unreadMentions: unread,
          readInboxMaxId: mark,
          markedUnread: true,
          topMessage: ChatTopMessage(
            id: top,
            sender: 'peer',
            date: DateTime.utc(2026),
            preview: MessagePreview.text('hi'),
            outgoing: false,
          ),
        );

    test('the count drops at once by the ids read past the server\'s mark', () {
      final local = ChatListLocalChanges()
        ..put(a, const ChatListLocalChange.readUpTo(14, read: {9, 12, 14}));
      final shown = of(local.apply([server(unread: 8)]), a)!;
      expect(shown.unreadCount, 6, reason: '9 was read already');
      expect(shown.unreadMentions, 6);
      expect(shown.readInboxMaxId, 14);
      expect(shown.markedUnread, isFalse);
    });

    test('at or past the top message: nothing unread', () {
      final local = ChatListLocalChanges()
        ..put(a, const ChatListLocalChange.readUpTo(20));
      final shown = of(local.apply([server(unread: 8)]), a)!;
      expect(shown.unreadCount, 0);
      expect(shown.unreadMentions, 0);
    });

    test('a later read adds to an earlier one: the higher mark, both ids', () {
      final local = ChatListLocalChanges()
        ..put(a, const ChatListLocalChange.readUpTo(12, read: {11, 12}))
        ..put(a, const ChatListLocalChange.readUpTo(14, read: {13, 14}));
      expect(
        local.changeOf(a, ChatListLocalSlot.read),
        const ChatListLocalChange.readUpTo(14, read: {11, 12, 13, 14}),
      );
      expect(of(local.apply([server(unread: 8)]), a)!.unreadCount, 4);
    });

    test('over a whole read, the whole read stays', () {
      final local = ChatListLocalChanges()
        ..put(a, const ChatListLocalChange.read())
        ..put(a, const ChatListLocalChange.readUpTo(12, read: {11, 12}));
      expect(of(local.apply([server(unread: 8)]), a)!.unreadCount, 0);
    });

    test('a message that comes meanwhile counts: the server\'s count less '
        'what was read', () {
      final local = ChatListLocalChanges()
        ..put(
          a,
          const ChatListLocalChange.readUpTo(14, read: {11, 12, 13, 14}),
        );
      expect(of(local.apply([server(unread: 11, top: 21)]), a)!.unreadCount, 7);
    });

    test('the server part of the way: only the ids past its new mark come '
        'off, no flicker back up', () {
      final local = ChatListLocalChanges()
        ..put(
          a,
          const ChatListLocalChange.readUpTo(14, read: {11, 12, 13, 14}),
        );
      expect(of(local.apply([server(unread: 10)]), a)!.unreadCount, 6);
      // The server took the read up to 12 (two fewer by its count).
      expect(of(local.apply([server(unread: 8, mark: 12)]), a)!.unreadCount, 6);
    });

    test('settled applied, kept until the server\'s mark reaches it, then '
        'the server\'s', () {
      final local = ChatListLocalChanges()
        ..put(
          a,
          const ChatListLocalChange.readUpTo(14, read: {11, 12, 13, 14}),
        );
      local
        ..apply([server(unread: 10)])
        ..settle(a, ChatListLocalSlot.read, applied: true);
      expect(of(local.apply([server(unread: 10)]), a)!.unreadCount, 6);
      final caughtUp = of(local.apply([server(unread: 6, mark: 14)]), a)!;
      expect(caughtUp.unreadCount, 6);
      expect(local.isEmpty, isTrue);
    });

    test('not settled yet, gone once the server\'s mark reaches it', () {
      final local = ChatListLocalChanges()
        ..put(a, const ChatListLocalChange.readUpTo(14, read: {13, 14}));
      local.apply([server(unread: 6, mark: 14)]);
      expect(local.isEmpty, isTrue);
    });

    test('the same read again changes nothing and notifies no one', () {
      final local = ChatListLocalChanges()
        ..put(a, const ChatListLocalChange.readUpTo(14, read: {14}));
      var heard = 0;
      local
        ..addListener(() => heard++)
        ..put(a, const ChatListLocalChange.readUpTo(14, read: {14}));
      expect(heard, 0);
    });
  });

  test('pins go on top of the server\'s, the newest first', () {
    final local = ChatListLocalChanges()
      ..put(a, const ChatListLocalChange.pinned(pinned: true))
      ..put(b, const ChatListLocalChange.pinned(pinned: true));
    final shown = local.apply([
      chat(const CachedChatId('p'), pinnedRank: 0),
      chat(a),
      chat(b),
    ])..sort(ChatSummary.compare);
    expect([for (final c in shown) c.chat.value], ['b', 'a', 'p']);
  });

  test('removed: gone; withdraw brings it back', () {
    final local = ChatListLocalChanges()
      ..put(a, const ChatListLocalChange.removed());
    expect(of(local.apply([chat(a), chat(b)]), a), isNull);
    local.withdraw(a, ChatListLocalSlot.presence);
    expect(of(local.apply([chat(a), chat(b)]), a), isNotNull);
    expect(local.isEmpty, isTrue);
  });

  test('settle applied, the server agrees already: gone', () {
    final local = ChatListLocalChanges()
      ..put(a, const ChatListLocalChange.folder(ChatFolder.archive));
    local
      ..apply([chat(a, folder: ChatFolder.archive)])
      ..settle(a, ChatListLocalSlot.folder, applied: true);
    expect(local.isEmpty, isTrue);
  });

  test('settle applied, not yet: kept until the server\'s summary moves', () {
    final local = ChatListLocalChanges()
      ..put(a, const ChatListLocalChange.muted(muted: true));
    final before = chat(a);
    local
      ..apply([before])
      ..settle(a, ChatListLocalSlot.mute, applied: true);
    expect(of(local.apply([before]), a)!.muted, isTrue, reason: 'unchanged');
    // The log brings a newer summary (another device unmuted it since).
    final after = chat(a, unread: 1);
    expect(of(local.apply([after]), a)!.muted, isFalse);
    expect(local.isEmpty, isTrue);
  });

  test('settle refused or dropped: gone, the server shows again', () {
    final local = ChatListLocalChanges()
      ..put(a, const ChatListLocalChange.removed());
    local
      ..apply([chat(a)])
      ..settle(a, ChatListLocalSlot.presence, applied: false);
    expect(of(local.apply([chat(a)]), a), isNotNull);
  });

  test('a removal applied stays until the server drops the chat', () {
    final local = ChatListLocalChanges()
      ..put(a, const ChatListLocalChange.removed());
    local
      ..apply([chat(a)])
      ..settle(a, ChatListLocalSlot.presence, applied: true);
    expect(of(local.apply([chat(a)]), a), isNull);
    expect(local.apply(const []), isEmpty);
    expect(local.isEmpty, isTrue);
  });

  test('the data source shows the changes and follows them', () async {
    final local = ChatListLocalChanges();
    final data = _Server([chat(a), chat(b)], local);
    addTearDown(data.dispose);
    local.put(a, const ChatListLocalChange.removed());
    expect([for (final c in data.chats) c.chat], [b]);
  });
}

final class _Server extends ChatListDataSource {
  _Server(this.server, this.local) {
    local.addListener(_show);
    _show();
  }

  final List<ChatSummary> server;
  final ChatListLocalChanges local;

  void _show() => putChats(local.apply(server));

  @override
  Future<void> readCached() async {}

  @override
  Future<bool> readPage() async => false;

  @override
  void dispose() {
    local.removeListener(_show);
    super.dispose();
  }
}
