import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_pack_source.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/packed_path.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// One sticker of the [LottieStickerPack]: a Lottie file in the app bundle.
@immutable
final class LottieSticker implements BundledItem {
  const LottieSticker._(this.name, this.spokenName, this.outline);

  /// The file's name, without its extension.
  final String name;

  /// The name read aloud for it.
  final String spokenName;

  /// Its outline, packed as the wire sends it (`PackedPath`): what a
  /// surface draws before the animation is there.
  final List<int> outline;

  /// Its content identity: a document key under the pack's own prefix, so its
  /// cache entry and recents slot never meet another pack's.
  @override
  ContentKey get key =>
      ContentKey.document('${LottieStickerPack._keyPrefix}$name');

  /// What the pipeline needs to make it. The decoder registered for
  /// [MediaForm.vectorAnimation] draws it; without one it keeps its
  /// placeholder.
  @override
  ContentDescriptor get descriptor => ContentDescriptor(
    key: key,
    semanticKind: SemanticKind.sticker,
    mediaForm: MediaForm.vectorAnimation,
    animated: true,
    size: const ContentSize(
      LottieStickerPack._pixelSize,
      LottieStickerPack._pixelSize,
    ),
    spokenName: spokenName,
    pack: LottieStickerPack.packId,
    preview: PackedPath.outlineOf(outline),
    emoji: LottieStickerPack._emojis[name],
  );

  @override
  String get assetPath => 'assets/lottie_stickers/$name.json';
}

/// The demo's pack of Lottie stickers, authored for it: shape layers with
/// solid fills and position, scale and rotation keyframes, 512 x 512 at 60 fps
/// over 120 frames (`assets/lottie_stickers/`).
///
/// It stands in for content a real host fetches from its backend, as
/// `AnimatedEmojiPack` does: [source] publishes the pack as a collection,
/// [descriptors] are what the host tells its asset pipeline, and `BundledPacks`
/// describes the pack's keys found bare (in the recents) and reads
/// [LottieSticker.assetPath] from the bundle.
abstract final class LottieStickerPack {
  /// The collection the pack is listed as.
  static const CollectionId id = CollectionId.set('demo_lottie');

  /// The pack's title.
  static const String title = 'Demo Lottie stickers';

  /// The pack each sticker names: the same text as [id], so the pack's
  /// listing is the collection the pack is listed as.
  static const PackId packId = PackId('demo_lottie');

  /// The pack, as the host's pack source serves it.
  static Pack get pack => Pack(
    id: packId,
    kind: PackKind.stickers,
    title: title,
    items: descriptors.toList(),
  );

  static const String _keyPrefix = 'demo-lottie:';

  static const int _pixelSize = 512;

  // The emoji each sticker stands for, as a pack lists one per sticker: what
  // a chat list row names a sent one by, and the alt text it is sent with.
  static const Map<String, String> _emojis = {
    'bounce': '⚽',
    'dots': '💬',
    'heart': '❤️',
    'star': '⭐',
  };

  /// The stickers, in the order the pack shows them. Each has a file in
  /// `assets/lottie_stickers/`; the two are kept by hand. The outlines stand
  /// in for what a backend sends with each sticker: its silhouette in the
  /// wire's packed form.
  static const List<LottieSticker> stickers = [
    LottieSticker._('bounce', 'bouncing ball', [
      25,
      250,
      138,
      250,
      194,
      33,
      253,
      138,
      250,
      168,
      250,
      145,
      247,
      168,
      250,
      153,
      250,
      194,
      40,
      250,
      161,
      253,
      161,
      253,
      168,
      250,
      153,
      250,
      168,
      250,
      194,
      17,
      247,
      168,
      250,
      138,
      250,
      161,
      253,
      138,
      250,
      153,
      250,
      194,
      10,
      250,
      145,
      247,
      145,
      247,
      138,
      250,
      153,
      250,
      138,
      250,
    ]),
    LottieSticker._('star', 'turning star', [
      25,
      250,
      190,
      203,
      30,
      253,
      147,
      253,
      203,
      45,
      250,
      148,
      251,
      203,
      34,
      246,
      158,
      244,
      203,
      37,
      253,
      172,
      246,
      203,
      25,
      250,
      164,
      246,
      203,
      13,
      247,
      172,
      246,
      203,
      17,
      244,
      158,
      244,
      203,
      56,
      148,
      251,
      203,
      20,
      247,
      147,
      253,
    ]),
    LottieSticker._('heart', 'beating heart', [
      25,
      250,
      172,
      244,
      194,
      25,
      250,
      172,
      244,
      134,
      248,
      160,
      252,
      134,
      248,
      147,
      246,
      194,
      6,
      248,
      140,
      252,
      139,
      246,
      136,
      244,
      145,
      250,
      136,
      244,
      194,
      21,
      250,
      136,
      244,
      152,
      244,
      138,
      248,
      153,
      250,
      140,
      252,
      194,
      27,
      246,
      138,
      248,
      157,
      250,
      136,
      244,
      161,
      250,
      136,
      244,
      194,
      40,
      244,
      136,
      244,
      172,
      252,
      140,
      252,
      172,
      252,
      147,
      246,
      194,
      44,
      252,
      160,
      252,
      153,
      250,
      172,
      244,
      153,
      250,
      172,
      244,
    ]),
    LottieSticker._('dots', 'hopping dots', [
      11,
      246,
      148,
      244,
      194,
      14,
      247,
      148,
      244,
      144,
      252,
      150,
      249,
      144,
      252,
      153,
      250,
      194,
      16,
      252,
      156,
      251,
      142,
      247,
      159,
      246,
      139,
      246,
      159,
      246,
      194,
      8,
      245,
      159,
      246,
      184,
      156,
      251,
      184,
      153,
      250,
      194,
      56,
      150,
      249,
      136,
      245,
      148,
      244,
      139,
      246,
      148,
      244,
      204,
      25,
      250,
      148,
      244,
      194,
      28,
      251,
      148,
      244,
      159,
      246,
      150,
      249,
      159,
      246,
      153,
      250,
      194,
      31,
      246,
      156,
      251,
      156,
      251,
      159,
      246,
      153,
      250,
      159,
      246,
      194,
      22,
      249,
      159,
      246,
      148,
      244,
      156,
      251,
      148,
      244,
      153,
      250,
      194,
      20,
      244,
      150,
      249,
      150,
      249,
      148,
      244,
      153,
      250,
      148,
      244,
      204,
      40,
      244,
      148,
      244,
      194,
      43,
      245,
      148,
      244,
      173,
      250,
      150,
      249,
      173,
      250,
      153,
      250,
      194,
      45,
      250,
      156,
      251,
      171,
      245,
      159,
      246,
      168,
      244,
      159,
      246,
      194,
      36,
      253,
      159,
      246,
      162,
      248,
      156,
      251,
      162,
      248,
      153,
      250,
      194,
      34,
      248,
      150,
      249,
      164,
      253,
      148,
      244,
      168,
      244,
      148,
      244,
    ]),
  ];

  static final Map<ContentKey, LottieSticker> _byKey = {
    for (final sticker in stickers) sticker.key: sticker,
  };

  /// The sticker of [key], or null for content that is not the pack's.
  static LottieSticker? of(ContentKey key) => _byKey[key];

  /// The descriptor of every sticker, for the host's asset pipeline.
  static Iterable<ContentDescriptor> get descriptors =>
      stickers.map((sticker) => sticker.descriptor);

  /// A source that lists the pack, loaded from the start: everything it holds
  /// is in the bundle, so there is nothing to wait for.
  static CollectionSource source() =>
      BundledPackSource(id: id, title: title, items: stickers);
}
