import 'package:chat_scroll_view_example/src/common/content/bundled_pack_source.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// One item of the [VideoStickerPack]: a video-coded file in the app bundle,
/// a WebM sticker, an MP4 clip or a GIF.
@immutable
final class VideoPackItem implements BundledItem {
  const VideoPackItem._(
    this.name,
    this.spokenName, {
    required this.extension,
    required this.kind,
    required this.byteSize,
    required int width,
    required int height,
  }) : _width = width,
       _height = height;

  /// The file's name, without its extension.
  final String name;

  /// The name read aloud for it.
  final String spokenName;

  /// The file's extension, without the dot: `webm`, `mp4` or `gif`.
  final String extension;

  /// What it is to the user: a sticker (WebM), or a gif (an MP4 clip or a GIF
  /// file, both "a short loop sent as a message").
  final SemanticKind kind;

  /// How long its file is.
  final int byteSize;

  final int _width;
  final int _height;

  /// Its content identity: a document key under the pack's own prefix, so its
  /// cache entry and recents slot never meet another pack's.
  @override
  ContentKey get key =>
      ContentKey.document('${VideoStickerPack._keyPrefix}$name');

  /// What the pipeline needs to make it. The decoder registered for
  /// [MediaForm.video] plays it; without one it keeps its placeholder.
  @override
  ContentDescriptor get descriptor => ContentDescriptor(
    key: key,
    semanticKind: kind,
    mediaForm: MediaForm.video,
    animated: true,
    size: ContentSize(_width, _height),
    byteSize: byteSize,
    mimeType: switch (extension) {
      'gif' => 'image/gif',
      final extension => 'video/$extension',
    },
    spokenName: spokenName,
    // A WebM sticker is the pack's; a clip or a GIF is sent outside any pack.
    pack: kind == SemanticKind.sticker ? VideoStickerPack.packId : null,
  );

  @override
  String get assetPath => 'assets/video_stickers/$name.$extension';
}

/// The demo's pack of video-coded content, generated for it with FFmpeg from
/// synthetic sources (`assets/video_stickers/README.md` holds the commands):
/// three VP9 WebM stickers with alpha, four silent H.264 MP4 clips and three
/// tiny GIFs, the clips and GIFs of four proportions.
///
/// It stands in for content a real server keeps: `BundledPacks` is what the
/// in-process one serves of it. Playing it
/// needs the native video library; without one the items keep their
/// placeholder.
abstract final class VideoStickerPack {
  /// The collection the pack is listed as.
  static const CollectionId id = CollectionId.set('demo_video');

  /// The pack's title.
  static const String title = 'Demo video stickers';

  /// The pack each WebM sticker names: the same text as [id].
  static const PackId packId = PackId('demo_video');

  /// The pack of the WebM stickers, as the host's pack source serves it. The
  /// clips and GIFs are not in it: they belong to no pack.
  static Pack get pack => Pack(
    id: packId,
    kind: PackKind.stickers,
    title: title,
    items: [for (final sticker in stickers) sticker.descriptor],
  );

  static const String _keyPrefix = 'demo-video:';

  /// The WebM stickers, 512 x 512 with alpha. Each has a file in
  /// `assets/video_stickers/`; the lists are kept by hand.
  static const List<VideoPackItem> stickers = [
    VideoPackItem._(
      'orbit',
      'an orbiting ball',
      extension: 'webm',
      byteSize: 43156,
      kind: SemanticKind.sticker,
      width: 512,
      height: 512,
    ),
    VideoPackItem._(
      'pulse',
      'a pulsing ring',
      extension: 'webm',
      byteSize: 116149,
      kind: SemanticKind.sticker,
      width: 512,
      height: 512,
    ),
    VideoPackItem._(
      'slide',
      'a sliding square',
      extension: 'webm',
      byteSize: 7541,
      kind: SemanticKind.sticker,
      width: 512,
      height: 512,
    ),
  ];

  /// The MP4 clips, silent: two 256 x 256, a 16:9 and a portrait one, of
  /// different proportions for a GIF grid to justify.
  static const List<VideoPackItem> clips = [
    VideoPackItem._(
      'gradient',
      'a drifting gradient',
      extension: 'mp4',
      byteSize: 6485,
      kind: SemanticKind.gif,
      width: 256,
      height: 256,
    ),
    VideoPackItem._(
      'spiral',
      'a turning spiral',
      extension: 'mp4',
      byteSize: 9495,
      kind: SemanticKind.gif,
      width: 256,
      height: 256,
    ),
    VideoPackItem._(
      'wave',
      'a rippling wave',
      extension: 'mp4',
      byteSize: 5677,
      kind: SemanticKind.gif,
      width: 320,
      height: 180,
    ),
    VideoPackItem._(
      'tunnel',
      'a tunnel of rings',
      extension: 'mp4',
      byteSize: 5329,
      kind: SemanticKind.gif,
      width: 180,
      height: 240,
    ),
  ];

  /// The GIFs, 128 x 128 and a wide one.
  static const List<VideoPackItem> gifs = [
    VideoPackItem._(
      'bars',
      'a test pattern',
      extension: 'gif',
      byteSize: 42616,
      kind: SemanticKind.gif,
      width: 128,
      height: 128,
    ),
    VideoPackItem._(
      'plasma',
      'a colour plasma',
      extension: 'gif',
      byteSize: 25990,
      kind: SemanticKind.gif,
      width: 128,
      height: 128,
    ),
    VideoPackItem._(
      'ticker',
      'a scrolling ticker',
      extension: 'gif',
      byteSize: 26922,
      kind: SemanticKind.gif,
      width: 192,
      height: 96,
    ),
  ];

  /// Every item, in the order the pack shows them.
  static const List<VideoPackItem> items = [...stickers, ...clips, ...gifs];

  static final Map<ContentKey, VideoPackItem> _byKey = {
    for (final item in items) item.key: item,
  };

  /// The item of [key], or null for content that is not the pack's.
  static VideoPackItem? of(ContentKey key) => _byKey[key];

  /// The descriptor of every item, for the host's asset pipeline.
  static Iterable<ContentDescriptor> get descriptors =>
      items.map((item) => item.descriptor);

  /// The collection the clips and GIFs are listed as by [gifSource].
  static const CollectionId gifsId = CollectionId.set('demo_gifs');

  /// The title of the GIF collection.
  static const String gifsTitle = 'Demo GIFs';

  /// A source that lists the whole pack as one collection, loaded from the
  /// start. The panel lists no demo pack: the pack is the showcase chat's.
  static CollectionSource source() =>
      BundledPackSource(id: id, title: title, items: items);

  /// A source that lists the WebM stickers as the pack, for a stickers grid.
  static CollectionSource stickerSource() =>
      BundledPackSource(id: id, title: title, items: stickers);

  /// A source that lists the clips and GIFs as a collection of their own,
  /// for a GIF grid.
  static CollectionSource gifSource() => BundledPackSource(
    id: gifsId,
    title: gifsTitle,
    items: [...clips, ...gifs],
  );
}
