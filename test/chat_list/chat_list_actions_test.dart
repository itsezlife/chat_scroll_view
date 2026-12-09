import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// The actions the chat list offers for some chats, one row per rule of
/// `ChatListActions`' table.
void main() {
  ChatSummary chat(
    String id, {
    int unread = 0,
    bool marked = false,
    int? pinnedRank,
    bool muted = false,
    ChatFolder folder = ChatFolder.main,
  }) => ChatSummary(
    chat: CachedChatId(id),
    title: id,
    unreadCount: unread,
    markedUnread: marked,
    pinnedRank: pinnedRank,
    muted: muted,
    folder: folder,
  );

  final policy = ChatListActionPolicy(
    isSaved: (chat) => chat.chat.value == 'saved',
  );

  // Name, chats, then read / pin / mute / archive as offered.
  final rows = <(String, List<ChatSummary>, bool, bool, bool, bool?)>[
    ('one read chat', [chat('a')], false, true, true, true),
    ('one unread', [chat('a', unread: 2)], true, true, true, true),
    ('marked unread', [chat('a', marked: true)], true, true, true, true),
    (
      'read and unread: mark read',
      [chat('a'), chat('b', unread: 1)],
      true,
      true,
      true,
      true,
    ),
    ('all pinned: unpin', [chat('a', pinnedRank: 0)], false, false, true, true),
    (
      'one of two pinned: pin',
      [chat('a', pinnedRank: 0), chat('b')],
      false,
      true,
      true,
      true,
    ),
    (
      'any muted: unmute',
      [chat('a', muted: true), chat('b')],
      false,
      true,
      false,
      true,
    ),
    (
      'any in the archive: unarchive',
      [chat('a', folder: ChatFolder.archive), chat('b')],
      false,
      true,
      true,
      false,
    ),
    (
      'only the saved chat: no archive',
      [chat('saved')],
      false,
      true,
      true,
      null,
    ),
    (
      'the saved chat and another: archive',
      [chat('saved'), chat('b')],
      false,
      true,
      true,
      true,
    ),
  ];

  for (final (name, chats, read, pin, mute, archive) in rows) {
    test(name, () {
      final actions = ChatListActions.of(chats, policy: policy);
      expect(actions.markRead, read, reason: 'read');
      expect(actions.pin, pin, reason: 'pin');
      expect(actions.mute, mute, reason: 'mute');
      expect(actions.archive, archive, reason: 'archive');
      expect(actions.chats, {for (final c in chats) c.chat});
    });
  }

  test('pin limits per folder', () {
    const limits = ChatListActionPolicy();
    expect(limits.pinLimitOf(ChatFolder.main), 5);
    expect(limits.pinLimitOf(ChatFolder.archive), 100);
    expect(limits.canPin(ChatFolder.main, pinned: 4, adding: 1), isTrue);
    expect(limits.canPin(ChatFolder.main, pinned: 4, adding: 2), isFalse);
  });
}
