import 'package:content_model/content_model.dart';

/// [NoticeStrings] in English, for tests and as a host's starting point.
final class EnglishNoticeStrings implements NoticeStrings {
  /// The English words.
  const EnglishNoticeStrings();

  @override
  String get newMessage => 'New message';

  @override
  String get you => 'You';

  @override
  String get reply => 'Reply';

  @override
  String get markAsRead => 'Mark as read';

  @override
  String summary(int messages, int chats) =>
      '$messages new ${messages == 1 ? 'message' : 'messages'} from '
      '$chats ${chats == 1 ? 'chat' : 'chats'}';

  @override
  String previewWord(MessagePreviewKind kind, int count) {
    final (one, many) = switch (kind) {
      MessagePreviewKind.text => ('Message', 'messages'),
      MessagePreviewKind.photo => ('Photo', 'photos'),
      MessagePreviewKind.video => ('Video', 'videos'),
      MessagePreviewKind.gif => ('GIF', 'GIFs'),
      MessagePreviewKind.sticker => ('Sticker', 'stickers'),
      MessagePreviewKind.file => ('File', 'files'),
      MessagePreviewKind.voice => ('Voice message', 'voice messages'),
      MessagePreviewKind.roundVideo => ('Video message', 'video messages'),
      MessagePreviewKind.music => ('Music', 'songs'),
      MessagePreviewKind.media => ('Album', 'media'),
      MessagePreviewKind.location => ('Location', 'locations'),
      MessagePreviewKind.contact => ('Contact', 'contacts'),
      MessagePreviewKind.poll => ('Poll', 'polls'),
      MessagePreviewKind.service => ('Message', 'messages'),
    };
    return count > 1 ? '$count $many' : one;
  }

  @override
  String veiledWord(MessagePreviewKind kind) => switch (kind) {
    MessagePreviewKind.video ||
    MessagePreviewKind.gif => 'Self-destructing video',
    MessagePreviewKind.voice => 'One-time voice message',
    MessagePreviewKind.roundVideo => 'One-time video message',
    _ => 'Self-destructing photo',
  };

  @override
  String spentWord(MessagePreviewKind kind) => switch (kind) {
    MessagePreviewKind.voice => 'Expired voice message',
    MessagePreviewKind.roundVideo => 'Expired video message',
    MessagePreviewKind.video || MessagePreviewKind.gif => 'Video has expired',
    _ => 'Photo has expired',
  };

  @override
  String senderInChat(String sender, String chat) => '$sender @ $chat';

  @override
  String senderLine(String sender, String text) => '$sender: $text';

  @override
  String get privateChats => 'Private chats';

  @override
  String get groups => 'Groups';

  @override
  String get channels => 'Channels';

  @override
  String get inApp => 'In-app notifications';

  @override
  String get other => 'Other';
}
