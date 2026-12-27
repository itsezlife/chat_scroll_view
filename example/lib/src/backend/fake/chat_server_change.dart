import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart' show MessageReactions;
import 'package:flutter/foundation.dart';

/// One change the fake server made to a chat, as its account's update log
/// hears it ([ChatServer$Fake.changes]).
@immutable
sealed class ChatServerChange {
  /// [message] was stored in [chatId]: a send's or a peer's.
  const factory ChatServerChange.stored(
    ChatId chatId,
    ChatServerMessage message,
  ) = ChatServerChange$Stored;

  /// The stored [message] of [chatId] was edited; it is as it is now.
  const factory ChatServerChange.edited(
    ChatId chatId,
    ChatServerMessage message,
  ) = ChatServerChange$Edited;

  /// The messages [ids] of [chatId] were deleted.
  const factory ChatServerChange.deleted(ChatId chatId, List<int> ids) =
      ChatServerChange$Deleted;

  /// A peer read [chatId] up to [upTo].
  const factory ChatServerChange.peerRead(ChatId chatId, int upTo) =
      ChatServerChange$PeerRead;

  /// The user read [chatId] up to [upTo].
  const factory ChatServerChange.userRead(ChatId chatId, int upTo) =
      ChatServerChange$UserRead;

  /// The reactions of the message [id] of [chatId] are now [reactions], as
  /// the user is told them; null for none.
  const factory ChatServerChange.reacted(
    ChatId chatId,
    int id,
    MessageReactions? reactions,
  ) = ChatServerChange$Reacted;

  /// The messages [ids] of [chatId] were opened: received ones by the user, or
  /// the user's own by someone they were sent to.
  const factory ChatServerChange.contentOpened(
    ChatId chatId,
    List<int> ids, {
    required DateTime at,
  }) = ChatServerChange$ContentOpened;

  /// What the server says of [chatId] beside its messages changed.
  const factory ChatServerChange.facts(ChatId chatId) = ChatServerChange$Facts;

  /// The user is no longer in [chatId]: someone took them out of it.
  const factory ChatServerChange.removed(ChatId chatId) =
      ChatServerChange$Removed;

  const ChatServerChange._(this.chatId);

  /// The chat.
  final ChatId chatId;
}

/// [ChatServerChange.stored].
final class ChatServerChange$Stored extends ChatServerChange {
  /// See [ChatServerChange.stored].
  const ChatServerChange$Stored(super.chatId, this.message) : super._();

  /// The message stored.
  final ChatServerMessage message;
}

/// [ChatServerChange.edited].
final class ChatServerChange$Edited extends ChatServerChange {
  /// See [ChatServerChange.edited].
  const ChatServerChange$Edited(super.chatId, this.message) : super._();

  /// The message as it is now.
  final ChatServerMessage message;
}

/// [ChatServerChange.deleted].
final class ChatServerChange$Deleted extends ChatServerChange {
  /// See [ChatServerChange.deleted].
  const ChatServerChange$Deleted(super.chatId, this.ids) : super._();

  /// The messages deleted.
  final List<int> ids;
}

/// [ChatServerChange.peerRead].
final class ChatServerChange$PeerRead extends ChatServerChange {
  /// See [ChatServerChange.peerRead].
  const ChatServerChange$PeerRead(super.chatId, this.upTo) : super._();

  /// The newest message read.
  final int upTo;
}

/// [ChatServerChange.userRead].
final class ChatServerChange$UserRead extends ChatServerChange {
  /// See [ChatServerChange.userRead].
  const ChatServerChange$UserRead(super.chatId, this.upTo) : super._();

  /// The newest message read.
  final int upTo;
}

/// [ChatServerChange.reacted].
final class ChatServerChange$Reacted extends ChatServerChange {
  /// See [ChatServerChange.reacted].
  const ChatServerChange$Reacted(super.chatId, this.id, this.reactions)
    : super._();

  /// The message, by its server id.
  final int id;

  /// Its reactions now; null for none.
  final MessageReactions? reactions;
}

/// [ChatServerChange.contentOpened].
final class ChatServerChange$ContentOpened extends ChatServerChange {
  /// See [ChatServerChange.contentOpened].
  const ChatServerChange$ContentOpened(
    super.chatId,
    this.ids, {
    required this.at,
  }) : super._();

  /// The messages opened, in ascending id.
  final List<int> ids;

  /// When, by the server's clock.
  final DateTime at;
}

/// [ChatServerChange.facts].
final class ChatServerChange$Facts extends ChatServerChange {
  /// See [ChatServerChange.facts].
  const ChatServerChange$Facts(super.chatId) : super._();
}

/// [ChatServerChange.removed].
final class ChatServerChange$Removed extends ChatServerChange {
  /// See [ChatServerChange.removed].
  const ChatServerChange$Removed(super.chatId) : super._();
}
