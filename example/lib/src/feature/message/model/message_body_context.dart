import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatEmojiEmbedFactory,
        ChatMediaItem,
        ChatMediaKind,
        ChatMediaOverlayBuilder,
        ChatMediaSizePolicy,
        ChatStickerPlayback;
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_document.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/document_embed.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_reactions_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/reference_media_sizes.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/sticker_play_memory.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart'
    show BuildContext, LayoutBuilder, SizedBox, Widget;
import 'package:mpx_core/mpx_core.dart';

/// What a message body needs from the chat screen besides the message: the
/// seams that connect the two bodies of the viewport (`ChatMarkdownBody`,
/// `ChatEmojiBody`) to the host's asset cache and decisions.
///
/// One per chat screen, created with it (ADR 029: per-chat controllers), and
/// kept for its life. The embed seams are stable instances because a body
/// disposes and re-makes every embed when handed a different one.
final class MessageBodyContext {
  /// Connects the bodies to [assets] and weighs [policy] for each message.
  ///
  /// [documents] answers what the row of a document a message names by id
  /// shows, null for an id nobody knows; where they come later than the
  /// messages, [documentsVersion] changes with them, and the bodies make
  /// their embeds again. [documentPreviews] is the policy of
  /// SVG previews on those rows, null for none.
  ///
  /// [stickerFor] is the host's `unicode` to `document` map for a lone emoji.
  /// [plays] is the memory of what already
  /// played on this screen. [playbackFor] is the host's choice of how the
  /// sticker of an emoji plays, from the kind of asset and the user's
  /// animation settings; by default a unicode emoji plays once and rests on
  /// the first frame, and a custom emoji loops.
  ///
  /// [describe] says what the host knows of a document: a GIF is clear
  /// until its preview or thumbnail, as in the panel's grid, a sticker or
  /// custom emoji waits behind a quiet rounded square. Without it every
  /// document is the latter.
  ///
  /// [downloadContext] is the class of the chat
  /// (`ChatDeliveryKind.downloadContext`):
  /// every embed attaches with it, so the auto-download policy weighs the
  /// chat's media by the conversation it is in. [stages] is how every embed
  /// draws an outline preview (`ContentEmbed.stages`): the screen's loading
  /// style, which the screen feeds again when it changes.
  ///
  /// [held] is the hold on the chat's playback (a popup panel over it): every
  /// embed the bodies make, inline or emoji-only, follows it
  /// (`ContentEmbed.held`), so the chat shows its frames and keeps them.
  ///
  /// It also says which lone document is a sticker or a GIF of its own
  /// ([mediaOf]), drawn at the size [mediaSizes] gives it: the running
  /// platform's sizes by default.
  ///
  /// [media] is how a message with media or a link preview is drawn; without
  /// it such a message shows its text alone.
  ///
  /// [described] tells that `describe` knows more than it did: a document it
  /// had no answer for may be a sticker now.
  ///
  /// [reactions] is what the messages' reactions are drawn and pressed with.
  ///
  /// [trace] is told what the chat embeds. [plainText], where given, shows
  /// the bodies as the plain text of their markdown while it is on.
  MessageBodyContext({
    required ContentAssetScope assets,
    required this.policy,
    required ChatDocument? Function(String id) documents,
    required ContentKey? Function(ContentKey key) stickerFor,
    ValueListenable<Object?>? documentsVersion,
    StickerPlayMemory? plays,
    this.playbackFor = ChatStickerPlayback.defaultFor,
    DescribeContent? describe,
    Listenable? described,
    ValueListenable<bool>? held,
    ChatMediaSizePolicy? mediaSizes,
    AutoDownloadContext? downloadContext,
    ValueListenable<MediaStageStyle>? stages,
    SvgDocumentPreview? documentPreviews = const SvgDocumentPreview(),
    ValueListenable<DocumentRowStyle>? documentStyle,
    this.media,
    this.plainText,
    this.reactions = const MessageReactionsBinding(),
    MediaTrace trace = MediaTrace.none,
  }) : embedResolvers = _$EmbedResolvers(
         documentsVersion,
         () => trace.chatResolver(
           DocumentEmbedResolver(
             scope: assets,
             documents: documents,
             previews: documentPreviews,
             style: documentStyle,
             stages: stages,
             otherwise: ContentEmbedResolver(
               scope: assets,
               held: held,
               downloadContext: downloadContext,
               stages: stages,
             ),
           ),
         ),
       ),
       embedFactory = ((content, preset) {
         trace.chatContent(content);
         return ContentEmbed(
           scope: assets,
           content: content,
           preset: preset,
           held: held,
           downloadContext: downloadContext,
           stages: stages,
           // A document here is a sticker, a custom emoji drawn large or a GIF.
           // A GIF takes the scope's clear default, then its preview and
           // thumbnail; the scope's circle is the stand-in of a glyph.
           placeholder: switch (content) {
             ContentKey$Document()
                 when describe?.call(content)?.semanticKind ==
                     SemanticKind.gif =>
               null,
             ContentKey$Document() => const SoftPlaceholder(),
             _ => null,
           },
         );
       }),
       plays = plays ?? StickerPlayMemory(),
       mediaSizes = mediaSizes ?? ReferenceMediaSizes.forPlatform(),
       _stickerFor = stickerFor,
       _describe = describe,
       changes = Listenable.merge([policy, described]);

  /// What lies over the art of a lone GIF: the status control (cancel and an
  /// arc while it downloads, download while it waits for a tap or failed,
  /// gone once it shows) and the "GIF" badge, read from its embed. A sticker
  /// has none: it always downloads and needs no label.
  final ChatMediaOverlayBuilder mediaOverlay = _mediaOverlay;

  static Widget? _mediaOverlay(
    BuildContext context,
    ChatMediaItem media,
    InlineEmbed embed,
  ) => switch ((media.kind, embed)) {
    // The badge takes its narrow forms by the width of the art.
    (ChatMediaKind.gif, final ContentEmbed embed) => LayoutBuilder(
      builder: (context, constraints) => AssetStatusOverlay(
        binding: embed.binding,
        badge: true,
        width: constraints.maxWidth,
        child: const SizedBox.expand(),
      ),
    ),
    _ => null,
  };

  /// Turns the image spans of a markdown body (`![alt](document:id)`) into
  /// embeds on the cache. A target that is not content (a link, a mention)
  /// is not its to resolve. The one of now ([embedResolvers]).
  InlineEmbedResolver get embedResolver => embedResolvers.value;

  /// [embedResolver], another one once the documents changed: a body disposes
  /// and re-makes its embeds when handed a different one.
  final ValueListenable<InlineEmbedResolver> embedResolvers;

  /// Makes the embed of an emoji-only body's item. It is not an
  /// [InlineEmbedResolver]: the emoji-only body sizes by count with presets
  /// of its own, which a resolver given only text metrics cannot carry.
  final ChatEmojiEmbedFactory embedFactory;

  /// The chat's media seams: the message media policy, the link preview
  /// lookups and where a tap on media goes; null draws no media.
  final MessageMediaBinding? media;

  /// The chat's reaction seams.
  final MessageReactionsBinding reactions;

  /// Whether the bodies show as plain text, live; null never does.
  final ValueListenable<bool>? plainText;

  /// The host's decision for each message, live: the user's setting changes
  /// it while the screen is open.
  final ValueListenable<LargeEmojiPolicy> policy;

  /// What an emoji-only body is drawn again for: the [policy], and more
  /// being known of the content it holds.
  final Listenable changes;

  /// Which stickers this screen already played.
  final StickerPlayMemory plays;

  /// How large a lone sticker or GIF is drawn.
  final ChatMediaSizePolicy mediaSizes;

  final ContentKey? Function(ContentKey key) _stickerFor;

  final DescribeContent? _describe;

  /// How the sticker of the lone emoji [emoji] plays.
  final ChatStickerPlayback Function(ContentKey emoji) playbackFor;

  /// The document a lone emoji of [emojiOnly] is shown as, or null for the
  /// text layout: the pack's animation for a unicode emoji it has, the custom
  /// emoji's own document, nothing for more than one emoji.
  ContentKey? stickerOf(EmojiOnly emojiOnly) {
    if (emojiOnly.items.length != 1) return null;
    return switch (emojiOnly.items.single.key) {
      final ContentKey$Unicode key => _stickerFor(key),
      final ContentKey$Document key => key,
      _ => null,
    };
  }

  /// The sticker or GIF [emojiOnly] is, when it is one document the host
  /// describes as either; null for an emoji (unicode or custom), more than
  /// one item, or a document the host does not know, which the emoji-only
  /// policy sizes.
  ChatMediaItem? mediaOf(EmojiOnly emojiOnly) => switch (emojiOnly.items) {
    [EmojiOnlyItem(key: final ContentKey$Document key)] => switch (_describe
        ?.call(key)) {
      ContentDescriptor(semanticKind: SemanticKind.sticker, :final size) =>
        ChatMediaItem(kind: ChatMediaKind.sticker, source: size),
      ContentDescriptor(semanticKind: SemanticKind.gif, :final size) =>
        ChatMediaItem(kind: ChatMediaKind.gif, source: size),
      _ => null,
    },
    _ => null,
  };
}

/// A resolver for each version of the documents, made as it is first read. It
/// holds no listener of its own, so it needs no freeing.
final class _$EmbedResolvers implements ValueListenable<InlineEmbedResolver> {
  _$EmbedResolvers(this._version, this._make);

  final ValueListenable<Object?>? _version;
  final InlineEmbedResolver Function() _make;
  late Object? _madeFor = _version?.value;
  late InlineEmbedResolver _made = _make();

  @override
  InlineEmbedResolver get value {
    final version = _version?.value;
    if (!identical(version, _madeFor)) {
      _madeFor = version;
      _made = _make();
    }
    return _made;
  }

  @override
  void addListener(VoidCallback listener) => _version?.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _version?.removeListener(listener);
}
