import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatListRow,
        ChatRowSender$Named,
        ChatRowSender$None,
        ChatRowSender$You;
import 'package:chat_ui/src/view_once/spent_media_words.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChatListStrings;
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// Whose words a preview's prefix is.
enum ChatListPrefixKind {
  /// The user's unsent draft ("Draft: "), in the draft colour.
  draft,

  /// The sender in a group ("You: ", "Ann: "), in the sender colour.
  sender,
}

/// The second line of a chat list row, in words and without a widget: the
/// prefix, the small pictures, and the body (the message's own words, or
/// the name of what it is), decided by the row's rules and put in
/// [ChatListStrings]' words. The cell draws it; a test reads it.
///
/// ## The body
///
/// | Message | Body | Media colour |
/// | --- | --- | --- |
/// | media that went once it was opened | that it did ("Expired voice message"), never a prefix or a thumb | yes |
/// | a photo or a video that goes after it is opened | only that ("Self-destructing photo"): no caption, no thumb | yes |
/// | a voice message or a round video to be opened once, where it is named so | only that ("One-time voice message") | yes |
/// | words | the words, with their inline styles, spoilers and inline emoji | no |
/// | media with a caption | the caption, after an emoji naming the kind when no thumb shows it (🖼 photo, 📹 video, 🎤 voice, 🎧 music, 📎 else) | no |
/// | a photo, a video, a GIF, voice, a round video, a location, a contact | its name ("Photo") | yes |
/// | an album | "N photos" when every item is a photo, else "N media" | yes |
/// | a file, or an album of files | the (first) file's name, else "File" | yes |
/// | a sticker | its emoji, then "Sticker" | yes |
/// | a song | its performer and title, after 🎧 | yes |
/// | a poll | its question, after 📊 | yes |
/// | a service line | its words, never a prefix | yes |
///
/// A draft's body is its words. Thumbs show for the top message only.
@immutable
final class ChatListPreviewLine {
  const ChatListPreviewLine._({
    required this.prefix,
    required this.prefixKind,
    required this.thumbs,
    required this.body,
    required this.media,
  });

  /// The line of [row] in [strings]' words, [now] for a message that stays
  /// for some seconds once it was opened (null: as the row has it);
  /// [namesViewOnce] for the words of a recording that can be opened once.
  factory ChatListPreviewLine.of(
    ChatListRow row,
    ChatListStrings strings, {
    DateTime? now,
    bool namesViewOnce = true,
  }) {
    final preview = switch (now) {
      final now? => row.preview.at(now),
      null => row.preview,
    };
    final (prefix, kind) = switch ((row.draft, row.sender)) {
      (true, _) => (strings.draft, ChatListPrefixKind.draft),
      (false, ChatRowSender$You()) => (strings.you, ChatListPrefixKind.sender),
      (false, ChatRowSender$Named(:final name)) => (
        name,
        ChatListPrefixKind.sender,
      ),
      (false, ChatRowSender$None()) => (null, null),
    };
    if (row.draft) {
      return ChatListPreviewLine._(
        prefix: prefix,
        prefixKind: kind,
        thumbs: const [],
        body: preview.text,
        media: false,
      );
    }
    if (preview.spent) {
      return ChatListPreviewLine._(
        prefix: null,
        prefixKind: null,
        thumbs: const [],
        body: RichText.plain(
          SpentMediaWords.ofPreview(preview.kind, strings.spent),
        ),
        media: true,
      );
    }
    final (body, media) = _body(preview, strings, namesViewOnce: namesViewOnce);
    return ChatListPreviewLine._(
      prefix: prefix,
      prefixKind: kind,
      thumbs: preview.thumbs,
      body: body,
      media: media,
    );
  }

  static (RichText, bool) _body(
    MessagePreview preview,
    ChatListStrings strings, {
    required bool namesViewOnce,
  }) {
    if (preview.isVeiled || (namesViewOnce && preview.isRecordingOnce)) {
      return (
        RichText.plain(
          VeiledMediaWords.ofPreview(preview.kind, strings.veiled),
        ),
        true,
      );
    }
    final text = preview.text;
    final words = text.plain.isNotEmpty;
    switch (preview.kind) {
      case MessagePreviewKind.text:
        return (text, false);
      case MessagePreviewKind.service:
        return (text, true);
      // What the media is, not words someone wrote: the media colour.
      case MessagePreviewKind.music:
        return (_after('🎧', text), true);
      case MessagePreviewKind.poll:
        return (_after('📊', text), true);
      case MessagePreviewKind.sticker:
        return (
          RichText.plain(switch (preview.emoji) {
            final emoji? => '$emoji ${strings.sticker}',
            null => strings.sticker,
          }),
          true,
        );
      case MessagePreviewKind.photo ||
          MessagePreviewKind.video ||
          MessagePreviewKind.gif ||
          MessagePreviewKind.media ||
          MessagePreviewKind.file ||
          MessagePreviewKind.voice ||
          MessagePreviewKind.roundVideo ||
          MessagePreviewKind.location ||
          MessagePreviewKind.contact:
        if (words) {
          // A thumb already says what the caption is under.
          if (preview.thumbs.isNotEmpty) return (text, false);
          return (_after(_emojiOf(preview.kind), text), false);
        }
        return (RichText.plain(_nameOf(preview, strings)), true);
    }
  }

  static String _emojiOf(MessagePreviewKind kind) => switch (kind) {
    MessagePreviewKind.photo => '🖼',
    MessagePreviewKind.video || MessagePreviewKind.roundVideo => '📹',
    MessagePreviewKind.voice => '🎤',
    MessagePreviewKind.music => '🎧',
    _ => '📎',
  };

  static String _nameOf(MessagePreview preview, ChatListStrings strings) =>
      switch (preview) {
        MessagePreview(kind: MessagePreviewKind.photo, :final count)
            when count > 1 =>
          strings.photos(count),
        MessagePreview(
          kind: MessagePreviewKind.video || MessagePreviewKind.media,
          :final count,
        )
            when count > 1 =>
          strings.media(count),
        MessagePreview(kind: MessagePreviewKind.media) => strings.album,
        MessagePreview(kind: MessagePreviewKind.photo) => strings.photo,
        MessagePreview(kind: MessagePreviewKind.video) => strings.video,
        MessagePreview(kind: MessagePreviewKind.gif) => strings.gif,
        MessagePreview(kind: MessagePreviewKind.voice) => strings.voice,
        MessagePreview(kind: MessagePreviewKind.roundVideo) =>
          strings.roundVideo,
        MessagePreview(kind: MessagePreviewKind.location) => strings.location,
        MessagePreview(kind: MessagePreviewKind.contact) => strings.contact,
        MessagePreview(kind: MessagePreviewKind.file, :final fileName?)
            when fileName.isNotEmpty =>
          fileName,
        _ => strings.file,
      };

  // [text] after [emoji] and a space, its entities moved along.
  static RichText _after(String emoji, RichText text) {
    final shift = emoji.length + 1;
    return RichText('$emoji ${text.plain}', [
      for (final entity in text.entities)
        Entity(entity.offset + shift, entity.length, entity.kind),
    ]);
  }

  /// The prefix's word, without its colon, or null for none.
  final String? prefix;

  /// Whose words [prefix] is; null without one.
  final ChatListPrefixKind? prefixKind;

  /// The pictures before the body.
  final List<MessagePreviewThumb> thumbs;

  /// The body, one line, with its inline entities.
  final RichText body;

  /// Whether the body is in the media colour (a media name, a service
  /// line).
  final bool media;

  /// The line as plain text, for assistive technology and tests; a spoiler
  /// reads as hidden ([hidden] in its place).
  String plainText({String hidden = '…'}) {
    final words = StringBuffer();
    var cursor = 0;
    for (final entity in body.entities) {
      if (entity.kind != EntityKind.spoiler || entity.offset < cursor) continue;
      words
        ..write(body.plain.substring(cursor, entity.offset))
        ..write(hidden);
      cursor = entity.end;
    }
    words.write(body.plain.substring(cursor));
    return switch (prefix) {
      final prefix? => '$prefix: $words',
      null => '$words',
    };
  }
}
