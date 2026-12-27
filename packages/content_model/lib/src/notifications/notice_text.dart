import 'package:content_model/src/notifications/message_notice.dart';
import 'package:content_model/src/notifications/notification_policy.dart';
import 'package:content_model/src/sync/chat_summary.dart';
import 'package:content_model/src/sync/message_preview.dart';
import 'package:meta/meta.dart';

/// The words of message notifications, in the user's language: supplied by
/// the host.
///
/// Plain Dart on purpose: a background isolate that shows a notice from a
/// push has no widget tree to read words from, so a host keeps the last
/// language's words where it can read them there.
abstract interface class NoticeStrings {
  /// The body of a notice whose preview is hidden, and of one that could
  /// not be opened: "New message".
  String get newMessage;

  /// The user, as a notification names them in a reply: "You".
  String get you;

  /// The reply action: "Reply".
  String get reply;

  /// The mark-as-read action: "Mark as read".
  String get markAsRead;

  /// The summary line: "5 new messages from 2 chats".
  String summary(int messages, int chats);

  /// What a message of [kind] is, [count] of it: "Photo", "3 photos",
  /// "Voice message".
  String previewWord(MessagePreviewKind kind, int count);

  /// A photo or a video that goes after it is opened, not opened yet:
  /// "Self-destructing photo". And a voice message or a round video that can
  /// be opened once: "One-time voice message".
  String veiledWord(MessagePreviewKind kind);

  /// A message of [kind] whose media went once it was opened: "Expired voice
  /// message".
  String spentWord(MessagePreviewKind kind);

  /// A group's sender before the chat: "Anna @ Team".
  String senderInChat(String sender, String chat);

  /// A group's sender before the words: "Anna: hello".
  String senderLine(String sender, String text);

  /// The notification channel or category of private chats.
  String get privateChats;

  /// The notification channel or category of groups.
  String get groups;

  /// The notification channel or category of channels.
  String get channels;

  /// The notification channel of notices posted while the app is in front.
  String get inApp;

  /// The notification channel of everything else (the summary).
  String get other;
}

/// A notice's title and body, as one platform's notification puts them.
///
/// | Form | Private chat | Group | Channel |
/// | --- | --- | --- | --- |
/// | [NoticeTitleForm.android] | sender / words | chat / words | chat / words |
/// | [NoticeTitleForm.apple] | sender / words | chat / "sender: words" | chat / words |
/// | [NoticeTitleForm.desktop] | chat / words | chat / "sender: words" | chat / words |
/// | [NoticeTitleForm.web] | sender / words | "sender @ chat" / words | chat / words |
///
/// The words ([bodyOf]) are the message's preview: its text for a text or
/// service message; a caption, else the kind's word, for media; a
/// sticker's emoji before its word; a file's name when it has no caption;
/// a poll's, a song's, a location's or a contact's text, else the kind's
/// word. A hidden preview, or one with nothing to say, reads
/// [NoticeStrings.newMessage].
@immutable
final class NoticeText {
  /// A notification's [title] and [body].
  const NoticeText({required this.title, required this.body});

  /// [notice]'s title and body in [form], worded by [strings]; whether a
  /// recording that can be opened once is named as such is [namesViewOnce]
  /// (null: in every form but [NoticeTitleForm.apple]).
  factory NoticeText.of(
    MessageNotice notice, {
    required NoticeStrings strings,
    required NoticeTitleForm form,
    bool? namesViewOnce,
  }) {
    final words = bodyOf(
      notice.preview,
      strings,
      namesViewOnce: namesViewOnce ?? form != NoticeTitleForm.apple,
    );
    final sender = notice.sender.name;
    final chat = notice.chatTitle;
    return switch ((form, notice.chatKind)) {
      (_, ChatKind.channel) => NoticeText(title: chat, body: words),
      (NoticeTitleForm.desktop, ChatKind.direct) => NoticeText(
        title: chat,
        body: words,
      ),
      (_, ChatKind.direct) => NoticeText(title: sender, body: words),
      (NoticeTitleForm.android, ChatKind.group) => NoticeText(
        title: chat,
        body: words,
      ),
      (NoticeTitleForm.apple || NoticeTitleForm.desktop, ChatKind.group) =>
        NoticeText(title: chat, body: strings.senderLine(sender, words)),
      (NoticeTitleForm.web, ChatKind.group) => NoticeText(
        title: strings.senderInChat(sender, chat),
        body: words,
      ),
    };
  }

  /// The words of [preview] (null: hidden), worded by [strings].
  ///
  /// A voice message or a round video that can be opened once reads
  /// [NoticeStrings.veiledWord] when [namesViewOnce], else its kind's word.
  static String bodyOf(
    MessagePreview? preview,
    NoticeStrings strings, {
    bool namesViewOnce = true,
  }) {
    if (preview == null) return strings.newMessage;
    if (preview.spent) return strings.spentWord(preview.kind);
    if (preview.isVeiled || (namesViewOnce && preview.isRecordingOnce)) {
      return strings.veiledWord(preview.kind);
    }
    final text = preview.text.plain.trim();
    String word() => strings.previewWord(preview.kind, preview.count);
    final words = switch (preview.kind) {
      MessagePreviewKind.text || MessagePreviewKind.service => text,
      MessagePreviewKind.sticker => switch (preview.emoji) {
        final emoji? when emoji.isNotEmpty => '$emoji ${word()}',
        _ => word(),
      },
      MessagePreviewKind.file when text.isEmpty => switch (preview.fileName) {
        final name? when name.isNotEmpty => name,
        _ => word(),
      },
      _ => text.isEmpty ? word() : text,
    };
    return words.isEmpty ? strings.newMessage : words;
  }

  /// The title.
  final String title;

  /// The body.
  final String body;

  @override
  bool operator ==(Object other) =>
      other is NoticeText && other.title == title && other.body == body;

  @override
  int get hashCode => Object.hash(title, body);

  @override
  String toString() => 'NoticeText(…)';
}
