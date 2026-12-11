import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

const _a = CachedChatId('a');
const _b = CachedChatId('b');

ChatNotices _chat(CachedChatId chat, List<int> ids, {int? unread}) =>
    ChatNotices(
      chat: chat,
      title: 't',
      unreadCount: unread,
      notices: [
        for (final id in ids)
          MessageNotice(
            chat: chat,
            messageId: id,
            sender: const NoticeSender(name: 's'),
            chatTitle: 't',
            date: DateTime.utc(2026, 1, 1, 0, 0, id),
          ),
      ],
    );

void main() {
  test('orders chats by their newest notice', () {
    final board = NoticeBoard([
      _chat(_a, [1]),
      _chat(_b, [2]),
    ]);
    expect(board.chats.map((chat) => chat.chat), [_b, _a]);
  });

  test('diff names the changed chats and the gone ones', () {
    final before = NoticeBoard([
      _chat(_a, [1]),
      _chat(_b, [2]),
    ]);
    final after = NoticeBoard([
      _chat(_a, [1, 3]),
    ]);
    final diff = after.diff(before);

    expect(diff.posted.map((chat) => chat.chat), [_a]);
    expect(diff.removed, {_b});
    expect(before.diff(before).isEmpty, isTrue);
  });

  test('take keeps the newest chats; summary counts unread', () {
    final board = NoticeBoard([
      _chat(_a, [1], unread: 4),
      _chat(_b, [2]),
    ]);
    expect(board.take(1).chats.single.chat, _b);
    expect(board.summary, const NoticeSummary(messages: 5, chats: 2));
  });

  test('unread never reads below the notices; no notices is refused', () {
    expect(_chat(_a, [1, 2], unread: 1).unreadCount, 2);
    expect(() => _chat(_a, []), throwsArgumentError);
  });
}
