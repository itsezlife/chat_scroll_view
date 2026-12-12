import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/presence/user_status.dart';
import 'package:content_model/src/sync/chat_summary.dart';
import 'package:content_model/src/sync/message_preview.dart';
import 'package:meta/meta.dart';

/// Where a [MessageNotice] came from.
enum NoticeOrigin {
  /// The account's sync committed the message.
  sync,

  /// A push carried it before the sync confirmed it; the sync's copy
  /// replaces it by [MessageNotice.key].
  push,
}

/// Who wrote a [MessageNotice], as a notification names and pictures them.
@immutable
final class NoticeSender {
  /// The sender [name]; [id], [avatarVersion] and [avatarUrl] when known,
  /// so an adapter can draw their picture.
  const NoticeSender({
    required this.name,
    this.id,
    this.avatarVersion,
    this.avatarUrl,
  });

  /// The sender's user, or null when unknown (a push that did not say).
  final UserId? id;

  /// The name the notification shows.
  final String name;

  /// Changes whenever the sender's picture changes; null when they have
  /// none or it is unknown.
  final int? avatarVersion;

  /// Where the sender's picture can be fetched, when a push said.
  final String? avatarUrl;

  @override
  bool operator ==(Object other) =>
      other is NoticeSender &&
      other.id == id &&
      other.name == name &&
      other.avatarVersion == avatarVersion &&
      other.avatarUrl == avatarUrl;

  @override
  int get hashCode => Object.hash(id, name, avatarVersion, avatarUrl);

  @override
  String toString() => 'NoticeSender(${id ?? '-'})';
}

/// One incoming message as the device shows it outside its chat.
///
/// Identified by [key], (chat, message id): the copy a push brought and the
/// copy the sync commits are the same notice, and the later one replaces
/// the earlier in place.
@immutable
final class MessageNotice {
  /// The notice of message [messageId] of [chat].
  ///
  /// [preview] is null when the message's words must not be shown (the
  /// chat kind's preview is off): the notice then reads as a new message.
  const MessageNotice({
    required this.chat,
    required this.messageId,
    required this.sender,
    required this.chatTitle,
    required this.date,
    this.chatKind = ChatKind.direct,
    this.chatAvatarUrl,
    this.preview,
    this.mention = false,
    this.silent = false,
    this.origin = NoticeOrigin.sync,
  });

  /// The chat.
  final CachedChatId chat;

  /// The message's id in its chat.
  final int messageId;

  /// Who wrote it.
  final NoticeSender sender;

  /// The chat's title.
  final String chatTitle;

  /// What kind of chat it is.
  final ChatKind chatKind;

  /// Where the chat's picture can be fetched (a group's, a channel's),
  /// when a push said.
  final String? chatAvatarUrl;

  /// What the message is and says, or null when its preview is hidden.
  final MessagePreview? preview;

  /// When it was sent.
  final DateTime date;

  /// Whether it mentions or replies to the user: it notifies even in a
  /// muted chat.
  final bool mention;

  /// Whether the sender sent it without sound: it is shown, never alerts.
  final bool silent;

  /// Where it came from.
  final NoticeOrigin origin;

  /// The notice's identity: its chat and message id.
  (CachedChatId, int) get key => (chat, messageId);

  /// This notice with its preview hidden.
  MessageNotice withoutPreview() => preview == null
      ? this
      : MessageNotice(
          chat: chat,
          messageId: messageId,
          sender: sender,
          chatTitle: chatTitle,
          chatKind: chatKind,
          chatAvatarUrl: chatAvatarUrl,
          date: date,
          mention: mention,
          silent: silent,
          origin: origin,
        );

  @override
  bool operator ==(Object other) =>
      other is MessageNotice &&
      other.chat == chat &&
      other.messageId == messageId &&
      other.sender == sender &&
      other.chatTitle == chatTitle &&
      other.chatKind == chatKind &&
      other.chatAvatarUrl == chatAvatarUrl &&
      other.preview == preview &&
      other.date.microsecondsSinceEpoch == date.microsecondsSinceEpoch &&
      other.mention == mention &&
      other.silent == silent &&
      other.origin == origin;

  @override
  int get hashCode => Object.hash(
    chat,
    messageId,
    sender,
    chatTitle,
    chatKind,
    chatAvatarUrl,
    preview,
    date.microsecondsSinceEpoch,
    mention,
    silent,
    origin,
  );

  // Ids only: a notice's words never reach a log.
  @override
  String toString() => 'MessageNotice($chat, $messageId, ${origin.name})';
}
