import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart'
    show
        EmojiOnly,
        EmojiOnlyText,
        LinkPreviewWire,
        MediaCountdown,
        MediaItem,
        MessageReactions,
        UserId;
import 'package:content_model/markdown.dart' show RichTextMarkdown;
import 'package:meta/meta.dart';

/// Base type for messages rendered in a [ChatScrollView].
///
/// Sealed so callers can pattern-match on [ChatMessage$User] vs
/// [ChatMessage$System] without a catch-all. Implements [IChatMessage] for the
/// scroll engine's id / timestamp contract.
@immutable
sealed class ChatMessage implements IChatMessage {
  /// Shared fields for every message leaf — [id], [sender], and timestamps.
  const ChatMessage._({
    required this.id,
    required this.sender,
    required this.updatedAt,
    required this.createdAt,
  });

  /// See [ChatMessage$System].
  factory ChatMessage.system({
    required int id,
    required String sender,
    required DateTime createdAt,
    required DateTime updatedAt,
    required String content,
  }) = ChatMessage$System;

  /// See [ChatMessage$User].
  factory ChatMessage.user({
    required int id,
    required String sender,
    required DateTime createdAt,
    required DateTime updatedAt,
    required String content,
    UserId? senderId,
    bool hasMedia,
    bool isProtected,
    List<MediaItem> media,
    Map<String, Object?> payload,
  }) = ChatMessage$User;

  @override
  final int id;

  @override
  final String sender;

  @override
  final DateTime createdAt;

  @override
  final DateTime updatedAt;
}

/// A system-authored message — service notifications, join/leave notices,
/// channel events. `sealed`-pattern leaf of [ChatMessage].
///
/// Parses [content] into [body] at construction so markdown work stays off the
/// widget mount / recycle path.
class ChatMessage$System extends ChatMessage {
  /// Creates a system-authored row and parses [content] into [body] once.
  ChatMessage$System({
    required super.id,
    required super.sender,
    required super.createdAt,
    required super.updatedAt,
    required String content,
  }) : body = Markdown.fromString(content),
       super._();

  /// Pre-parsed markdown AST for paint and selection registration.
  final Markdown body;

  /// Original markdown source (same as [Markdown.markdown]).
  String get content => body.markdown;
}

/// A user-authored message. `sealed`-pattern leaf of [ChatMessage].
///
/// Parses [content] into [body] at construction so markdown work stays off the
/// widget mount / recycle path, and classifies it as emoji-only
/// ([emojiOnly]) in the same place for the same reason: the viewport never
/// re-detects (`ChatEmojiBody`).
class ChatMessage$User extends ChatMessage {
  /// Creates a user-authored row and parses [content] into [body] once.
  ChatMessage$User({
    required super.id,
    required super.sender,
    required super.createdAt,
    required super.updatedAt,
    required String content,
    this.senderId,
    bool hasMedia = false,
    this.isProtected = false,
    List<MediaItem> media = const [],
    Map<String, Object?> payload = const {},
    this.reactions,
    this.contentOpened = false,
    this.contentOpenedAt,
  }) : body = Markdown.fromString(content),
       emojiOnly = _emojiOnlyOf(content),
       media = List.unmodifiable(media),
       payload = Map.unmodifiable(payload),
       hasMedia = hasMedia || _carriesMedia(media, payload),
       super._();

  /// Already-parsed [body] — host cache, isolate batch, or future entities bridge.
  ChatMessage$User.preParsed({
    required super.id,
    required super.sender,
    required super.createdAt,
    required super.updatedAt,
    required this.body,
    this.senderId,
    bool hasMedia = false,
    this.isProtected = false,
    List<MediaItem> media = const [],
    Map<String, Object?> payload = const {},
    this.reactions,
    this.contentOpened = false,
    this.contentOpenedAt,
  }) : emojiOnly = _emojiOnlyOf(body.markdown),
       media = List.unmodifiable(media),
       payload = Map.unmodifiable(payload),
       hasMedia = hasMedia || _carriesMedia(media, payload),
       super._();

  /// Who wrote the message, as its server knows them; null where the server
  /// does not say (an imported message, a row the device kept before ids).
  ///
  /// A copy of a message carries it on: whether the message is the user's
  /// own ([ChatMessageExtension.isFrom]) is read from it alone.
  final UserId? senderId;

  /// Pre-parsed markdown AST for paint and selection registration.
  final Markdown body;

  /// The emoji of [content] when it is nothing but emoji (`EmojiOnlyText.of`),
  /// else null. Only half of the host's decision to show the emoji-only body:
  /// [hasMedia] and the chat's settings are the rest (`LargeEmojiPolicy`).
  final EmojiOnly? emojiOnly;

  /// Whether the message carries media, a link preview included: a media
  /// message is never shown as the emoji-only body. True whenever [media]
  /// has items or [payload] has a link preview.
  final bool hasMedia;

  /// The message's media items, in order: photos, videos, GIFs and files,
  /// their `MediaItemId`s issued by the host, unique in the chat.
  final List<MediaItem> media;

  /// The message's wire fields beside its body, as a received message
  /// carries them: `linkPreview` and `invertMedia` in `LinkPreviewWire`'s
  /// form. Read with `ChatReceivedLinkPreview.read` and [invertMedia].
  final Map<String, Object?> payload;

  /// The message's reactions as the server last answered them, the user's
  /// own among them; null for none. A choice the server has not confirmed is
  /// not in it: the chat shows `OutboxChat.reactionsAt`.
  final MessageReactions? reactions;

  /// Whether the message's voice or round video was opened: a received one by
  /// the user on any of their devices, the user's own by someone it was sent
  /// to.
  final bool contentOpened;

  /// When it was, by the server's clock; null while it was not, or when
  /// nobody said. What stays some seconds goes that long after this.
  final DateTime? contentOpenedAt;

  /// The time the message's media still has, once it was opened: null before
  /// that, and for media that goes at once or never.
  MediaCountdown? get countdown {
    if (!contentOpened) return null;
    for (final item in media) {
      if (MediaCountdown.of(item.lifetime, openedAt: contentOpenedAt)
          case final countdown?) {
        return countdown;
      }
    }
    return null;
  }

  /// Whether the message's media goes once it is opened and is gone [now].
  bool isGoneAt(DateTime now) =>
      contentOpened &&
      media.any((item) => item.lifetime.isLimited) &&
      (countdown?.isOverAt(now) ?? true);

  /// Whether the message puts its media above its text (and its link
  /// preview card above the text): the payload's `invertMedia`.
  bool get invertMedia =>
      LinkPreviewWire.readInvertMedia(payload, scrollId: '$id');

  /// Whether the message itself is protected: it may not be copied,
  /// forwarded or saved, whatever the chat allows (the chat capabilities'
  /// `protection.forMessage` adds it to the chat's).
  final bool isProtected;

  /// Original markdown source (same as [Markdown.markdown]).
  String get content => body.markdown;

  /// A copy with the given parts replaced; [content] is parsed again only
  /// when it is another text.
  ChatMessage$User copyWith({
    DateTime? createdAt,
    DateTime? updatedAt,
    String? content,
    List<MediaItem>? media,
  }) => _copy(
    createdAt: createdAt,
    updatedAt: updatedAt,
    content: content,
    media: media,
    reactions: reactions,
  );

  /// A copy whose server's reactions are [reactions], none when null.
  ChatMessage$User withReactions(MessageReactions? reactions) =>
      _copy(reactions: reactions);

  /// A copy whose content was opened [at] a time; nothing closes it again,
  /// and the first time counts.
  ChatMessage$User withContentOpened({DateTime? at}) => contentOpened
      ? this
      : _copy(reactions: reactions, contentOpened: true, contentOpenedAt: at);

  ChatMessage$User _copy({
    required MessageReactions? reactions,
    bool? contentOpened,
    DateTime? contentOpenedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? content,
    List<MediaItem>? media,
  }) => ChatMessage$User.preParsed(
    id: id,
    sender: sender,
    senderId: senderId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    body: switch (content) {
      final content? when content != this.content => Markdown.fromString(
        content,
      ),
      _ => body,
    },
    hasMedia: media == null && hasMedia,
    isProtected: isProtected,
    media: media ?? this.media,
    payload: payload,
    reactions: reactions,
    contentOpened: contentOpened ?? this.contentOpened,
    contentOpenedAt: contentOpenedAt ?? this.contentOpenedAt,
  );

  static bool _carriesMedia(
    List<MediaItem> media,
    Map<String, Object?> payload,
  ) => media.isNotEmpty || payload.containsKey(LinkPreviewWire.linkPreviewKey);

  // A body that is emoji-only starts with whitespace, an emoji (non-ASCII, or
  // a keycap's digit, `#` or `*`) or the `!` of a custom emoji's image: the
  // rest (almost every message) is turned down before it is decoded.
  static EmojiOnly? _emojiOnlyOf(String content) {
    for (final unit in content.codeUnits) {
      final blank = unit == 0x20 || unit == 0x09 || unit == 0x0A;
      if (blank) continue;
      final possible =
          unit >= 0x80 ||
          unit == 0x21 ||
          unit == 0x23 ||
          unit == 0x2A ||
          (unit >= 0x30 && unit <= 0x39);
      return possible
          ? EmojiOnlyText.of(RichTextMarkdown.decode(content))
          : null;
    }
    return null;
  }
}

/// Extension methods for [IChatMessage].
extension ChatMessageExtension on IChatMessage {
  /// The content of the message.
  String? get text => switch (this) {
    ChatMessage$User(:final content) => content,
    ChatMessage$System(:final content) => content,
    _ => null,
  };

  /// Who wrote the message ([ChatMessage$User.senderId]); null for nobody
  /// known.
  UserId? get senderId => switch (this) {
    ChatMessage$User(:final senderId) => senderId,
    _ => null,
  };

  /// Whether the message is the own message of [user], the account's
  /// signed-in one: the one answer its row's side, the follow of the tail and
  /// the unread count share. Never for a message of nobody known, nor before
  /// the user is.
  bool isFrom(UserId? user) => user != null && senderId == user;

  /// The emoji of the message when its text is nothing but emoji, else null.
  EmojiOnly? get emojiOnly => switch (this) {
    ChatMessage$User(:final emojiOnly) => emojiOnly,
    _ => null,
  };

  /// Whether the message carries media (a link preview included).
  bool get hasMedia => switch (this) {
    ChatMessage$User(:final hasMedia) => hasMedia,
    _ => false,
  };

  /// Whether the message itself is protected ([ChatMessage$User.isProtected]).
  bool get isProtected => switch (this) {
    ChatMessage$User(:final isProtected) => isProtected,
    _ => false,
  };

  /// Whether what the message has goes once it was opened.
  bool get selfDestructs => media.any((item) => item.lifetime.isLimited);

  /// Whether nothing of the message may leave the chat: it is protected, or
  /// goes once it was opened.
  bool get staysInChat => isProtected || selfDestructs;

  /// The message's media items ([ChatMessage$User.media]); none for any other
  /// message.
  List<MediaItem> get media => switch (this) {
    ChatMessage$User(:final media) => media,
    _ => const [],
  };

  /// Pre-parsed markdown body when this is a [ChatMessage] leaf; otherwise null.
  Markdown? get markdownBody => switch (this) {
    ChatMessage$User(:final body) => body,
    ChatMessage$System(:final body) => body,
    _ => null,
  };
}
