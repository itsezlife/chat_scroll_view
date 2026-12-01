import 'package:chat_outbox/src/message/outgoing_status.dart';

/// The kind of chat, as the mark by the time of the user's own message
/// weighs it ([DeliveryMark.of]): who could read the message, and whether
/// the chat shows a read state at all.
enum DeliveryChat {
  /// A one-to-one chat with another user: the second check once they read
  /// up to the message.
  peer,

  /// A group: the second check once any member read up to the message. The
  /// chat has one read point for the user's messages, not one per member.
  group,

  /// The chat with oneself (saved messages): no one else reads it, so a
  /// sent message shows two checks at once.
  self,

  /// A chat with a bot, which reads what it is sent: two checks at once.
  bot,

  /// A channel the user posts to: a sent post shows no checks (its views
  /// stand there instead); a post on its way or failed shows as in any chat.
  channel,
}

/// The mark by the time of the user's own message: a clock while it is on
/// its way, one check once sent, two once read, the failed mark when it was
/// not sent, or none.
///
/// One rule for every kind of message: a text, a media message, a sticker,
/// a GIF and an emoji-only message take the same mark in the same state,
/// and only how the host draws it differs (in the bubble, on the media, on
/// the pill of a message without a bubble).
enum DeliveryMark {
  /// No mark: a cancelled message, or a sent post in a channel.
  none,

  /// On its way: preparing, uploading or publishing.
  clock,

  /// Sent, not read yet: one check.
  sent,

  /// Read: two checks.
  read,

  /// Not sent: the failed mark, which offers Retry and Delete.
  failed;

  /// The mark of a message of [status] in a chat of kind [chat]; [isRead]
  /// is whether the chat's read point for the user's messages reached it
  /// (the server's, which the outbox does not know). A message the chat
  /// holds from the server, not the outbox, is [OutgoingStatus.sent].
  ///
  /// | Chat | Sending | Sent | Read | Failed |
  /// | --- | --- | --- | --- | --- |
  /// | [DeliveryChat.peer], [DeliveryChat.group] | [clock] | [sent] | [read] | [failed] |
  /// | [DeliveryChat.self], [DeliveryChat.bot] | [clock] | [read] | [read] | [failed] |
  /// | [DeliveryChat.channel] | [clock] | [none] | [none] | [failed] |
  ///
  /// A cancelled message shows [none] in every chat.
  ///
  /// A sent message with an edit the server has not confirmed
  /// ([editPending], `ChatEdits.isPending`) shows [clock] in every chat,
  /// a channel post included, until the server answers the edit: the edit
  /// is on its way as a send is.
  static DeliveryMark of(
    OutgoingStatus status, {
    required DeliveryChat chat,
    required bool isRead,
    bool editPending = false,
  }) => switch (status) {
    OutgoingStatus$Sent() when editPending => clock,
    OutgoingStatus$Preparing() ||
    OutgoingStatus$Uploading() ||
    OutgoingStatus$Publishing() => clock,
    OutgoingStatus$Failed() => failed,
    OutgoingStatus$Cancelled() => none,
    OutgoingStatus$Sent() => switch (chat) {
      DeliveryChat.self || DeliveryChat.bot => read,
      DeliveryChat.channel => none,
      DeliveryChat.peer || DeliveryChat.group => isRead ? read : sent,
    },
  };
}
