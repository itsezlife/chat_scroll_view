import 'package:content_model/src/data/message_cache.dart';
import 'package:meta/meta.dart';

/// What the user did with a notification, as a sink reports it.
@immutable
sealed class NoticeResponse {
  /// Tapped [chat]'s notification (or the in-app banner), on [messageId]
  /// when the platform says which message: the host opens the chat.
  const factory NoticeResponse.opened(CachedChatId chat, {int? messageId}) =
      NoticeResponse$Opened;

  /// Replied [text] from [chat]'s notification to [toMessage]: the host
  /// sends it and reads the chat up to [toMessage].
  const factory NoticeResponse.replied(
    CachedChatId chat, {
    required String text,
    required int toMessage,
  }) = NoticeResponse$Replied;

  /// Marked [chat] read up to [maxId] from its notification.
  const factory NoticeResponse.markedRead(
    CachedChatId chat, {
    required int maxId,
  }) = NoticeResponse$MarkedRead;

  /// Swiped [chat]'s notification away while it showed messages up to
  /// [upTo]: those are not shown again.
  const factory NoticeResponse.swiped(CachedChatId chat, {required int upTo}) =
      NoticeResponse$Swiped;

  const NoticeResponse._();

  /// The chat it is about.
  CachedChatId get chat;
}

/// [NoticeResponse.opened].
final class NoticeResponse$Opened extends NoticeResponse {
  /// See [NoticeResponse.opened].
  const NoticeResponse$Opened(this.chat, {this.messageId}) : super._();

  @override
  final CachedChatId chat;

  /// The message tapped, when the platform says.
  final int? messageId;

  @override
  bool operator ==(Object other) =>
      other is NoticeResponse$Opened &&
      other.chat == chat &&
      other.messageId == messageId;

  @override
  int get hashCode => Object.hash(chat, messageId);

  @override
  String toString() => 'NoticeResponse.opened($chat, $messageId)';
}

/// [NoticeResponse.replied].
final class NoticeResponse$Replied extends NoticeResponse {
  /// See [NoticeResponse.replied].
  const NoticeResponse$Replied(
    this.chat, {
    required this.text,
    required this.toMessage,
  }) : super._();

  @override
  final CachedChatId chat;

  /// The reply's words.
  final String text;

  /// The message replied to: the newest the notification showed.
  final int toMessage;

  @override
  bool operator ==(Object other) =>
      other is NoticeResponse$Replied &&
      other.chat == chat &&
      other.text == text &&
      other.toMessage == toMessage;

  @override
  int get hashCode => Object.hash(chat, text, toMessage);

  // Never the reply's words: a response may be logged.
  @override
  String toString() => 'NoticeResponse.replied($chat, to $toMessage)';
}

/// [NoticeResponse.markedRead].
final class NoticeResponse$MarkedRead extends NoticeResponse {
  /// See [NoticeResponse.markedRead].
  const NoticeResponse$MarkedRead(this.chat, {required this.maxId}) : super._();

  @override
  final CachedChatId chat;

  /// The newest message to read.
  final int maxId;

  @override
  bool operator ==(Object other) =>
      other is NoticeResponse$MarkedRead &&
      other.chat == chat &&
      other.maxId == maxId;

  @override
  int get hashCode => Object.hash(chat, maxId);

  @override
  String toString() => 'NoticeResponse.markedRead($chat, $maxId)';
}

/// [NoticeResponse.swiped].
final class NoticeResponse$Swiped extends NoticeResponse {
  /// See [NoticeResponse.swiped].
  const NoticeResponse$Swiped(this.chat, {required this.upTo}) : super._();

  @override
  final CachedChatId chat;

  /// The newest message the swiped notification showed.
  final int upTo;

  @override
  bool operator ==(Object other) =>
      other is NoticeResponse$Swiped &&
      other.chat == chat &&
      other.upTo == upTo;

  @override
  int get hashCode => Object.hash(chat, upTo);

  @override
  String toString() => 'NoticeResponse.swiped($chat, $upTo)';
}
