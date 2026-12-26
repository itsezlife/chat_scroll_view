import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/static_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/video_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:content_model/content_model.dart';

/// The packs whose files the app bundles, as what the in-process server
/// starts with: a pack added here is served, described and searched.
abstract final class BundledPacks {
  /// The packs, in the order an account is given them.
  static final List<Pack> packs = [
    LottieStickerPack.pack,
    StaticStickerPack.pack,
    VideoStickerPack.pack,
    AnimatedEmojiPack.pack,
  ];

  /// Every piece of content, the clips and GIFs of no pack among it.
  static const List<BundledItem> items = [
    ...AnimatedEmojiPack.emoji,
    ...LottieStickerPack.stickers,
    ...StaticStickerPack.stickers,
    ...VideoStickerPack.items,
  ];

  /// What each of [items] is.
  static Iterable<ContentDescriptor> get descriptors =>
      items.map((item) => item.descriptor);

  /// The item of [key] in any pack, or null for content of none.
  static BundledItem? of(ContentKey key) =>
      AnimatedEmojiPack.of(key) ??
      LottieStickerPack.of(key) ??
      StaticStickerPack.of(key) ??
      VideoStickerPack.of(key);

  /// The descriptor of the item of [key] in any pack, or null: a
  /// [DescribeContent] over the bundled packs alone.
  static ContentDescriptor? describe(ContentKey key) => of(key)?.descriptor;

  /// The pack [id], or null for an id
  /// that is no bundled pack. Each item's descriptor names the pack it is in.
  static Pack? packOf(PackId id) => _packs[id];

  static final Map<PackId, Pack> _packs = {
    for (final pack in packs) pack.id: pack,
  };
}
