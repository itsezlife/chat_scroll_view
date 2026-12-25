import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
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
/// ([add]), the corpus and the clips the GIF provider listed this session.
final class KnownContent {
  /// The bundled packs, [corpus] and [giphy], with [items] beside them.
  KnownContent({
    CorpusStickerPack corpus = CorpusStickerPack.none,
    GiphyContent? giphy,
    Iterable<BundledItem> items = const [],
  }) : _corpus = corpus,
       _giphy = giphy {
    add(items);
  }

  final CorpusStickerPack _corpus;
  final GiphyContent? _giphy;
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
      _giphy?.descriptorOf(key);

  /// Everything known without asking anyone, for the asset pipeline.
  Iterable<ContentDescriptor> get descriptors => [
    ...BundledPacks.descriptors,
    for (final item in _$added.values) item.descriptor,
    ..._corpus.descriptors,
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
