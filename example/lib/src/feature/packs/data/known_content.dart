import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/created_stickers.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/kept_edits.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundle_fetcher.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_content.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/services.dart' show AssetBundle;
import 'package:mpx_core/mpx_core.dart' show ContentFetcher;

/// What the app knows of a piece of content by its key, one answer for every
/// reader (the pipeline, the panel's recents, the message rules, the chat
/// list's previews): the bundled packs, the bundled files beside them
/// ([add]), the corpus, the clips the GIF provider listed this session and
/// the stickers the user made.
final class KnownContent {
  /// The bundled packs, [corpus] and [giphy], with [items] beside them and
  /// the stickers of [kept].
  KnownContent({
    CorpusStickerPack corpus = CorpusStickerPack.none,
    GiphyContent? giphy,
    Iterable<BundledItem> items = const [],
    KeptEdits? kept,
  }) : _corpus = corpus,
       _giphy = giphy,
       _kept = kept {
    add(items);
  }

  final CorpusStickerPack _corpus;
  final GiphyContent? _giphy;
  final KeptEdits? _kept;
  final Map<ContentKey, BundledItem> _$added = {};

  /// Knows [items], files of the app bundle that are in no pack, from now on.
  void add(Iterable<BundledItem> items) {
    for (final item in items) {
      _$added[item.key] = item;
    }
  }

  /// The bundled file of [key]; null for content that is not in the bundle.
  BundledItem? itemOf(ContentKey key) => BundledPacks.of(key) ?? _$added[key];

  /// What [key] is; a [DescribeContent].
  ContentDescriptor? describe(ContentKey key) =>
      itemOf(key)?.descriptor ??
      _corpus.of(key)?.descriptor ??
      _giphy?.descriptorOf(key) ??
      switch (_kept) {
        final kept? => CreatedStickers.describe(kept.value, key),
        null => null,
      };

  /// Everything known without asking anyone, for the asset pipeline.
  Iterable<ContentDescriptor> get descriptors => [
    ...BundledPacks.descriptors,
    for (final item in _$added.values) item.descriptor,
    ..._corpus.descriptors,
    ...?_kept?.value.stickers.map(CreatedStickers.descriptorOf),
  ];

  /// Reads each item's file from its own place, the bundled ones from
  /// [bundle].
  ContentFetcher fetcher(AssetBundle bundle) {
    final bundled = _corpus.fetcher(
      otherwise: BundleFetcher(bundle, pathOf: (key) => itemOf(key)?.assetPath),
    );
    return _giphy?.fetcher(otherwise: bundled) ?? bundled;
  }
}
