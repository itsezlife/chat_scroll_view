import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// The chat list's commands: the contract on the fake, and what each
/// command writes (`OptimisticChatListCommands`' table).
void main() {
  ChatListCommandsContract.run((chats) async {
    final fake = FakeChatListCommands(chats);
    addTearDown(fake.data.dispose);
    return (commands: fake as ChatListCommands, data: fake.data);
  });

  final top = ChatTopMessage(
    id: 9,
    sender: 'peer',
    date: DateTime.utc(2026, 12, 9),
    preview: MessagePreview.text('hi'),
    outgoing: false,
  );
  ChatSummary chat(
    String id, {
    int unread = 0,
    bool marked = false,
    int? pinnedRank,
  }) => ChatSummary(
    chat: CachedChatId(id),
    title: id,
    topMessage: top,
    unreadCount: unread,
    markedUnread: marked,
    pinnedRank: pinnedRank,
  );
  const a = CachedChatId('a');
  const b = CachedChatId('b');

  test('mark read: the read mark at the top, the manual mark off', () {
    final fake = FakeChatListCommands([
      chat('a', unread: 2),
      chat('b', marked: true),
      chat('c'),
    ]);
    fake.markRead([a, b, const CachedChatId('c')]);
    expect(fake.writes, [
      (a, const ChatListWrite.readUpTo(9)),
      (b, const ChatListWrite.unreadMark(marked: false)),
    ]);
  });

  test('pin: nothing written for a pinned chat or past the limit', () {
    final fake = FakeChatListCommands([
      chat('a', pinnedRank: 0),
      chat('b'),
    ], policy: const ChatListActionPolicy(pinLimit: 1));
    expect(
      fake.setPinned([a, b], pinned: true),
      const ChatListCommandResult.pinLimit(1),
    );
    expect(fake.writes, isEmpty);
    fake.setPinned([a, b], pinned: false);
    expect(fake.writes, [(a, const ChatListWrite.pinned(pinned: false))]);
  });

  test('archive: never the saved chat', () {
    final fake = FakeChatListCommands([
      chat('saved'),
      chat('b'),
    ], policy: ChatListActionPolicy(isSaved: (c) => c.chat.value == 'saved'));
    fake.setArchived([const CachedChatId('saved'), b], archived: true);
    expect(fake.writes, [(b, const ChatListWrite.archived(archived: true))]);
  });

  test('delete: written on commit only, once for a burst', () {
    final fake = FakeChatListCommands([chat('a')]);
    final deletion = fake.deleteChat(a, ChatDeletion.forEveryone);
    expect(fake.writes, isEmpty);
    for (var i = 0; i < 5; i++) {
      deletion.commit();
    }
    expect(fake.writes, [
      (a, const ChatListWrite.delete(ChatDeletion.forEveryone)),
    ]);
    expect(deletion.isDone, isTrue);
  });

  test('a write refused: the server\'s state shows again', () {
    final fake = FakeChatListCommands([chat('a')])..markUnread([a]);
    expect(fake.data.chatOf(a)!.markedUnread, isTrue);
    fake.settle(a, fake.writes.single.$2, applied: false);
    expect(fake.data.chatOf(a)!.markedUnread, isFalse);
  });

  test('opening a marked chat takes the mark off; an unmarked one writes '
      'nothing', () {
    final fake = FakeChatListCommands([chat('a', marked: true), chat('b')])
      ..clearUnreadMark(a)
      ..clearUnreadMark(b);
    expect(fake.writes, [(a, const ChatListWrite.unreadMark(marked: false))]);
    expect(fake.data.chatOf(a)!.markedUnread, isFalse);
  });
}
