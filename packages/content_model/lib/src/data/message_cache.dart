import 'package:content_model/src/reactions/message_reactions.dart';
import 'package:meta/meta.dart';

/// The host's key of one chat in a [MessageCache]: any non-empty string the
/// host keeps stable across launches (`backend.42`, `comments`).
extension type const CachedChatId(String value) implements String {}

/// One message as a [MessageCache] keeps it: the few fields the cache
/// queries by, and the rest of the message in [body], which the cache never
/// reads.
///
/// [body] is the host's own encoding (JSON text by convention) and carries
/// its own format version, so a change of the message model goes through the
/// host's body codec, never through a schema change of the cache.
@immutable
final class CachedMessage {
  /// A message [id] of its chat, by [sender], made at [createdAt] and last
  /// changed at [updatedAt], whose other fields are [body], with its
  /// [reactions] and whether its content was opened ([contentOpened]), and
  /// when ([contentOpenedAt]).
  const CachedMessage({
    required this.id,
    required this.sender,
    required this.createdAt,
    required this.updatedAt,
    required this.body,
    this.reactions,
    this.contentOpened = false,
    this.contentOpenedAt,
  });

  /// The message's id in its chat (sequential per chat).
  final int id;

  /// Who wrote the message.
  final String sender;

  /// When the message was made. Kept to the microsecond, as an instant.
  final DateTime createdAt;

  /// When the message last changed. Kept to the microsecond, as an instant.
  final DateTime updatedAt;

  /// The rest of the message, in the host's encoding.
  final String body;

  /// The message's reactions, or null when it has none.
  ///
  /// Beside [body], not in it: they change on their own, without a change
  /// of the message ([updatedAt] stays). A write replaces the row whole, so
  /// a host's row always carries the reactions the server gave with it.
  final MessageReactions? reactions;

  /// Whether the message's media was played or viewed: by the user when it
  /// came in, by its receiver when the user sent it.
  ///
  /// Beside [body] for the same reason as [reactions]: it changes on its
  /// own, by the message's id. A write replaces the row whole, so a host's
  /// row always carries the flag the server gave with it.
  final bool contentOpened;

  /// When its content was opened, by the server's clock, or null while it was
  /// not or when nobody said when. What stays for some seconds after it was
  /// opened goes that long after this time, and at once without one.
  final DateTime? contentOpenedAt;

  /// This message with its content opened [at] a time. The first opening
  /// counts: one opened already stays as it is.
  CachedMessage withContentOpened({DateTime? at}) => CachedMessage(
    id: id,
    sender: sender,
    createdAt: createdAt,
    updatedAt: updatedAt,
    body: body,
    reactions: reactions,
    contentOpened: true,
    contentOpenedAt: contentOpened ? contentOpenedAt : at,
  );

  /// This message with [reactions] in place of its own.
  CachedMessage withReactions(MessageReactions? reactions) => CachedMessage(
    id: id,
    sender: sender,
    createdAt: createdAt,
    updatedAt: updatedAt,
    body: body,
    reactions: reactions,
    contentOpened: contentOpened,
    contentOpenedAt: contentOpenedAt,
  );

  // Equal instants are equal whatever their time zone: a cache gives back
  // the instant it kept, not the zone it was written in.
  @override
  bool operator ==(Object other) =>
      other is CachedMessage &&
      other.id == id &&
      other.sender == sender &&
      other.createdAt.microsecondsSinceEpoch ==
          createdAt.microsecondsSinceEpoch &&
      other.updatedAt.microsecondsSinceEpoch ==
          updatedAt.microsecondsSinceEpoch &&
      other.body == body &&
      other.reactions == reactions &&
      other.contentOpened == contentOpened &&
      other.contentOpenedAt?.microsecondsSinceEpoch ==
          contentOpenedAt?.microsecondsSinceEpoch;

  @override
  int get hashCode => Object.hash(
    id,
    sender,
    createdAt.microsecondsSinceEpoch,
    updatedAt.microsecondsSinceEpoch,
    body,
    reactions,
    contentOpened,
    contentOpenedAt?.microsecondsSinceEpoch,
  );

  // The body and the sender are user content: they stay out of logs.
  @override
  String toString() => 'CachedMessage($id, updated $updatedAt)';
}

/// What a [MessageCache] holds of an id span of one chat: its [messages],
/// and whether the span is [complete].
@immutable
final class CachedSpan {
  /// The span's [messages] and whether it is [complete].
  const CachedSpan(this.messages, {required this.complete});

  /// The messages of the span the cache holds, deleted ones left out, in
  /// ascending id order.
  final List<CachedMessage> messages;

  /// Whether every id of the span was written by one or more
  /// [MessageCache.write]s: the messages are then all the span had when it
  /// was written, and an id without one is a message that did not exist.
  /// Otherwise the span has a hole, and an id without a message is unknown.
  final bool complete;

  @override
  String toString() =>
      'CachedSpan(${messages.length} messages, '
      '${complete ? 'complete' : 'with a hole'})';
}

/// A chat's known span as a [MessageCache] keeps it for a launch without a
/// connection: the oldest and newest ids known and whether each end of the
/// chat was reached.
@immutable
final class CachedChatBounds {
  /// The span from [oldestId] to [newestId] (null when not known), with
  /// [reachedOldest] and [reachedNewest].
  const CachedChatBounds({
    this.oldestId,
    this.newestId,
    this.reachedOldest = false,
    this.reachedNewest = false,
  });

  /// The oldest id known, or null.
  final int? oldestId;

  /// The newest id known, or null.
  final int? newestId;

  /// Whether no message is older than [oldestId].
  final bool reachedOldest;

  /// Whether no message was newer than [newestId] when it was written.
  final bool reachedNewest;

  @override
  bool operator ==(Object other) =>
      other is CachedChatBounds &&
      other.oldestId == oldestId &&
      other.newestId == newestId &&
      other.reachedOldest == reachedOldest &&
      other.reachedNewest == reachedNewest;

  @override
  int get hashCode =>
      Object.hash(oldestId, newestId, reachedOldest, reachedNewest);

  @override
  String toString() =>
      'CachedChatBounds($oldestId${reachedOldest ? ']' : ')'}'
      '..$newestId${reachedNewest ? ']' : ')'})';
}

/// The device's copy of the chats' messages the user has seen, so a chat
/// already read opens and scrolls without a connection, and after a
/// restart.
///
/// Keyed by chat ([CachedChatId]) and message id. Besides the messages it
/// keeps which id spans are **complete**: written whole from the server by
/// [write], so an id there without a message is a message that does not
/// exist. Every other id is a hole: not known. A span a reader asks for is
/// served from the cache only when it is complete ([CachedSpan.complete]).
///
/// ## Deletes
///
/// A deleted message is kept as a tombstone, never served: [write] marks
/// every id of its span it was not given, and [delete] the ids it names. A
/// later [write] or [put] of the id brings it back.
///
/// ## Disposable
///
/// The cache holds only what the server already has, so it may be dropped
/// at any time ([clear]) and filled again. It never holds a message the
/// user has not sent yet: those live in the outbox's own journal.
///
/// ## Failure
///
/// A future fails when the storage cannot be reached or written; a failed
/// write changed nothing. Arguments that break the rules below are
/// programming errors, rejected with an [ArgumentError] (the future fails
/// with it).
abstract interface class MessageCache {
  /// The messages of `[fromId, toId]` of [chat] (both inclusive), and whether
  /// the span is complete. An unknown chat or an empty span reads as no
  /// messages and incomplete. [fromId] must not be greater than [toId].
  Future<CachedSpan> read(CachedChatId chat, int fromId, int toId);

  /// Writes the server's answer for `[fromId, toId]` of [chat] in one step:
  /// [messages] are stored, every other message of the span becomes a
  /// tombstone, and the span becomes complete. Every message must lie in the
  /// span, and no id may appear twice.
  Future<void> write(
    CachedChatId chat,
    int fromId,
    int toId,
    List<CachedMessage> messages,
  );

  /// Stores [messages] of [chat] one by one (a live message, an accepted
  /// send), replacing any earlier copy or tombstone of each id. Which spans
  /// are complete does not change. No id may appear twice.
  Future<void> put(CachedChatId chat, List<CachedMessage> messages);

  /// Makes tombstones of the messages [ids] of [chat]. Which spans are
  /// complete does not change; an id the cache does not hold is ignored.
  Future<void> delete(CachedChatId chat, Iterable<int> ids);

  /// The known span of [chat] last written ([writeBounds]), or null.
  Future<CachedChatBounds?> readBounds(CachedChatId chat);

  /// Keeps [bounds] as the known span of [chat], replacing the earlier one.
  Future<void> writeBounds(CachedChatId chat, CachedChatBounds bounds);

  /// The catch-up cursor of [chat] last written ([writeCursor]), or null.
  ///
  /// The server's opaque mark of the last change the cache has of the chat
  /// (see `MessageCatchUp`); the cache never reads it.
  Future<String?> readCursor(CachedChatId chat);

  /// Keeps [cursor] as the catch-up cursor of [chat], replacing the earlier
  /// one. The bounds are not touched, nor the cursor by [writeBounds].
  Future<void> writeCursor(CachedChatId chat, String cursor);

  /// Every chat the cache holds anything of (a message or tombstone, bounds,
  /// a cursor), in no order: the chats a catch-up visits.
  Future<List<CachedChatId>> readChats();

  /// Drops everything of [chat]: its messages, tombstones, complete spans,
  /// bounds and cursor.
  Future<void> clearChat(CachedChatId chat);

  /// Drops everything of every chat.
  Future<void> clear();
}
