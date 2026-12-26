import 'package:chat_scroll_view_example/src/backend/fake/account_session.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/common/content/video_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// What one media item of a [SeedMediaMessage] is: a descriptor, the kind
/// the host gives it, and whether it hides under a spoiler.
typedef SeedMediaPart = ({
  ContentDescriptor descriptor,
  MediaItemKind? kind,
  bool spoiler,
});

/// A recording a [SeedMediaMessage] is sent with, and how long it can be
/// heard.
typedef SeedSoundPart = ({BundledSound sound, MediaLifetime lifetime});

/// A media message of the demo chat, before the chat gives it an id: its
/// caption, its items, its link preview and where its media sits.
@immutable
final class SeedMediaMessage {
  /// A message of [parts] and [sounds] under [body], with [linkPreview] and
  /// [invertMedia].
  const SeedMediaMessage({
    this.body = '',
    this.parts = const [],
    this.sounds = const [],
    this.linkPreview,
    this.invertMedia = false,
  });

  /// The caption, or the text a link preview is of: markdown as the wire
  /// carries it.
  final String body;

  /// The items, in order.
  final List<SeedMediaPart> parts;

  /// The voices, music and round videos, after the [parts].
  final List<SeedSoundPart> sounds;

  /// The link preview the sender attached: options and, when the sender had
  /// it, the page.
  final MessageLinkPreview? linkPreview;

  /// Whether the caption (or the card) sits above the media (the text).
  final bool invertMedia;

  /// The message with [id] from [sender] at [time].
  ///
  /// The demo issues each item's `MediaItemId` from the message id and the
  /// item's place (`<id>.<n>`), unique in the chat as the ids are; a link
  /// preview's media takes `MediaItemId.linkPreviewOf` in the layout.
  ChatMessage$User toMessage({
    required int id,
    required String sender,
    required DateTime time,
  }) {
    final payload = <String, Object?>{};
    LinkPreviewWire.write(
      payload,
      linkPreview: linkPreview,
      invertMedia: invertMedia,
    );
    return ChatMessage$User(
      id: id,
      sender: sender,
      senderId: AccountSession$Fake.idOf(sender),
      createdAt: time,
      updatedAt: time,
      // Receive fallback — once, when the message model is made (ADR 017).
      content: ChatBodyMarkdown.received(body),
      media: [
        for (final (index, part) in parts.indexed)
          MediaItem(
            id: MediaItemId('$id.$index'),
            descriptor: part.descriptor,
            kind: part.kind,
            spoiler: part.spoiler,
          ),
        for (final (index, part) in sounds.indexed)
          MediaItem(
            id: MediaItemId('$id.${parts.length + index}'),
            descriptor: part.sound.descriptor,
            kind: part.sound.kind,
            audio: part.sound.audio,
            lifetime: part.lifetime,
          ),
      ],
      payload: payload,
    );
  }
}

/// The media messages the demo chat ends with: a photo, a video, a GIF,
/// albums of two to ten, a mixed list, file stacks with and without
/// thumbnails, spoilers, captions above and below, and link previews small,
/// large, above the text and looked up by the receiver. Then voices, music and
/// round videos.
abstract final class SeedMediaMessages {
  static SeedMediaPart _photo(BundledPhoto photo, {bool spoiler = false}) =>
      (descriptor: photo.descriptor, kind: null, spoiler: spoiler);

  // A photo sent as a file: a row with its picture as the thumbnail.
  static SeedMediaPart _photoFile(BundledPhoto photo) =>
      (descriptor: photo.descriptor, kind: MediaItemKind.file, spoiler: false);

  // A clip of the video pack sent as a video: it plays inline, muted.
  static SeedMediaPart _video(VideoPackItem clip, {bool spoiler = false}) => (
    descriptor: clip.descriptor.copyWith(
      fileName: '${clip.name}.mp4',
      mimeType: 'video/mp4',
      duration: const Duration(seconds: 2),
      byteSize: _byteSizes[clip.name],
    ),
    kind: MediaItemKind.video,
    spoiler: spoiler,
  );

  // A GIF of the video pack.
  static SeedMediaPart _gif(VideoPackItem gif) => (
    descriptor: gif.descriptor.copyWith(
      fileName: '${gif.name}.gif',
      mimeType: 'image/gif',
      byteSize: _byteSizes[gif.name],
    ),
    kind: MediaItemKind.animation,
    spoiler: false,
  );

  // A bundled document as a file row.
  static SeedMediaPart _document(String id) {
    final document = BundledDocuments.all.singleWhere((d) => d.id == id);
    return (
      descriptor: document.descriptor.copyWith(
        fileName: document.name,
        mimeType: document.mimeType,
        byteSize: document.byteSize,
      ),
      kind: MediaItemKind.file,
      spoiler: false,
    );
  }

  // Recordings that stay.
  static SeedMediaMessage _sound(BundledSound sound, {String body = ''}) =>
      SeedMediaMessage(
        body: body,
        sounds: [(sound: sound, lifetime: MediaLifetime.none)],
      );

  // The bundled files' sizes, as a backend would say them.
  static const Map<String, int> _byteSizes = {
    'gradient': 6485,
    'wave': 5677,
    'tunnel': 5329,
    'bars': 42616,
  };

  static final _gradient = VideoStickerPack.clips.firstWhere(
    (clip) => clip.name == 'gradient',
  );
  static final _wave = VideoStickerPack.clips.firstWhere(
    (clip) => clip.name == 'wave',
  );
  static final _tunnel = VideoStickerPack.clips.firstWhere(
    (clip) => clip.name == 'tunnel',
  );
  static final _bars = VideoStickerPack.gifs.firstWhere(
    (gif) => gif.name == 'bars',
  );

  static final _dartPage = LinkPreview(
    url: Uri.parse('https://dart.dev/overview'),
    displayUrl: 'dart.dev',
    type: 'article',
    siteName: 'Dart',
    title: 'Dart overview',
    description: const RichText.plain(
      'A client-optimized language for fast apps on any platform.',
    ),
    photo: BundledPhotos.pebble.descriptor,
  );

  static final _flutterPage = LinkPreview(
    url: Uri.parse('https://flutter.dev/showcase'),
    displayUrl: 'flutter.dev',
    type: 'website',
    siteName: 'Flutter',
    title: 'Showcase',
    description: const RichText.plain(
      'Apps built with Flutter, on mobile, web and desktop.',
    ),
    photo: BundledPhotos.harbour.descriptor,
    hasLargeMedia: true,
  );

  /// The messages, in the order the chat shows them.
  static final List<SeedMediaMessage> all = List.unmodifiable([
    SeedMediaMessage(parts: [_photo(BundledPhotos.harbour)]),
    SeedMediaMessage(
      body: 'The tower at noon, caption below.',
      parts: [_photo(BundledPhotos.tower)],
    ),
    SeedMediaMessage(
      body: 'Caption above the picture.',
      parts: [_photo(BundledPhotos.skyline)],
      invertMedia: true,
    ),
    SeedMediaMessage(parts: [_video(_gradient)]),
    SeedMediaMessage(parts: [_gif(_bars)]),
    SeedMediaMessage(
      parts: [_photo(BundledPhotos.cliff), _photo(BundledPhotos.meadow)],
    ),
    SeedMediaMessage(
      body: 'Three of them, one a video.',
      parts: [
        _photo(BundledPhotos.dunes),
        _video(_wave),
        _photo(BundledPhotos.lagoon),
      ],
    ),
    SeedMediaMessage(
      parts: [
        _photo(BundledPhotos.harbour),
        _photo(BundledPhotos.cliff),
        _photo(BundledPhotos.meadow),
        _photo(BundledPhotos.skyline),
      ],
    ),
    SeedMediaMessage(
      body: 'Ten at once.',
      parts: [
        for (final photo in BundledPhotos.all) _photo(photo),
        _video(_tunnel),
        _video(_gradient),
      ],
    ),
    SeedMediaMessage(
      body: 'Two pictures and the notes that go with them.',
      parts: [
        _photo(BundledPhotos.dunes),
        _photo(BundledPhotos.lagoon),
        _document('notes'),
      ],
    ),
    SeedMediaMessage(
      parts: [
        _document('notes'),
        _document('diagram'),
        _photoFile(BundledPhotos.meadow),
      ],
    ),
    SeedMediaMessage(
      body: 'The notes, as a file.',
      parts: [_document('notes')],
    ),
    SeedMediaMessage(
      body: 'Tap to reveal.',
      parts: [_photo(BundledPhotos.lagoon, spoiler: true)],
    ),
    SeedMediaMessage(
      parts: [
        _photo(BundledPhotos.meadow),
        _photo(BundledPhotos.dunes, spoiler: true),
        _video(_wave, spoiler: true),
      ],
    ),
    SeedMediaMessage(
      body: 'Read https://dart.dev/overview',
      linkPreview: MessageLinkPreview(
        options: LinkPreviewOptions(url: _dartPage.url),
        page: _dartPage,
      ),
    ),
    SeedMediaMessage(
      body: 'See https://flutter.dev/showcase',
      linkPreview: MessageLinkPreview(
        options: LinkPreviewOptions(
          url: _flutterPage.url,
          media: LinkPreviewMedia.large,
        ),
        page: _flutterPage,
      ),
    ),
    SeedMediaMessage(
      body: 'The card above the text: https://dart.dev/overview',
      linkPreview: MessageLinkPreview(
        options: LinkPreviewOptions(url: _dartPage.url),
        page: _dartPage,
      ),
      invertMedia: true,
    ),
    // The sender's options without a page: the receiver looks it up.
    SeedMediaMessage(
      body: 'Looked up here: https://pub.dev',
      linkPreview: MessageLinkPreview(
        options: LinkPreviewOptions(url: Uri.parse('https://pub.dev')),
      ),
    ),
    _sound(BundledSounds.hello),
    _sound(BundledSounds.answer),
    _sound(BundledSounds.plan),
    _sound(BundledSounds.sunrise),
    _sound(BundledSounds.tide),
    _sound(BundledSounds.morning),
    _sound(BundledSounds.evening, body: 'And one for the evening.'),
    const SeedMediaMessage(
      sounds: [(sound: BundledSounds.hello, lifetime: MediaLifetime.once)],
    ),
  ]);
}
