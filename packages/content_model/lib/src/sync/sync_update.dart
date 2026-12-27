import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/notifications/notification_settings.dart';
import 'package:content_model/src/reactions/message_reactions.dart';
import 'package:content_model/src/sync/chat_filter.dart';
import 'package:content_model/src/sync/chat_summary.dart';
import 'package:content_model/src/sync/message_preview.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// One change from the account's update log.
///
/// A closed set of kinds the device applies, plus [SyncUpdate.unknown] for a
/// kind this build does not know: it still moves the cursor (its batch
/// counts it), and is otherwise ignored, so a server may add kinds before
/// every client knows them.
@immutable
sealed class SyncUpdate {
  /// A message [message] arrived in [chat]. [preview] is what the chat
  /// list shows of it (the adapter makes it: only it reads the body);
  /// [outgoing] when the user sent it, from this device or another, and
  /// then [clientMessageId] is the sending device's id of it when known
  /// (a send's echo); [mentionsMe] when it mentions the user;
  /// [silent] when its sender asked for no sound;
  /// [unreadCount] the chat's unread count after it, when the server
  /// gives one.
  const factory SyncUpdate.newMessage(
    CachedChatId chat,
    CachedMessage message, {
    required MessagePreview preview,
    bool outgoing,
    String? clientMessageId,
    bool mentionsMe,
    bool silent,
    int? unreadCount,
  }) = SyncUpdate$NewMessage;

  /// The message [message] of [chat] was edited: its row as it is now, and
  /// its [preview].
  const factory SyncUpdate.editMessage(
    CachedChatId chat,
    CachedMessage message, {
    required MessagePreview preview,
  }) = SyncUpdate$EditMessage;

  /// The messages [ids] of [chat] were deleted. When the chat's top message
  /// was one of them, [newTop] is the one now on top (null when the server
  /// did not say, or the chat is empty: see [topChanged]); [unreadCount]
  /// and [unreadMentions] are the counts after the delete, when given.
  const factory SyncUpdate.deleteMessages(
    CachedChatId chat,
    List<int> ids, {
    bool topChanged,
    ChatTopMessage? newTop,
    int? unreadCount,
    int? unreadMentions,
  }) = SyncUpdate$DeleteMessages;

  /// The reactions of [message] in [chat] are now [reactions], the whole
  /// picture; null when it has none left. Not an edit: the message's row
  /// keeps its text and its date, and its chat its place in the list.
  const factory SyncUpdate.messageReactions(
    CachedChatId chat,
    int message,
    MessageReactions? reactions,
  ) = SyncUpdate$MessageReactions;

  /// The media of the messages [ids] of [chat] was played or viewed, on some
  /// device, [at] a time of the server's clock (null when it did not say). A
  /// message the device does not hold is skipped: its flag comes with its row.
  const factory SyncUpdate.contentOpened(
    CachedChatId chat,
    List<int> ids, {
    DateTime? at,
  }) = SyncUpdate$ContentOpened;

  /// The user read [chat] up to [maxId] (on some device): [stillUnread]
  /// incoming messages remain unread, by the server's count.
  const factory SyncUpdate.readInbox(
    CachedChatId chat, {
    required int maxId,
    required int stillUnread,
  }) = SyncUpdate$ReadInbox;

  /// The others read the user's messages in [chat] up to [maxId].
  const factory SyncUpdate.readOutbox(CachedChatId chat, {required int maxId}) =
      SyncUpdate$ReadOutbox;

  /// A chat was added or changed as a whole (title, kind, mute, folder, pin,
  /// marked unread): its [summary] as it is now.
  const factory SyncUpdate.chatSummary(ChatSummary summary) =
      SyncUpdate$ChatSummary;

  /// The user is no longer in [chat] (left it, removed, the chat deleted).
  const factory SyncUpdate.chatRemoved(CachedChatId chat) =
      SyncUpdate$ChatRemoved;

  /// The pinned chats are now [chats], top first; every other chat is not
  /// pinned.
  const factory SyncUpdate.pinnedOrder(List<CachedChatId> chats) =
      SyncUpdate$PinnedOrder;

  /// The draft of [chat] is now [draft], or none.
  const factory SyncUpdate.draft(CachedChatId chat, ChatDraft? draft) =
      SyncUpdate$Draft;

  /// [chat] moved more than the account log lists: catch it up on its own
  /// (a chat box).
  const factory SyncUpdate.chatTooLong(CachedChatId chat) =
      SyncUpdate$ChatTooLong;

  /// The user's chat filters are now [filters], in order: the whole list
  /// (it is small), after any change of one (made, edited, deleted,
  /// reordered, a chat pinned in one).
  const factory SyncUpdate.filters(ChatFilters filters) = SyncUpdate$Filters;

  /// The account's notification settings are now [settings] (changed on
  /// some device, or reset).
  const factory SyncUpdate.notifySettings(AccountNotifySettings settings) =
      SyncUpdate$NotifySettings;

  /// A change of a [kind] this build does not know.
  const factory SyncUpdate.unknown(String kind) = SyncUpdate$Unknown;

  const SyncUpdate._();
}

/// [SyncUpdate.newMessage].
final class SyncUpdate$NewMessage extends SyncUpdate {
  /// See [SyncUpdate.newMessage].
  const SyncUpdate$NewMessage(
    this.chat,
    this.message, {
    required this.preview,
    this.outgoing = false,
    this.clientMessageId,
    this.mentionsMe = false,
    this.silent = false,
    this.unreadCount,
  }) : super._();

  /// The chat.
  final CachedChatId chat;

  /// The message's row.
  final CachedMessage message;

  /// What the chat list shows of it.
  final MessagePreview preview;

  /// Whether the user sent it.
  final bool outgoing;

  /// The sending device's id of it, when known.
  final String? clientMessageId;

  /// Whether it mentions the user.
  final bool mentionsMe;

  /// Whether its sender asked for no sound.
  final bool silent;

  /// The chat's unread count after it, when the server gives one.
  final int? unreadCount;

  /// The message as the chat list's top message.
  ChatTopMessage get top => ChatTopMessage(
    id: message.id,
    sender: message.sender,
    date: message.createdAt,
    preview: preview,
    outgoing: outgoing,
  );

  @override
  bool operator ==(Object other) =>
      other is SyncUpdate$NewMessage &&
      other.chat == chat &&
      other.message == message &&
      other.preview == preview &&
      other.outgoing == outgoing &&
      other.clientMessageId == clientMessageId &&
      other.mentionsMe == mentionsMe &&
      other.silent == silent &&
      other.unreadCount == unreadCount;

  @override
  int get hashCode => Object.hash(
    chat,
    message,
    preview,
    outgoing,
    clientMessageId,
    mentionsMe,
    silent,
    unreadCount,
  );

  @override
  String toString() => 'SyncUpdate.newMessage($chat, ${message.id})';
}

/// [SyncUpdate.editMessage].
final class SyncUpdate$EditMessage extends SyncUpdate {
  /// See [SyncUpdate.editMessage].
  const SyncUpdate$EditMessage(this.chat, this.message, {required this.preview})
    : super._();

  /// The chat.
  final CachedChatId chat;

  /// The message's row as it is now.
  final CachedMessage message;

  /// What the chat list shows of it.
  final MessagePreview preview;

  @override
  bool operator ==(Object other) =>
      other is SyncUpdate$EditMessage &&
      other.chat == chat &&
      other.message == message &&
      other.preview == preview;

  @override
  int get hashCode => Object.hash(chat, message, preview);

  @override
  String toString() => 'SyncUpdate.editMessage($chat, ${message.id})';
}

/// [SyncUpdate.deleteMessages].
final class SyncUpdate$DeleteMessages extends SyncUpdate {
  /// See [SyncUpdate.deleteMessages].
  const SyncUpdate$DeleteMessages(
    this.chat,
    this.ids, {
    this.topChanged = false,
    this.newTop,
    this.unreadCount,
    this.unreadMentions,
  }) : super._();

  /// The chat.
  final CachedChatId chat;

  /// The messages deleted.
  final List<int> ids;

  /// Whether the chat's top message was deleted: [newTop] is then the new
  /// one, or null for a chat left empty.
  final bool topChanged;

  /// The top message after the delete, when [topChanged].
  final ChatTopMessage? newTop;

  /// The chat's unread count after it, when the server gives one.
  final int? unreadCount;

  /// The chat's unread mentions after it, when the server gives them.
  final int? unreadMentions;

  @override
  bool operator ==(Object other) =>
      other is SyncUpdate$DeleteMessages &&
      other.chat == chat &&
      ValueEquality.lists(other.ids, ids) &&
      other.topChanged == topChanged &&
      other.newTop == newTop &&
      other.unreadCount == unreadCount &&
      other.unreadMentions == unreadMentions;

  @override
  int get hashCode => Object.hash(
    chat,
    Object.hashAll(ids),
    topChanged,
    newTop,
    unreadCount,
    unreadMentions,
  );

  @override
  String toString() => 'SyncUpdate.deleteMessages($chat, ${ids.length} ids)';
}

/// [SyncUpdate.messageReactions].
final class SyncUpdate$MessageReactions extends SyncUpdate {
  /// See [SyncUpdate.messageReactions].
  const SyncUpdate$MessageReactions(this.chat, this.message, this.reactions)
    : super._();

  /// The chat.
  final CachedChatId chat;

  /// The message's id.
  final int message;

  /// Its reactions now, or null for none.
  final MessageReactions? reactions;

  @override
  bool operator ==(Object other) =>
      other is SyncUpdate$MessageReactions &&
      other.chat == chat &&
      other.message == message &&
      other.reactions == reactions;

  @override
  int get hashCode =>
      Object.hash(SyncUpdate$MessageReactions, chat, message, reactions);

  @override
  String toString() => 'SyncUpdate.messageReactions($chat, $message)';
}

/// [SyncUpdate.contentOpened].
final class SyncUpdate$ContentOpened extends SyncUpdate {
  /// See [SyncUpdate.contentOpened].
  const SyncUpdate$ContentOpened(this.chat, this.ids, {this.at}) : super._();

  /// The chat.
  final CachedChatId chat;

  /// The messages opened.
  final List<int> ids;

  /// When, by the server's clock; null when it did not say.
  final DateTime? at;

  @override
  bool operator ==(Object other) =>
      other is SyncUpdate$ContentOpened &&
      other.chat == chat &&
      ValueEquality.lists(other.ids, ids) &&
      other.at?.microsecondsSinceEpoch == at?.microsecondsSinceEpoch;

  @override
  int get hashCode => Object.hash(
    SyncUpdate$ContentOpened,
    chat,
    Object.hashAll(ids),
    at?.microsecondsSinceEpoch,
  );

  @override
  String toString() => 'SyncUpdate.contentOpened($chat, ${ids.length} ids)';
}

/// [SyncUpdate.readInbox].
final class SyncUpdate$ReadInbox extends SyncUpdate {
  /// See [SyncUpdate.readInbox].
  const SyncUpdate$ReadInbox(
    this.chat, {
    required this.maxId,
    required this.stillUnread,
  }) : super._();

  /// The chat.
  final CachedChatId chat;

  /// The newest message read.
  final int maxId;

  /// The incoming messages still unread, by the server's count.
  final int stillUnread;

  @override
  bool operator ==(Object other) =>
      other is SyncUpdate$ReadInbox &&
      other.chat == chat &&
      other.maxId == maxId &&
      other.stillUnread == stillUnread;

  @override
  int get hashCode => Object.hash(chat, maxId, stillUnread);

  @override
  String toString() =>
      'SyncUpdate.readInbox($chat, $maxId, $stillUnread unread)';
}

/// [SyncUpdate.readOutbox].
final class SyncUpdate$ReadOutbox extends SyncUpdate {
  /// See [SyncUpdate.readOutbox].
  const SyncUpdate$ReadOutbox(this.chat, {required this.maxId}) : super._();

  /// The chat.
  final CachedChatId chat;

  /// The newest of the user's messages read by the others.
  final int maxId;

  @override
  bool operator ==(Object other) =>
      other is SyncUpdate$ReadOutbox &&
      other.chat == chat &&
      other.maxId == maxId;

  @override
  int get hashCode => Object.hash(chat, maxId);

  @override
  String toString() => 'SyncUpdate.readOutbox($chat, $maxId)';
}

/// [SyncUpdate.chatSummary].
final class SyncUpdate$ChatSummary extends SyncUpdate {
  /// See [SyncUpdate.chatSummary].
  const SyncUpdate$ChatSummary(this.summary) : super._();

  /// The chat as it is now.
  final ChatSummary summary;

  @override
  bool operator ==(Object other) =>
      other is SyncUpdate$ChatSummary && other.summary == summary;

  @override
  int get hashCode => summary.hashCode;

  @override
  String toString() => 'SyncUpdate.chatSummary(${summary.chat})';
}

/// [SyncUpdate.chatRemoved].
final class SyncUpdate$ChatRemoved extends SyncUpdate {
  /// See [SyncUpdate.chatRemoved].
  const SyncUpdate$ChatRemoved(this.chat) : super._();

  /// The chat.
  final CachedChatId chat;

  @override
  bool operator ==(Object other) =>
      other is SyncUpdate$ChatRemoved && other.chat == chat;

  @override
  int get hashCode => chat.hashCode;

  @override
  String toString() => 'SyncUpdate.chatRemoved($chat)';
}

/// [SyncUpdate.pinnedOrder].
final class SyncUpdate$PinnedOrder extends SyncUpdate {
  /// See [SyncUpdate.pinnedOrder].
  const SyncUpdate$PinnedOrder(this.chats) : super._();

  /// The pinned chats, top first.
  final List<CachedChatId> chats;

  @override
  bool operator ==(Object other) =>
      other is SyncUpdate$PinnedOrder &&
      ValueEquality.lists(other.chats, chats);

  @override
  int get hashCode => Object.hashAll(chats);

  @override
  String toString() => 'SyncUpdate.pinnedOrder(${chats.length} chats)';
}

/// [SyncUpdate.draft].
final class SyncUpdate$Draft extends SyncUpdate {
  /// See [SyncUpdate.draft].
  const SyncUpdate$Draft(this.chat, this.draft) : super._();

  /// The chat.
  final CachedChatId chat;

  /// The draft now, or null for none.
  final ChatDraft? draft;

  @override
  bool operator ==(Object other) =>
      other is SyncUpdate$Draft && other.chat == chat && other.draft == draft;

  @override
  int get hashCode => Object.hash(chat, draft);

  @override
  String toString() =>
      'SyncUpdate.draft($chat, ${draft == null ? 'none' : 'set'})';
}

/// [SyncUpdate.chatTooLong].
final class SyncUpdate$ChatTooLong extends SyncUpdate {
  /// See [SyncUpdate.chatTooLong].
  const SyncUpdate$ChatTooLong(this.chat) : super._();

  /// The chat.
  final CachedChatId chat;

  @override
  bool operator ==(Object other) =>
      other is SyncUpdate$ChatTooLong && other.chat == chat;

  @override
  int get hashCode => chat.hashCode;

  @override
  String toString() => 'SyncUpdate.chatTooLong($chat)';
}

/// [SyncUpdate.filters].
final class SyncUpdate$Filters extends SyncUpdate {
  /// See [SyncUpdate.filters].
  const SyncUpdate$Filters(this.filters) : super._();

  /// The filters now, in order.
  final ChatFilters filters;

  @override
  bool operator ==(Object other) =>
      other is SyncUpdate$Filters && other.filters == filters;

  @override
  int get hashCode => filters.hashCode;

  @override
  String toString() => 'SyncUpdate.filters(${filters.length})';
}

/// [SyncUpdate.notifySettings].
final class SyncUpdate$NotifySettings extends SyncUpdate {
  /// See [SyncUpdate.notifySettings].
  const SyncUpdate$NotifySettings(this.settings) : super._();

  /// The settings now, every kind.
  final AccountNotifySettings settings;

  @override
  bool operator ==(Object other) =>
      other is SyncUpdate$NotifySettings && other.settings == settings;

  @override
  int get hashCode => settings.hashCode;

  @override
  String toString() => 'SyncUpdate.notifySettings';
}

/// [SyncUpdate.unknown].
final class SyncUpdate$Unknown extends SyncUpdate {
  /// See [SyncUpdate.unknown].
  const SyncUpdate$Unknown(this.kind) : super._();

  /// The kind's name on the wire.
  final String kind;

  @override
  bool operator ==(Object other) =>
      other is SyncUpdate$Unknown && other.kind == kind;

  @override
  int get hashCode => kind.hashCode;

  @override
  String toString() => 'SyncUpdate.unknown($kind)';
}
