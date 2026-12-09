import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';

/// Noon on a Wednesday, local: "now" for every dated row.
final DateTime chatListNow = DateTime(2026, 12, 9, 12);

/// Minutes before [chatListNow].
DateTime minutesAgo(int minutes) =>
    chatListNow.subtract(Duration(minutes: minutes));

/// The id of chat [n].
CachedChatId chatId(int n) => CachedChatId('chat.$n');

/// A summary of chat [n] whose top message is [ago] minutes old.
ChatSummary chat(
  int n, {
  String? title,
  int ago = 1,
  ChatKind kind = ChatKind.direct,
  String sender = 'Ann',
  String preview = 'hello',
  MessagePreview? content,
  bool outgoing = false,
  int topId = 10,
  int unread = 0,
  int mentions = 0,
  int readOutbox = 0,
  bool markedUnread = false,
  int? pinned,
  bool muted = false,
  ChatFolder folder = ChatFolder.main,
  ChatDraft? draft,
  bool noTop = false,
}) => ChatSummary(
  chat: chatId(n),
  title: title ?? 'Chat $n',
  kind: kind,
  topMessage: noTop
      ? null
      : ChatTopMessage(
          id: topId,
          sender: sender,
          date: minutesAgo(ago),
          preview: content ?? MessagePreview.text(preview),
          outgoing: outgoing,
        ),
  unreadCount: unread,
  unreadMentions: mentions,
  readOutboxMaxId: readOutbox,
  markedUnread: markedUnread,
  pinnedRank: pinned,
  muted: muted,
  folder: folder,
  draft: draft,
);

/// A [ChatListDataSource] over chats a test puts, with a server of [pages]
/// read one at a time, and switches for failures.
final class TestChatListDataSource extends ChatListDataSource {
  /// A source whose device copy is [cached] and whose server answers
  /// [pages], in order.
  TestChatListDataSource({
    this.cached = const [],
    List<List<ChatSummary>> pages = const [],
  }) : _pages = [...pages];

  /// What the device's copy holds.
  final List<ChatSummary> cached;
  final List<List<ChatSummary>> _pages;

  /// The next page read fails with this, once.
  StateError? failNext;

  /// How many pages were read.
  int pagesRead = 0;

  /// Puts [all] as the chats, as a sync engine would.
  void put(Iterable<ChatSummary> all) => putChats(all);

  @override
  Future<void> readCached() async => putChats(cached);

  @override
  Future<bool> readPage() async {
    await Future<void>.delayed(Duration.zero);
    if (failNext case final error?) {
      failNext = null;
      throw error;
    }
    pagesRead++;
    if (_pages.isNotEmpty) putChats([...chats, ..._pages.removeAt(0)]);
    return _pages.isNotEmpty;
  }
}
