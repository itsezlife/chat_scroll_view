import 'package:chat_scroll_view_example/src/common/content/bundled_pack_source.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// One emoji of the [AnimatedEmojiPack]: an animated WebP in the app bundle.
@immutable
final class AnimatedEmoji implements BundledItem {
  const AnimatedEmoji._(this.code, this.name, this.byteSize);

  /// The code points, as Noto names its files: lower-case hex joined by `_`.
  final String code;

  /// The name read aloud for it.
  final String name;

  /// How long its file is.
  final int byteSize;

  /// The unicode sequence it animates: what it is as plain text.
  String get sequence => String.fromCharCodes([
    for (final point in code.split('_')) int.parse(point, radix: 16),
  ]);

  /// Its content identity. A document key, not the unicode one: the animated
  /// emoji is other content than the glyph it stands for, and the two must
  /// never share a cache entry or a recents slot.
  @override
  ContentKey get key =>
      ContentKey.document('${AnimatedEmojiPack._keyPrefix}$code');

  @override
  ContentDescriptor get descriptor => ContentDescriptor(
    key: key,
    semanticKind: SemanticKind.customEmoji,
    mediaForm: MediaForm.animatedImage,
    animated: true,
    size: const ContentSize(
      AnimatedEmojiPack._pixelSize,
      AnimatedEmojiPack._pixelSize,
    ),
    byteSize: byteSize,
    spokenName: name,
    emoji: sequence,
    pack: AnimatedEmojiPack.packId,
  );

  @override
  String get assetPath => 'assets/animated_emoji/$code.webp';
}

/// The demo's one pack of animated emoji: Google's Noto Animated Emoji,
/// bundled as 96 px animated WebP (`tool/fetch_noto_animated_emoji.py` makes
/// the files; the credit CC BY 4.0 asks for is in their `LICENSE.md`).
///
/// It stands in for content a real server keeps: `BundledPacks` is what the
/// in-process one serves of it.
abstract final class AnimatedEmojiPack {
  /// The collection the pack is listed as.
  static const CollectionId id = CollectionId.set('noto_animated_emoji');

  /// The pack's title, as its publisher names it.
  static const String title = 'Noto Animated Emoji';

  /// The pack each emoji names: the same text as [id].
  static const PackId packId = PackId('noto_animated_emoji');

  /// The pack, a pack of custom emoji, as the host's pack source serves it.
  static Pack get pack => Pack(
    id: packId,
    kind: PackKind.emoji,
    title: title,
    items: descriptors.toList(),
  );

  static const String _keyPrefix = 'noto-animated:';

  static const int _pixelSize = 96;

  /// The emoji, in the order the pack shows them. Each has a file the fetch
  /// script writes; the two lists are kept by hand.
  static const List<AnimatedEmoji> emoji = [
    AnimatedEmoji._('1f600', 'smile', 121128),
    AnimatedEmoji._('1f604', 'grin', 187260),
    AnimatedEmoji._('1f602', 'joy', 182288),
    AnimatedEmoji._('1f923', 'rolling on the floor laughing', 93890),
    AnimatedEmoji._('1f60a', 'blush', 190212),
    AnimatedEmoji._('1f607', 'innocent', 280472),
    AnimatedEmoji._('1f643', 'upside-down face', 83660),
    AnimatedEmoji._('1f609', 'wink', 147150),
    AnimatedEmoji._('1f60d', 'heart eyes', 143530),
    AnimatedEmoji._('1f970', 'smiling face with hearts', 153860),
    AnimatedEmoji._('1f618', 'kissing heart', 141166),
    AnimatedEmoji._('1f61c', 'winking tongue', 101874),
    AnimatedEmoji._('1f92a', 'zany face', 144090),
    AnimatedEmoji._('1f60e', 'sunglasses', 176286),
    AnimatedEmoji._('1f913', 'nerd face', 205950),
    AnimatedEmoji._('1f973', 'partying face', 178512),
    AnimatedEmoji._('1f929', 'star-struck', 180824),
    AnimatedEmoji._('1f914', 'thinking face', 169574),
    AnimatedEmoji._('1f644', 'rolling eyes', 157442),
    AnimatedEmoji._('1f62c', 'grimacing', 70724),
    AnimatedEmoji._('1f631', 'screaming', 136066),
    AnimatedEmoji._('1f62d', 'loudly crying', 178000),
    AnimatedEmoji._('1f621', 'rage', 216050),
    AnimatedEmoji._('1f92f', 'mind blown', 224222),
    AnimatedEmoji._('1f971', 'yawn', 195342),
    AnimatedEmoji._('1f44d', 'thumbs up', 58730),
    AnimatedEmoji._('1f64f', 'folded hands', 75886),
    AnimatedEmoji._('1f525', 'fire', 74942),
    AnimatedEmoji._('2728', 'sparkles', 101028),
    AnimatedEmoji._('1f389', 'party popper', 132854),
    AnimatedEmoji._('2764_fe0f', 'red heart', 114392),
    AnimatedEmoji._('1f680', 'rocket', 71316),
  ];

  static final Map<ContentKey, AnimatedEmoji> _byKey = {
    for (final item in emoji) item.key: item,
  };

  /// The emoji of [key], or null for content that is not the pack's.
  static AnimatedEmoji? of(ContentKey key) => _byKey[key];

  // Without the variation selector: a message typed on a keyboard that omits
  // it ("\u2764") and one that adds it ("\u2764\uFE0F") are the same emoji.
  static final Map<String, ContentKey> _stickerBySequence = {
    for (final item in emoji) _withoutSelector(item.sequence): item.key,
  };

  static String _withoutSelector(String sequence) =>
      sequence.replaceAll('\uFE0F', '');

  /// The animated document a lone unicode emoji [key] is shown as (the host's
  /// `unicode` to `document` map for `ChatEmojiBody.sticker`), or null when the
  /// pack has none for it, and for content that is not a unicode emoji.
  static ContentKey? stickerFor(ContentKey key) => switch (key) {
    ContentKey$Unicode(:final sequence) =>
      _stickerBySequence[_withoutSelector(sequence)],
    _ => null,
  };

  /// The descriptor of every emoji, for the host's asset pipeline.
  static Iterable<ContentDescriptor> get descriptors =>
      emoji.map((item) => item.descriptor);

  /// A source that lists the pack, loaded from the start: everything it holds
  /// is in the bundle, so there is nothing to wait for.
  static CollectionSource source() =>
      BundledPackSource(id: id, title: title, items: emoji);
}
