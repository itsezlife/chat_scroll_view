import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/presence/user_status.dart';
import 'package:content_model/src/rich_text/rich_text.dart';
import 'package:content_model/src/sync/message_preview.dart';
import 'package:meta/meta.dart';

/// What kind of chat a [ChatSummary] is.
enum ChatKind {
  /// Two people.
  direct,

  /// Members who all write.
  group,

  /// Few write, many read.
  channel,
}

/// The folder a chat is filed in. Open: a server may file chats in folders
/// of the user's own, numbered past [archive].
extension type const ChatFolder(int value) implements int {
  /// The main list.
  static const ChatFolder main = ChatFolder(0);

  /// The archive.
  static const ChatFolder archive = ChatFolder(1);
}

/// What the user may do in a chat, in the host's own encoding.
///
/// Rights are the host's model: here they are text that is stored and handed
/// back as it came, and compared as text. An encoder therefore writes equal
/// rights as equal text, or every summary told again reads as a change.
extension type const EncodedChatRights(String value) implements String {}

/// A chat's newest message as its chat list row shows it.
@immutable
final class ChatTopMessage {
  /// The message [id] by [sender] at [date], shown as [preview]; [outgoing]
  /// when the user sent it.
  const ChatTopMessage({
    required this.id,
    required this.sender,
    required this.date,
    required this.preview,
    required this.outgoing,
  });

  /// The message's id in its chat.
  final int id;

  /// Who wrote it, by the name a group's row prefixes it with; empty for a
  /// message nobody wrote (a service line).
  final String sender;

  /// When it was sent.
  final DateTime date;

  /// What it is and its words as one line, made by the side that can read
  /// the message's body (the source's adapter), never by the list; the
  /// presentation puts it in words.
  final MessagePreview preview;

  /// Whether the user sent it.
  final bool outgoing;

  @override
  bool operator ==(Object other) =>
      other is ChatTopMessage &&
      other.id == id &&
      other.sender == sender &&
      other.date.microsecondsSinceEpoch == date.microsecondsSinceEpoch &&
      other.preview == preview &&
      other.outgoing == outgoing;

  @override
  int get hashCode =>
      Object.hash(id, sender, date.microsecondsSinceEpoch, preview, outgoing);

  // The sender and the preview are user content: they stay out of logs.
  @override
  String toString() =>
      'ChatTopMessage($id${outgoing ? ', outgoing' : ''} at $date)';
}

/// The unsent text the user left in a chat's composer, kept by the server
/// so every device shows it.
@immutable
final class ChatDraft {
  /// The draft [text], last changed at [date].
  const ChatDraft({required this.text, required this.date});

  /// What the user typed.
  final RichText text;

  /// When it last changed; it dates the chat in the list as a message would.
  final DateTime date;

  @override
  bool operator ==(Object other) =>
      other is ChatDraft &&
      other.text == text &&
      other.date.microsecondsSinceEpoch == date.microsecondsSinceEpoch;

  @override
  int get hashCode => Object.hash(text, date.microsecondsSinceEpoch);

  @override
  String toString() => 'ChatDraft(at $date)';
}

/// A [ChatSummary]'s place in the chat list: pinned chats first by
/// [pinnedRank], then by [date], newest first, then by [chat], ascending.
///
/// The chat id is the last word so that no two chats tie and the order is
/// the same on every device and after every sort.
@immutable
final class ChatOrder implements Comparable<ChatOrder> {
  const ChatOrder._({
    required this.pinnedRank,
    required this.date,
    required this.chat,
  });

  /// The pinned rank (0 on top), or null when the chat is not pinned.
  final int? pinnedRank;

  /// The latest of the top message's and the draft's date, or null when
  /// the chat has neither (it then goes after every dated chat).
  final DateTime? date;

  /// The chat.
  final CachedChatId chat;

  @override
  int compareTo(ChatOrder other) {
    final pinned = switch ((pinnedRank, other.pinnedRank)) {
      (final int a, final int b) => a.compareTo(b),
      (int(), null) => -1,
      (null, int()) => 1,
      (null, null) => 0,
    };
    if (pinned != 0) return pinned;
    final dated = switch ((date, other.date)) {
      (final DateTime a, final DateTime b) =>
        b.microsecondsSinceEpoch.compareTo(a.microsecondsSinceEpoch),
      (DateTime(), null) => -1,
      (null, DateTime()) => 1,
      (null, null) => 0,
    };
    if (dated != 0) return dated;
    return chat.compareTo(other.chat);
  }

  @override
  bool operator ==(Object other) =>
      other is ChatOrder &&
      other.pinnedRank == pinnedRank &&
      other.date?.microsecondsSinceEpoch == date?.microsecondsSinceEpoch &&
      other.chat == chat;

  @override
  int get hashCode =>
      Object.hash(pinnedRank, date?.microsecondsSinceEpoch, chat);

  @override
  String toString() => 'ChatOrder($chat, rank $pinnedRank, $date)';
}

/// What the chat list holds of one chat, as the server reports it.
///
/// Every counter is the server's ([unreadCount] after a read, after a
/// delete): the device never derives one by arithmetic it cannot check.
/// Ordered by [order], computed once when the summary is made.
@immutable
final class ChatSummary {
  /// The summary of [chat]. Counters and marks default to nothing unread,
  /// nothing read.
  ChatSummary({
    required this.chat,
    required this.title,
    this.kind = ChatKind.direct,
    this.peer,
    this.avatarVersion,
    this.topMessage,
    this.unreadCount = 0,
    this.unreadMentions = 0,
    this.unreadReactions = 0,
    this.readInboxMaxId = 0,
    this.readOutboxMaxId = 0,
    this.markedUnread = false,
    this.pinnedRank,
    this.folder = ChatFolder.main,
    this.draft,
    this.muted = false,
    this.contact = false,
    this.bot = false,
    this.saved = false,
    this.rights,
  }) : order = ChatOrder._(
         pinnedRank: pinnedRank,
         date: _latest(topMessage?.date, draft?.date),
         chat: chat,
       ) {
    for (final (name, value) in [
      ('unreadCount', unreadCount),
      ('unreadMentions', unreadMentions),
      ('unreadReactions', unreadReactions),
      ('readInboxMaxId', readInboxMaxId),
      ('readOutboxMaxId', readOutboxMaxId),
    ]) {
      if (value < 0) throw ArgumentError.value(value, name, 'is below zero');
    }
  }

  /// Orders summaries by [order], for `List.sort`.
  static int compare(ChatSummary a, ChatSummary b) =>
      a.order.compareTo(b.order);

  /// The chat.
  final CachedChatId chat;

  /// Its title, in the chat's own words.
  final String title;

  /// What kind of chat it is.
  final ChatKind kind;

  /// The other user of a direct chat: whose status its row and header
  /// show. Null for a group, a channel and the user's own saved chat, and
  /// for a summary stored before the server sent it.
  final UserId? peer;

  /// Changes whenever the chat's picture changes; null when it has none.
  final int? avatarVersion;

  /// Its newest message, or null when it has none.
  final ChatTopMessage? topMessage;

  /// How many incoming messages the user has not read.
  final int unreadCount;

  /// How many unread messages mention the user.
  final int unreadMentions;

  /// How many of the user's messages got a reaction not seen yet.
  final int unreadReactions;

  /// The newest incoming message the user has read.
  final int readInboxMaxId;

  /// The newest of the user's messages the others have read.
  final int readOutboxMaxId;

  /// Whether the user marked the chat unread by hand.
  final bool markedUnread;

  /// The chat's place among the pinned ones (0 on top), or null when not
  /// pinned.
  final int? pinnedRank;

  /// The folder it is filed in.
  final ChatFolder folder;

  /// The user's unsent text in it, or null.
  final ChatDraft? draft;

  /// Whether the user muted it.
  final bool muted;

  /// Whether a direct chat's other user is in the user's contacts (the
  /// user's own saved chat counts as one); false for a group and a
  /// channel. Chat filters include by it.
  final bool contact;

  /// Whether a direct chat's other user is a bot; false for a group and a
  /// channel.
  final bool bot;

  /// Whether it is the user's own saved chat, a direct chat with nobody else
  /// in it. The server marks it.
  final bool saved;

  /// What the user may do in it, where the server tells it with the chat;
  /// null where it does not (it is asked for another way), and for a summary
  /// stored before the server did.
  final EncodedChatRights? rights;

  /// Its place in the chat list.
  final ChatOrder order;

  /// This summary with the fields given changed. A field left out (null)
  /// keeps this summary's own; a field that may be null itself takes a
  /// function, so that null can be set too (`draft: () => null`).
  ChatSummary copyWith({
    String? title,
    ChatKind? kind,
    UserId? Function()? peer,
    int? Function()? avatarVersion,
    ChatTopMessage? Function()? topMessage,
    int? unreadCount,
    int? unreadMentions,
    int? unreadReactions,
    int? readInboxMaxId,
    int? readOutboxMaxId,
    bool? markedUnread,
    int? Function()? pinnedRank,
    ChatFolder? folder,
    ChatDraft? Function()? draft,
    bool? muted,
    bool? contact,
    bool? bot,
    bool? saved,
    EncodedChatRights? Function()? rights,
  }) => ChatSummary(
    chat: chat,
    title: title ?? this.title,
    kind: kind ?? this.kind,
    peer: peer == null ? this.peer : peer(),
    avatarVersion: avatarVersion == null ? this.avatarVersion : avatarVersion(),
    topMessage: topMessage == null ? this.topMessage : topMessage(),
    unreadCount: unreadCount ?? this.unreadCount,
    unreadMentions: unreadMentions ?? this.unreadMentions,
    unreadReactions: unreadReactions ?? this.unreadReactions,
    readInboxMaxId: readInboxMaxId ?? this.readInboxMaxId,
    readOutboxMaxId: readOutboxMaxId ?? this.readOutboxMaxId,
    markedUnread: markedUnread ?? this.markedUnread,
    pinnedRank: switch (pinnedRank) {
      final pinnedRank? => pinnedRank(),
      null => this.pinnedRank,
    },
    folder: folder ?? this.folder,
    draft: switch (draft) {
      final draft? => draft(),
      null => this.draft,
    },
    muted: muted ?? this.muted,
    contact: contact ?? this.contact,
    bot: bot ?? this.bot,
    saved: saved ?? this.saved,
    rights: switch (rights) {
      final rights? => rights(),
      null => this.rights,
    },
  );

  static DateTime? _latest(DateTime? a, DateTime? b) => switch ((a, b)) {
    (final DateTime a, final DateTime b) => b.isAfter(a) ? b : a,
    (final DateTime a, null) => a,
    (null, final b) => b,
  };

  @override
  bool operator ==(Object other) =>
      other is ChatSummary &&
      other.chat == chat &&
      other.title == title &&
      other.kind == kind &&
      other.peer == peer &&
      other.avatarVersion == avatarVersion &&
      other.topMessage == topMessage &&
      other.unreadCount == unreadCount &&
      other.unreadMentions == unreadMentions &&
      other.unreadReactions == unreadReactions &&
      other.readInboxMaxId == readInboxMaxId &&
      other.readOutboxMaxId == readOutboxMaxId &&
      other.markedUnread == markedUnread &&
      other.pinnedRank == pinnedRank &&
      other.folder == folder &&
      other.draft == draft &&
      other.muted == muted &&
      other.contact == contact &&
      other.bot == bot &&
      other.saved == saved &&
      other.rights == rights;

  @override
  int get hashCode => Object.hashAll([
    chat,
    title,
    kind,
    peer,
    avatarVersion,
    topMessage,
    unreadCount,
    unreadMentions,
    unreadReactions,
    readInboxMaxId,
    readOutboxMaxId,
    markedUnread,
    pinnedRank,
    folder,
    draft,
    muted,
    contact,
    bot,
    saved,
    rights,
  ]);

  // The title is user content: it stays out of logs.
  @override
  String toString() =>
      'ChatSummary($chat, $unreadCount unread'
      '${pinnedRank == null ? '' : ', pinned $pinnedRank'})';
}
