import 'package:content_model/src/emoji/emoji_only_text.dart';
import 'package:content_model/src/identity/content_descriptor.dart';
import 'package:content_model/src/identity/content_key.dart';
import 'package:content_model/src/media/audio_details.dart';
import 'package:content_model/src/media/media_item.dart';
import 'package:content_model/src/media/media_item_kind.dart';
import 'package:content_model/src/media/media_lifetime.dart';
import 'package:content_model/src/rich_text/entity.dart';
import 'package:content_model/src/rich_text/entity_kind.dart';
import 'package:content_model/src/rich_text/rich_text.dart';
import 'package:content_model/src/sync/message_preview_policy.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// What a message is, as a chat list row names it.
///
/// Open in the sense that a newer source may send a kind an older build does
/// not know: [fromValue] reads it as [text], so the row still shows the
/// message's words.
enum MessagePreviewKind {
  /// Words only.
  text('text'),

  /// A photo, or several in one album.
  photo('photo'),

  /// A video, or several in one album.
  video('video'),

  /// A GIF.
  gif('gif'),

  /// A sticker; [MessagePreview.emoji] is the emoji it stands for.
  sticker('sticker'),

  /// A file, or several in one album; [MessagePreview.fileName] names the
  /// first.
  file('file'),

  /// A voice message.
  voice('voice'),

  /// A round video message.
  roundVideo('round_video'),

  /// A song; [MessagePreview.text] is its performer and title, or its file
  /// name (a [MessagePreviewForm] may order them otherwise, or show the
  /// caption).
  music('music'),

  /// An album of more than one kind of media.
  media('media'),

  /// A location.
  location('location'),

  /// A contact.
  contact('contact'),

  /// A poll; [MessagePreview.text] is its question.
  poll('poll'),

  /// Something that happened in the chat (a member joined, the title
  /// changed): [MessagePreview.text] says what, and the row shows it
  /// without a sender, in the service style.
  service('service');

  const MessagePreviewKind(this.value);

  /// The kind written as [value]; an unknown or missing value is [text].
  factory MessagePreviewKind.fromValue(String? value) {
    for (final kind in values) {
      if (kind.value == value) return kind;
    }
    return text;
  }

  /// The stable string a store writes.
  final String value;
}

/// One small picture a chat list row shows before its text: a photo's, a
/// video's (with a play glyph) or a GIF's. A sticker has none: it is named
/// by its emoji.
///
/// [descriptor] is what the item is, as the message describes it: its
/// form, its size and the small preview the message carries (a server's
/// stripped thumbnail). A row draws the thumb from it before the chat has
/// ever been opened, and a host warms the item's picture by it ahead of
/// the row, the way the message's own cell in the chat would: the same key,
/// the same facts. Null for a thumb that names only its key (a summary kept
/// before the descriptor was carried); the host's pipeline then describes
/// the key itself.
@immutable
final class MessagePreviewThumb {
  /// The picture of [content], which only its key names; [plays] for a
  /// video or a GIF, [spoiler] when the item hides behind a spoiler (the
  /// thumb is blurred).
  const MessagePreviewThumb(
    this.content, {
    this.plays = false,
    this.spoiler = false,
  }) : descriptor = null;

  /// The thumb of [descriptor]'s content, as its message describes it.
  MessagePreviewThumb.of(
    ContentDescriptor this.descriptor, {
    this.plays = false,
    this.spoiler = false,
  }) : content = descriptor.key;

  /// The content shown.
  final ContentKey content;

  /// Whether the item plays (the thumb carries a play glyph).
  final bool plays;

  /// Whether the item is hidden behind a spoiler.
  final bool spoiler;

  /// What the item is, as its message describes it; null when the thumb
  /// names only [content].
  final ContentDescriptor? descriptor;

  @override
  bool operator ==(Object other) =>
      other is MessagePreviewThumb &&
      other.content == content &&
      other.plays == plays &&
      other.spoiler == spoiler &&
      other.descriptor == descriptor;

  @override
  int get hashCode => Object.hash(content, plays, spoiler, descriptor);

  @override
  String toString() => 'MessagePreviewThumb($content)';
}

/// A message as one chat list row shows it, before it is put in words: its
/// kind (a photo, an album of three videos, a sticker, words only), the
/// small pictures shown before the text, and its text as one line.
///
/// The words around the kind ("Photo", "3 videos", "File: name") are the
/// presentation's, in its language; this value carries only what the
/// message is, so the same summary reads right in every language and the
/// device's copy of the chat list needs no rewrite when the language
/// changes.
///
/// [text] is already one line ([oneLine]): line breaks and runs of blanks
/// are one space, the ends trimmed, cut at [maxLength]. It keeps the
/// entities a line can draw (styles, spoilers, links, mentions, usernames,
/// hashtags, inline content such as a custom emoji); block ones (a code
/// block, a list, a quote) read as their text.
@immutable
final class MessagePreview {
  /// A preview of [kind], [count] items of it, with [text] and [thumbs].
  ///
  /// [text] is taken as given; [MessagePreview.of] makes it one line. One that
  /// is [viewOnce] has no thumbs, whatever [thumbs] says: nobody sees such a
  /// picture until they open it, nor after.
  const MessagePreview({
    this.kind = MessagePreviewKind.text,
    this.count = 1,
    this.text = RichText.empty,
    List<MessagePreviewThumb> thumbs = const [],
    this.fileName,
    this.emoji,
    this.viewOnce = false,
    this.staysFor,
    this.goesAt,
    this.spent = false,
  }) : assert(count >= 1, 'A preview names at least one item.'),
       thumbs = viewOnce ? const [] : thumbs;

  /// A preview of words only: [text] as one line.
  factory MessagePreview.text(String text) =>
      MessagePreview(text: oneLine(RichText.plain(text)));

  /// The preview of a message of [body] with [media] attached, in order.
  ///
  /// | Message | Kind | Thumbs |
  /// | --- | --- | --- |
  /// | no media, a body of one document-keyed emoji [describe] calls a sticker | [MessagePreviewKind.sticker], [emoji] the descriptor's, else the alt when that is an emoji; no text | none: a sticker is named by its emoji |
  /// | no media, a body of one document-keyed emoji [describe] calls a GIF | [MessagePreviewKind.gif]; no text | the document |
  /// | no media | [MessagePreviewKind.text] | none |
  /// | one item, or several of one kind | that kind (a photo, a video, an animation as a GIF, a voice message, a round video, a file), [count] of them; the body is the caption | each picture, up to [maxThumbs] |
  /// | a song, or several | [MessagePreviewKind.music]; the text is the first one's performer and title as [form] puts them, else its file name | the covers, when [form] shows them |
  /// | several of more than one kind | [MessagePreviewKind.media] | each picture, up to [maxThumbs] |
  ///
  /// Once [opened], at [openedAt] when that is known, a message with an item
  /// that goes after it was opened is [toOpened], its caption with it.
  ///
  /// A picture that goes once it was opened ([MediaItem.isVeiled]) is told by
  /// its kind alone: no thumb and no caption. A round video that does has no
  /// thumb either.
  ///
  /// A file or a voice message has no thumb. [fileName] is the first item's
  /// name, so an album of files reads as its first file, as one of a single
  /// file does. [service] makes the body a service line
  /// ([MessagePreviewKind.service]), whatever else the message holds.
  ///
  /// [form] is the place's, from a [MessagePreviewPolicy]; [songWords] are
  /// the words it takes for a song's missing names. A preview kept with
  /// them keeps the language they were in, so a stored one leaves them out.
  factory MessagePreview.of(
    RichText body, {
    List<MediaItem> media = const [],
    ContentDescriptor? Function(ContentKey key)? describe,
    bool service = false,
    bool opened = false,
    DateTime? openedAt,
    MessagePreviewForm form = MessagePreviewForm.standard,
    SongWords? songWords,
  }) {
    if (service) {
      return MessagePreview(
        kind: MessagePreviewKind.service,
        text: oneLine(body),
      );
    }
    if (media.isEmpty) {
      if (_lone(body, describe) case final lone?) return lone;
      return MessagePreview(text: oneLine(body));
    }
    final viewOnce = media.any((item) => item.lifetime.isLimited);
    final kinds = {for (final item in media) _kindOf(item.kind)};
    final kind = kinds.length == 1 ? kinds.single : MessagePreviewKind.media;
    final staysFor = _staysFor(media);
    if (opened && viewOnce) {
      return MessagePreview(
        kind: kind,
        count: media.length,
        viewOnce: true,
        staysFor: staysFor,
      ).toOpened(at: openedAt);
    }
    if (media.any((item) => item.isVeiled)) {
      return MessagePreview(
        kind: kind,
        count: media.length,
        viewOnce: true,
        staysFor: staysFor,
      );
    }
    final names =
        kind == MessagePreviewKind.music &&
        form.song != SongPreviewText.caption;
    return MessagePreview(
      kind: kind,
      count: media.length,
      text: oneLine(
        names
            ? RichText.plain(form.songLine(media.first, words: songWords))
            : body,
      ),
      thumbs: [
        for (final item in media)
          if (form.showsThumb(item)) ?_thumbOf(item),
      ].take(maxThumbs).toList(growable: false),
      fileName: media.first.descriptor.fileName,
      viewOnce: viewOnce,
      staysFor: staysFor,
    );
  }

  // How long what [media] holds stays once opened, when that is a time.
  static Duration? _staysFor(List<MediaItem> media) {
    for (final item in media) {
      switch (item.lifetime) {
        case MediaLifetime$Seconds(:final seconds):
          return Duration(seconds: seconds);
        case MediaLifetime$Once():
          return null;
        case MediaLifetime$None():
          break;
      }
    }
    return null;
  }

  /// What the message is.
  final MessagePreviewKind kind;

  /// How many items of [kind] (an album's); 1 for a message of one or none.
  final int count;

  /// The message's words as one line (a caption, the text, a poll's
  /// question, a service line), with its inline entities.
  final RichText text;

  /// The pictures shown before the text, at most [maxThumbs]; none of a
  /// message that is [viewOnce].
  final List<MessagePreviewThumb> thumbs;

  /// The name of the first item's file, or null.
  final String? fileName;

  /// The emoji a sticker stands for, or null.
  final String? emoji;

  /// Whether an item goes after it is opened, so a place may give it a word
  /// of its own.
  final bool viewOnce;

  /// How long that item stays once it is opened; null when it goes with the
  /// one opening, or never.
  final Duration? staysFor;

  /// When that item goes, once it was opened; null while it was not, and for
  /// one that goes at once. A place reads the preview [at] the time it draws.
  final DateTime? goesAt;

  /// Whether that item was opened and is gone: a place says only so, by
  /// [kind], and there is nothing else to show.
  final bool spent;

  /// Whether it is a voice message or a round video that can be opened once
  /// and was not yet: a place may name it so
  /// ([MessagePreviewForm.namesViewOnce]).
  bool get isRecordingOnce =>
      viewOnce &&
      !spent &&
      (kind == MessagePreviewKind.voice ||
          kind == MessagePreviewKind.roundVideo);

  /// Whether it is a picture nobody sees until they open it, so it is told by
  /// a word of its own.
  bool get isVeiled =>
      viewOnce &&
      !spent &&
      switch (kind) {
        MessagePreviewKind.photo ||
        MessagePreviewKind.video ||
        MessagePreviewKind.gif => true,
        _ => false,
      };

  /// The preview once the message was opened [at] a time: what stays for a
  /// while goes that much later, what stays for none of it (or was opened
  /// nobody knows when) is gone, and one that is not [viewOnce] is as it was.
  /// The first opening counts.
  MessagePreview toOpened({DateTime? at}) {
    if (!viewOnce || spent || goesAt != null) return this;
    final staysFor = this.staysFor;
    if (staysFor == null || at == null) return toSpent();
    return MessagePreview(
      kind: kind,
      count: count,
      viewOnce: true,
      staysFor: staysFor,
      goesAt: at.add(staysFor),
    );
  }

  /// The preview as it is told [now]: gone once its time is over.
  MessagePreview at(DateTime now) => switch (goesAt) {
    final goesAt? when !now.isBefore(goesAt) => toSpent(),
    _ => this,
  };

  /// The preview with what goes once opened gone; any other one is as it was.
  MessagePreview toSpent() => !viewOnce || spent
      ? this
      : MessagePreview(kind: kind, count: count, viewOnce: true, spent: true);

  /// How long [text] may be: a row shows one line, and the rest is never
  /// laid out.
  static const int maxLength = 150;

  /// How many pictures a row shows at most.
  static const int maxThumbs = 3;

  /// [text] as one line: every run of blanks (line breaks among them) one
  /// space, the ends trimmed, cut at [maxLength] (never inside a surrogate
  /// pair), with its inline entities moved along and its block ones (a code
  /// block, a list, a quote) dropped.
  static RichText oneLine(RichText text) {
    final plain = text.plain;
    final out = StringBuffer();
    // The output offset of each input code unit, for the spoilers.
    final at = List<int>.filled(plain.length + 1, 0);
    var pendingBlank = false;
    for (var i = 0; i < plain.length; i++) {
      at[i] = out.length + (pendingBlank && out.isNotEmpty ? 1 : 0);
      final unit = plain.codeUnitAt(i);
      if (_isBlank(unit)) {
        pendingBlank = true;
        continue;
      }
      if (pendingBlank && out.isNotEmpty) out.write(' ');
      pendingBlank = false;
      out.writeCharCode(unit);
    }
    at[plain.length] = out.length;
    var line = out.toString();
    if (line.length > maxLength) {
      var end = maxLength;
      if (RichText.splitsSurrogatePair(line, end)) end--;
      line = line.substring(0, end);
    }
    final kept = <Entity>[];
    for (final entity in text.entities) {
      if (!_inline(entity.kind)) continue;
      final start = at[entity.offset].clamp(0, line.length);
      final end = at[entity.end].clamp(0, line.length);
      // An atomic entity (an inline emoji) cut short is dropped, not drawn
      // half.
      if (end <= start) continue;
      if (entity.kind.isAtomic && end - start != entity.length) continue;
      kept.add(Entity(start, end - start, entity.kind));
    }
    return RichText(line, kept);
  }

  static bool _inline(EntityKind kind) => switch (kind) {
    EntityKind$CodeBlock() || EntityKind$List() => false,
    EntityKind$Style(style: EntityStyle.quote) => false,
    _ => true,
  };

  static bool _isBlank(int unit) =>
      unit == 0x20 ||
      unit == 0x09 ||
      unit == 0x0A ||
      unit == 0x0D ||
      unit == 0x0B ||
      unit == 0x0C ||
      unit == 0xA0 ||
      unit == 0x2028 ||
      unit == 0x2029;

  static MessagePreviewKind _kindOf(MediaItemKind kind) => switch (kind) {
    MediaItemKind.photo => MessagePreviewKind.photo,
    MediaItemKind.video => MessagePreviewKind.video,
    MediaItemKind.animation => MessagePreviewKind.gif,
    MediaItemKind.voice => MessagePreviewKind.voice,
    MediaItemKind.audio => MessagePreviewKind.music,
    MediaItemKind.round => MessagePreviewKind.roundVideo,
    _ => MessagePreviewKind.file,
  };

  // A song's picture is its cover, a content of its own; it does not play.
  static MessagePreviewThumb? _thumbOf(MediaItem item) => switch (item.audio) {
    AudioDetails$Track(:final cover?) => MessagePreviewThumb(
      cover,
      spoiler: item.spoiler,
    ),
    _ when item.kind == MediaItemKind.audio => null,
    _ => MessagePreviewThumb.of(
      item.descriptor,
      plays: item.kind.plays,
      spoiler: item.spoiler,
    ),
  };

  // A body of one document-keyed emoji the host calls a sticker or a GIF.
  static MessagePreview? _lone(
    RichText body,
    ContentDescriptor? Function(ContentKey key)? describe,
  ) {
    if (describe == null) return null;
    final only = EmojiOnlyText.of(body);
    if (only == null || only.items.length != 1) return null;
    final item = only.items.single;
    if (item.key case final ContentKey$Document key) {
      return switch (describe(key)) {
        // A sticker is named by its emoji, never drawn: the pack's emoji
        // first, the alt the sender wrote when that is one.
        ContentDescriptor(semanticKind: SemanticKind.sticker, :final emoji) =>
          MessagePreview(
            kind: MessagePreviewKind.sticker,
            emoji: switch ((emoji, item.alt.trim())) {
              (final emoji?, _) when emoji.isNotEmpty => emoji,
              (_, final alt) when alt.isNotEmpty && _isEmoji(alt) => alt,
              _ => null,
            },
          ),
        final ContentDescriptor descriptor
            when descriptor.semanticKind == SemanticKind.gif =>
          MessagePreview(
            kind: MessagePreviewKind.gif,
            thumbs: [MessagePreviewThumb.of(descriptor, plays: true)],
          ),
        _ => null,
      };
    }
    return null;
  }

  static bool _isEmoji(String text) =>
      EmojiOnlyText.of(RichText.plain(text)) != null;

  @override
  bool operator ==(Object other) =>
      other is MessagePreview &&
      other.kind == kind &&
      other.count == count &&
      other.text == text &&
      ValueEquality.lists(other.thumbs, thumbs) &&
      other.fileName == fileName &&
      other.emoji == emoji &&
      other.viewOnce == viewOnce &&
      other.staysFor == staysFor &&
      other.goesAt?.microsecondsSinceEpoch == goesAt?.microsecondsSinceEpoch &&
      other.spent == spent;

  @override
  int get hashCode => Object.hash(
    kind,
    count,
    text,
    Object.hashAll(thumbs),
    fileName,
    emoji,
    viewOnce,
    staysFor,
    goesAt?.microsecondsSinceEpoch,
    spent,
  );

  // The text is user content: it stays out of logs.
  @override
  String toString() =>
      'MessagePreview(${kind.name}${count > 1 ? ' × $count' : ''})';
}
