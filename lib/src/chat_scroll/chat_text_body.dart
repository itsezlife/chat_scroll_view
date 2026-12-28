import 'package:meta/meta.dart';

/// Which text of a message a text body is.
///
/// A message may have both: the caption and the transcript of a voice
/// message. The **text selection subject** is the message either way, and a
/// character range never crosses from one of its bodies to the other.
enum ChatTextBody {
  /// The message's own text, or its caption.
  message,

  /// The transcript of its voice or round item.
  transcript,
}

/// How a text body is named among the documents of the selection model.
///
/// The message's own text is its message id, so everything that names a
/// document by the message (its spoilers among them) means that body.
@internal
@immutable
final class ChatTextBodyDocument {
  const ChatTextBodyDocument._(this.messageId, this.body);

  /// The document of [body] of the message [messageId].
  static Object of(int messageId, ChatTextBody body) => switch (body) {
    ChatTextBody.message => messageId,
    ChatTextBody.transcript => ChatTextBodyDocument._(messageId, body),
  };

  /// The message and the body [document] names; null for a document that is
  /// not a message's.
  static (int messageId, ChatTextBody body)? read(Object? document) =>
      switch (document) {
        final int id => (id, ChatTextBody.message),
        ChatTextBodyDocument(:final messageId, :final body) => (
          messageId,
          body,
        ),
        _ => null,
      };

  /// The message.
  final int messageId;

  /// Its body.
  final ChatTextBody body;

  @override
  bool operator ==(Object other) =>
      other is ChatTextBodyDocument &&
      other.messageId == messageId &&
      other.body == body;

  @override
  int get hashCode => Object.hash(messageId, body);

  @override
  String toString() => 'ChatTextBodyDocument($messageId, ${body.name})';
}
