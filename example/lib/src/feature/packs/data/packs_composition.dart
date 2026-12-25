import 'dart:async';

import 'package:chat_scroll_view_example/src/common/content/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/common/content/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/content/static_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/content/video_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_stack_composition.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/deferred_library_view.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_client.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_gif_source.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/installed_packs_source.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/joined_collection_source.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/known_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/library_content_source.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/shipped_packs_seed.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:content_assets/content_assets.dart' show ContentAssetScope;
import 'package:content_model/content_model.dart';
import 'package:emoji_data/emoji_data.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:l/l.dart';
import 'package:panel_pages/panel_pages.dart' show ContentPreviewController;
import 'package:panel_presentation/panel_presentation.dart'
    show DockWidthStore, KeyboardHeightStore;

/// What the panel lists: the emoji of the catalogue, the local sticker
/// corpus, Giphy, the packs by id, and the stickers and GIF pages over the
/// user's library.
///
/// The panel lists only real content: the stickers page the local corpus,
/// the GIF page Giphy. The bundled demo stickers and clips stay known to the
/// pipeline, for the showcase chat and the recents, but no page lists them.
abstract final class PacksComposition {
  /// The local corpus of Lottie stickers, found in the app bundle and in the
  /// pack folders of [directory], when the build names one;
  /// [CorpusStickerPack.none] when there is none.
  static Future<CorpusStickerPack> corpus({required String directory}) =>
      CorpusStickerPack.load(bundle: rootBundle, directory: directory);

  /// Giphy's content over [bytes], or null without an [apiKey] (the GIF page
  /// then lists the saved GIFs alone).
  ///
  /// [client] is the transport, closed by [teardowns] only if it is made
  /// here. Every request of the Giphy code, API and media, goes through the
  /// one client, which [wrap] may stand in front of. The returned bytes client is the one the store
  /// fetches files through.
  static ({GiphyContent giphy, HttpBytesClient bytesClient})? giphy({
    required String apiKey,
    required http.Client? client,
    required IBytesStore bytes,
    required TeardownStack teardowns,
    http.Client Function(http.Client live)? wrap,
  }) {
    if (apiKey.isEmpty) {
      l.i(
        'Giphy GIFs are off: no GIPHY_API_KEY was given '
        '(--dart-define=GIPHY_API_KEY=...); the GIF page lists the saved '
        'GIFs alone',
      );
      return null;
    }
    final live =
        client ??
        teardowns.ownAsync<http.Client>(
          http.Client(),
          (client) async => client.close(),
          what: 'Giphy\'s HTTP client',
        );
    final transport = wrap?.call(live) ?? live;
    // Stills and clips are fetched through mpx's fetch adapter over the
    // bytes store, whose HTTP client sends through the same transport. The
    // store sits under the transport, not over it: a file it holds is no
    // request, so a [wrap] that records the requests never sees it (such a
    // build turns the disk off, see AppConfig.diskCache). A file the store does not
    // hold downloads in parts, several in flight, at the default part size
    // and count; a store without files (memory, the web) fetches whole.
    final bytesClient = teardowns.ownAsync<HttpBytesClient>(
      HttpBytesClient(client: transport),
      (client) => client.close(),
      what: 'the bytes store\'s HTTP client',
      // A part still landing writes through it.
      afterDependents: true,
    );
    final giphy = GiphyContent(
      GiphyClient(apiKey: apiKey, client: transport),
      store: bytes,
      http: bytesClient,
      ranged: teardowns.ownAsync<RangedBytes>(
        RangedBytes(store: bytes, client: bytesClient),
        (ranged) => ranged.close(),
        what: 'the ranged downloads',
      ),
    );
    return (giphy: giphy, bytesClient: bytesClient);
  }

  /// The emoji collections and their search over [catalog], those
  /// [glyphSupport] says the system draws. What the panel lists of the
  /// [recents] is `shown`, a view that catches up with the store when the
  /// panel opens and when search ends, not on every pick. [loader] reads the
  /// shortcodes the pointer arrangement's tooltip shows.
  static EmojiParts emoji({
    required TeardownStack teardowns,
    required EmojiCatalog catalog,
    required KeywordSource keywords,
    required EmojiCatalogLoader loader,
    required RecentsStore recents,
    required PreferenceStore preferences,
    required GlyphSupport glyphSupport,
    required List<String> languages,
  }) {
    final shown = teardowns.own(
      DeferredRecentsStore(recents),
      (view) => view.dispose(),
    );
    // One for each surface that searches: a source answers one at a time.
    EmojiSearchSource search() => teardowns.own(
      EmojiSearchSource(
        catalog: catalog,
        keywords: keywords,
        languages: languages,
        recents: shown,
        preferences: preferences,
        glyphSupport: glyphSupport,
        shortcodes: loader.shortcodes,
      ),
      (source) => source.dispose(),
    );
    return (
      shown: shown,
      source: teardowns.own(
        EmojiCollectionSource(
          catalog: catalog,
          recents: shown,
          preferences: preferences,
          glyphSupport: glyphSupport,
          keywords: keywords,
          shortcodes: loader.shortcodes,
          // The recents hold the pack's emoji too, picked on the same page.
          resolver: BundledPacks.resolver(),
          languages: languages,
        ),
        (source) => source.dispose(),
      ),
      search: search(),
      reactionSearch: search(),
    );
  }

  /// The pack source and the panel's stickers and GIF pages over [library],
  /// and the emoji page's packs after [emojiSource]'s categories.
  ///
  /// The packs the panel listed before there was a library (the corpus, the
  /// animated emoji) are installed once, on the first run that ships each,
  /// and so are the bundled demo sticker packs (an install from before them
  /// gets them on its next run): [seed] remembers which. A pack not shipped
  /// this way shows Add in its sheet. Every installed pack is looked up now,
  /// so the panel's first open finds them loaded.
  ///
  /// [known] says what each key of the user's lists is; [firstGifs] makes what the GIF page lists before the saved
  /// GIFs.
  static Future<PanelSources> panel({
    required TeardownStack teardowns,
    required ContentLibrary library,
    required ShippedPacksSeed seed,
    required CorpusStickerPack corpus,
    required GiphyContent? giphy,
    required KnownContent known,
    required CollectionSource emojiSource,
    CollectionSource Function()? firstGifs,
  }) async {
    // A pack by the id a sticker's or custom emoji's descriptor names: the
    // bundled packs and the corpus, all in memory, so the fetch never fails
    // and the source's memory tier holds them once found.
    final packs = teardowns.own(
      CachingPackSource(
        (id) async => BundledPacks.packOf(id) ?? corpus.packOf(id),
      ),
      (source) => source.dispose(),
    );
    await seed.install(library, [
      for (final pack in corpus.packs)
        (id: pack.packId, kind: PackKind.stickers),
      for (final id in [
        LottieStickerPack.packId,
        StaticStickerPack.packId,
        VideoStickerPack.packId,
      ])
        (id: id, kind: PackKind.stickers),
      (id: AnimatedEmojiPack.packId, kind: PackKind.emoji),
    ]);
    await Future.wait([
      for (final kind in PackKind.values)
        for (final id in library.installedPacks(kind).value) packs.lookup(id),
    ]);
    // The emoji page: the catalogue, then the installed packs of custom
    // emoji after its categories, in the library's order.
    final installedEmoji = teardowns.own(
      InstalledPacksSource(
        kind: PackKind.emoji,
        library: library,
        packs: packs,
      ),
      (source) => source.dispose(),
    );
    final emojiPageSource = teardowns.own(
      JoinedCollectionSource([emojiSource, installedEmoji]),
      (source) => source.dispose(),
    );
    // The library as the panel lists it: caught up when the panel opens, as
    // the emoji recents are.
    final libraryShown = teardowns.own(
      DeferredLibraryView(library),
      (view) => view.dispose(),
    );
    // The stickers page: the favourite stickers and the recent ones, then
    // the installed sticker packs in the library's order. Without a corpus
    // (as on CI) the bundled demo packs follow the favourites and the
    // recents; a pack added from a sheet joins them.
    final recentStickers = teardowns.own(
      LibraryContentSource.stickers(
        recentStickers: libraryShown.recentStickers,
        favouriteStickers: libraryShown.favouriteStickers,
        describe: known.describe,
      ),
      (source) => source.dispose(),
    );
    final installedStickers = teardowns.own(
      InstalledPacksSource(
        kind: PackKind.stickers,
        library: library,
        packs: packs,
      ),
      (source) => source.dispose(),
    );
    final stickerPageSource = teardowns.own(
      JoinedCollectionSource([recentStickers, installedStickers]),
      (source) => source.dispose(),
    );
    // The GIF page: the saved GIFs as its recents, then Giphy's trending
    // when there is a key. Offline, trending fails and the page shows its
    // failure line with a retry; without a key the saved GIFs are all it
    // lists. No bundled clip is listed beneath either.
    final recentGifs = teardowns.own(
      LibraryContentSource.gifs(
        savedGifs: libraryShown.savedGifs,
        describe: known.describe,
      ),
      (source) => source.dispose(),
    );
    final giphyTrending = switch (giphy) {
      final giphy? => teardowns.own(
        GiphyGifSource(client: giphy.client, content: giphy),
        (source) => source.dispose(),
      ),
      null => null,
    };
    final gifSearch = switch (giphy) {
      final giphy? => teardowns.own(
        GiphyGifSearch(client: giphy.client, content: giphy),
        (search) => search.dispose(),
      ),
      null => null,
    };
    final first = switch (firstGifs) {
      final make? => teardowns.own(make(), (source) => source.dispose()),
      null => null,
    };
    final gifPageSource = teardowns.own(
      JoinedCollectionSource([?first, recentGifs, ?giphyTrending]),
      (source) => source.dispose(),
    );
    return (
      packs: packs,
      describe: known.describe,
      emojiPageSource: emojiPageSource,
      emojiPacks: installedEmoji,
      libraryShown: libraryShown,
      stickerPageSource: stickerPageSource,
      gifPageSource: gifPageSource,
      gifSearch: gifSearch,
      gifSuggestions: giphyTrending,
    );
  }

  /// What the panel lists, of what [emoji] and [panel] made ([sources]) over
  /// the user's stores: one value, shared by every chat.
  static PanelContent content({
    required EmojiCatalog catalog,
    required EmojiParts emoji,
    required PanelSources sources,
    required GiphyContent? giphy,
    required ContentPreviewController previews,
    required RecentsStore recents,
    required ContentLibrary library,
    required PreferenceStore preferences,
    required KeyboardHeightStore keyboardHeights,
    required DockWidthStore dockWidths,
    required ContentAssetScope assets,
    required MediaDecoders media,
    required GlyphSupportParts glyphs,
    required MediaTrace trace,
  }) => PanelContent(
    emoji: EmojiPanelContent(
      collections: sources.emojiPageSource,
      search: emoji.search,
      emoji: emoji.source,
      catalog: catalog,
      preferences: preferences,
      assets: assets,
      previews: previews,
      scrolling: media.scrolling,
      memoryPressure: media.memoryPressure,
      glyphCache: glyphs.cache,
      glyphArtVersion: glyphs.artVersion,
      glyphBakeObserver: glyphs.bakeObserver,
    ),
    media: MediaPanelContent(
      giphy: giphy,
      gifs: sources.gifPageSource,
      gifSearch: sources.gifSearch,
      gifSuggestions: sources.gifSuggestions,
      stickers: sources.stickerPageSource,
      assets: assets,
      previews: previews,
      trace: trace,
    ),
    packs: PackContent(
      source: sources.packs,
      library: library,
      libraryShown: sources.libraryShown,
      assets: assets,
      previews: previews,
    ),
    reactions: ReactionPickerContent(
      packs: sources.emojiPacks,
      search: emoji.reactionSearch,
    ),
    recents: recents,
    recentsShown: emoji.shown,
    describe: sources.describe,
    keyboardHeights: keyboardHeights,
    dockWidths: dockWidths,
  );
}

/// What [PacksComposition.emoji] makes: the recents as the panel shows them,
/// the emoji collections and their search.
typedef EmojiParts = ({
  DeferredRecentsStore shown,
  EmojiCollectionSource source,
  EmojiSearchSource search,
  EmojiSearchSource reactionSearch,
});

/// What [PacksComposition.panel] makes for the panel's pages.
typedef PanelSources = ({
  PackSource packs,
  DescribeContent describe,
  CollectionSource emojiPageSource,
  CollectionSource emojiPacks,
  DeferredLibraryView libraryShown,
  CollectionSource stickerPageSource,
  CollectionSource gifPageSource,
  SearchSource? gifSearch,
  CollectionSource? gifSuggestions,
});
