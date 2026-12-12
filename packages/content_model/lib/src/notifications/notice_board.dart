import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/notifications/message_notice.dart';
import 'package:content_model/src/sync/chat_summary.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// One chat's notices on show, oldest first: what one platform
/// notification of the chat draws.
@immutable
final class ChatNotices {
  /// The [notices] of [chat] (oldest first, never empty), titled [title],
  /// of [kind]; [unreadCount] is the chat's unread count, at least the
  /// notices shown. Copied and unmodifiable.
  ChatNotices({
    required this.chat,
    required this.title,
    required List<MessageNotice> notices,
    this.kind = ChatKind.direct,
    int? unreadCount,
  }) : notices = List.unmodifiable(notices),
       unreadCount = switch (unreadCount) {
         final count? when count >= notices.length => count,
         _ => notices.length,
       } {
    if (notices.isEmpty) {
      throw ArgumentError.value(notices, 'notices', 'is empty');
    }
  }

  /// The chat.
  final CachedChatId chat;

  /// Its title.
  final String title;

  /// What kind of chat it is.
  final ChatKind kind;

  /// Its notices, oldest first.
  final List<MessageNotice> notices;

  /// The chat's unread count, never below [notices]' length.
  final int unreadCount;

  /// The newest notice.
  MessageNotice get newest => notices.last;

  @override
  bool operator ==(Object other) =>
      other is ChatNotices &&
      other.chat == chat &&
      other.title == title &&
      other.kind == kind &&
      other.unreadCount == unreadCount &&
      ValueEquality.lists(other.notices, notices);

  @override
  int get hashCode =>
      Object.hash(chat, title, kind, unreadCount, Object.hashAll(notices));

  @override
  String toString() => 'ChatNotices($chat, ${notices.length})';
}

/// The line a platform that groups notifications shows over them: how many
/// unread messages wait in how many chats.
@immutable
final class NoticeSummary {
  /// [messages] unread messages in [chats] chats.
  const NoticeSummary({required this.messages, required this.chats});

  /// The unread messages of the chats on show.
  final int messages;

  /// The chats on show.
  final int chats;

  @override
  bool operator ==(Object other) =>
      other is NoticeSummary &&
      other.messages == messages &&
      other.chats == chats;

  @override
  int get hashCode => Object.hash(messages, chats);

  @override
  String toString() => 'NoticeSummary($messages in $chats)';
}

/// Every chat's notices on show, the newest chat first: the projection of
/// the account's unread incoming messages that a platform mirrors.
@immutable
final class NoticeBoard {
  /// A board of [chats]; ordered newest first here (by the newest notice's
  /// date, then its id). Copied and unmodifiable.
  NoticeBoard(Iterable<ChatNotices> chats)
    : chats = List.unmodifiable(chats.toList()..sort(_newestFirst));

  /// The board with nothing on show.
  static final NoticeBoard empty = NoticeBoard(const []);

  /// The chats on show, newest first.
  final List<ChatNotices> chats;

  /// Whether nothing is on show.
  bool get isEmpty => chats.isEmpty;

  /// [chat]'s notices, or null when it shows none.
  ChatNotices? of(CachedChatId chat) {
    for (final notices in chats) {
      if (notices.chat == chat) return notices;
    }
    return null;
  }

  /// The newest [count] chats: what a platform with a cap draws.
  NoticeBoard take(int count) =>
      count >= chats.length ? this : NoticeBoard(chats.take(count));

  /// The summary of the chats on show.
  NoticeSummary get summary => NoticeSummary(
    messages: chats.fold(0, (sum, chat) => sum + chat.unreadCount),
    chats: chats.length,
  );

  /// What changed from [previous] to this board: the chats whose notices
  /// are new or differ ([NoticeBoardDiff.posted], newest first) and the
  /// chats [previous] showed that this one does not
  /// ([NoticeBoardDiff.removed]).
  NoticeBoardDiff diff(NoticeBoard previous) {
    final before = {for (final chat in previous.chats) chat.chat: chat};
    return NoticeBoardDiff(
      posted: [
        for (final chat in chats)
          if (before[chat.chat] != chat) chat,
      ],
      removed: {
        for (final chat in previous.chats)
          if (of(chat.chat) == null) chat.chat,
      },
    );
  }

  static int _newestFirst(ChatNotices a, ChatNotices b) {
    final byDate = b.newest.date.compareTo(a.newest.date);
    if (byDate != 0) return byDate;
    return b.newest.messageId.compareTo(a.newest.messageId);
  }

  @override
  bool operator ==(Object other) =>
      other is NoticeBoard && ValueEquality.lists(other.chats, chats);

  @override
  int get hashCode => Object.hashAll(chats);

  @override
  String toString() => 'NoticeBoard(${chats.length} chats)';
}

/// [NoticeBoard.diff]'s answer.
@immutable
final class NoticeBoardDiff {
  /// The chats to post and the chats to remove.
  const NoticeBoardDiff({required this.posted, required this.removed});

  /// The chats whose notification is new or changed, newest first.
  final List<ChatNotices> posted;

  /// The chats whose notification goes.
  final Set<CachedChatId> removed;

  /// Whether nothing changed.
  bool get isEmpty => posted.isEmpty && removed.isEmpty;
}
