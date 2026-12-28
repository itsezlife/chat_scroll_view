import 'package:chat_ui/src/view_once/spent_media_words.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';

/// The notification rules' words ([NoticeStrings]) read from the host's
/// chrome strings: the notices' own from [notification], what a message is
/// and the user's name from [chatList] (the words the chat list's rows
/// already use).
///
/// `NoticeStrings` lives in the pure-Dart model, which knows no chrome
/// strings; this is the one place they meet. A host that words notices in a
/// background isolate (no widget tree) keeps its own `NoticeStrings`.
final class NotificationStringsWords implements NoticeStrings {
  /// The words of [notification] and [chatList].
  const NotificationStringsWords(this.notification, this.chatList);

  /// The words of [strings].
  NotificationStringsWords.of(ChromeStrings strings)
    : this(strings.notification, strings.chatList);

  /// The notices' own words.
  final NotificationStrings notification;

  /// What a message is, the user's name, mark as read.
  final ChatListStrings chatList;

  @override
  String get newMessage => notification.newMessage;

  @override
  String get you => chatList.you;

  @override
  String get reply => notification.reply;

  @override
  String get markAsRead => chatList.actions.markAsRead;

  @override
  String summary(int messages, int chats) =>
      notification.summary(messages, chats);

  @override
  String previewWord(MessagePreviewKind kind, int count) => switch (kind) {
    MessagePreviewKind.photo when count > 1 => chatList.photos(count),
    MessagePreviewKind.video ||
    MessagePreviewKind.media when count > 1 => chatList.media(count),
    MessagePreviewKind.photo => chatList.photo,
    MessagePreviewKind.video => chatList.video,
    MessagePreviewKind.gif => chatList.gif,
    MessagePreviewKind.sticker => chatList.sticker,
    MessagePreviewKind.file => chatList.file,
    MessagePreviewKind.voice => chatList.voice,
    MessagePreviewKind.roundVideo => chatList.roundVideo,
    MessagePreviewKind.media => chatList.album,
    MessagePreviewKind.location => chatList.location,
    MessagePreviewKind.contact => chatList.contact,
    // The rows name these by their text; with none, a notice says only that
    // a message came.
    MessagePreviewKind.text ||
    MessagePreviewKind.service ||
    MessagePreviewKind.music ||
    MessagePreviewKind.poll => notification.newMessage,
  };

  @override
  String veiledWord(MessagePreviewKind kind) =>
      VeiledMediaWords.ofPreview(kind, chatList.veiled);

  @override
  String spentWord(MessagePreviewKind kind) =>
      SpentMediaWords.ofPreview(kind, chatList.spent);

  @override
  String senderInChat(String sender, String chat) =>
      notification.senderInChat(sender, chat);

  @override
  String senderLine(String sender, String text) =>
      notification.senderLine(sender, text);

  @override
  String get privateChats => notification.privateChats;

  @override
  String get groups => notification.groups;

  @override
  String get channels => notification.channels;

  @override
  String get inApp => notification.inApp;

  @override
  String get other => notification.other;
}
