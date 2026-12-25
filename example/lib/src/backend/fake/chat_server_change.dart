import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:flutter/foundation.dart';

/// One change the fake server made to a chat, as its account's update log
/// hears it ([ChatServer$Fake.changes]).
@immutable
sealed class DemoServerChange {
  /// [message] was stored in [chatId]: a send's or a peer's.
  const factory DemoServerChange.stored(
    ChatId chatId,
    DemoServerMessage message,
  ) = DemoServerChange$Stored;

  /// The stored [message] of [chatId] was edited; it is as it is now.
  const factory DemoServerChange.edited(
    ChatId chatId,
    DemoServerMessage message,
  ) = DemoServerChange$Edited;

  /// The messages [ids] of [chatId] were deleted.
  const factory DemoServerChange.deleted(ChatId chatId, List<int> ids) =
      DemoServerChange$Deleted;

  /// A peer read [chatId] up to [upTo].
  const factory DemoServerChange.peerRead(ChatId chatId, int upTo) =
      DemoServerChange$PeerRead;

  /// The user read [chatId] up to [upTo].
  const factory DemoServerChange.userRead(ChatId chatId, int upTo) =
      DemoServerChange$UserRead;

  const DemoServerChange._(this.chatId);

  /// The chat.
  final ChatId chatId;
}

/// [DemoServerChange.stored].
final class DemoServerChange$Stored extends DemoServerChange {
  /// See [DemoServerChange.stored].
  const DemoServerChange$Stored(super.chatId, this.message) : super._();

  /// The message stored.
  final DemoServerMessage message;
}

/// [DemoServerChange.edited].
final class DemoServerChange$Edited extends DemoServerChange {
  /// See [DemoServerChange.edited].
  const DemoServerChange$Edited(super.chatId, this.message) : super._();

  /// The message as it is now.
  final DemoServerMessage message;
}

/// [DemoServerChange.deleted].
final class DemoServerChange$Deleted extends DemoServerChange {
  /// See [DemoServerChange.deleted].
  const DemoServerChange$Deleted(super.chatId, this.ids) : super._();

  /// The messages deleted.
  final List<int> ids;
}

/// [DemoServerChange.peerRead].
final class DemoServerChange$PeerRead extends DemoServerChange {
  /// See [DemoServerChange.peerRead].
  const DemoServerChange$PeerRead(super.chatId, this.upTo) : super._();

  /// The newest message read.
  final int upTo;
}

/// [DemoServerChange.userRead].
final class DemoServerChange$UserRead extends DemoServerChange {
  /// See [DemoServerChange.userRead].
  const DemoServerChange$UserRead(super.chatId, this.upTo) : super._();

  /// The newest message read.
  final int upTo;
}
