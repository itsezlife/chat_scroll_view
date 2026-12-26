import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/account_library.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_stack_composition.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/account_packs.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/deferred_library_view.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_client.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_gif_source.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/held_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/installed_packs_source.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/joined_collection_source.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/known_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/library_content_source.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/library_files.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/shipped_packs_seed.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:content_assets/content_assets.dart' show ContentAssetScope;
import 'package:content_model/content_model.dart';
import 'package:emoji_data/emoji_data.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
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
/// The stickers page lists the local corpus, then the packs of the account's
/// server; the GIF page Giphy.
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

  /// The files of the account's server, kept in [bytes] and asked for through
  /// [known], which follows the server.
  static LibraryFiles files({
    required IBytesStore bytes,
    required KnownContent known,
    required TeardownStack teardowns,
  }) => teardowns.ownAsync(
    LibraryFiles(store: bytes, ask: known.file),
    (files) => files.close(),
    what: "the server's files",
    // The players read through it.
    afterDependents: true,
  );

  /// The emoji collections and their search over [catalog], those
  /// [glyphSupport] says the system draws. What the panel lists of the
  /// [recents] is `shown`, a view that catches up with the store when the
  /// panel opens and when search ends, not on every pick. [known] says what a
  /// recent custom emoji is; [loader] reads the shortcodes the pointer
  /// arrangement's tooltip shows.
  static EmojiParts emoji({
    required TeardownStack teardowns,
    required EmojiCatalog catalog,
    required KeywordSource keywords,
    required EmojiCatalogLoader loader,
    required RecentsStore recents,
    required PreferenceStore preferences,
    required GlyphSupport glyphSupport,
    required List<String> languages,
    required KnownContent known,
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
          resolver: known,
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
  /// The packs come from [server] through the copy the device keeps ([held]):
  /// this waits for the device alone, and `packs.load` asks the server. Every
  /// pack the server gives the account, and the local corpus, is installed
  /// once, on the first run that has it: [seed] remembers which. Any other
  /// pack shows Add in its sheet.
  ///
  /// [known] says what each key of the user's lists is; [firstGifs] makes what the GIF page lists before the saved
  /// GIFs.
  static Future<PanelSources> panel({
    required TeardownStack teardowns,
    required AccountLibrary server,
    required HeldContent held,
    required ContentLibrary library,
    required ShippedPacksSeed seed,
    required CorpusStickerPack corpus,
    required GiphyContent? giphy,
    required KnownContent known,
    required CollectionSource emojiSource,
    ValueListenable<bool>? reachable,
    CollectionSource Function()? firstGifs,
  }) async {
    final account = teardowns.own(
      AccountPacks(
        server: server,
        held: held,
        library: library,
        seed: seed,
        corpus: corpus,
        reachable: reachable,
      ),
      (packs) => packs.dispose(),
    );
    final packs = account.source;
    await account.open();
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
    // (as on CI) the account's packs follow the favourites and the
    // recents; a pack added from a sheet joins them.
    final recentStickers = teardowns.own(
      LibraryContentSource.stickers(
        recentStickers: libraryShown.recentStickers,
        favouriteStickers: libraryShown.favouriteStickers,
        describe: known.describe,
        changes: known.changes,
        ask: known.resolve,
      ),
      (source) => source.dispose(),
    );
    final installedStickers = teardowns.own(
      InstalledPacksSource(
        kind: PackKind.stickers,
        library: library,
        packs: packs,
        listing: (state: account.state, load: account.load),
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
        changes: known.changes,
        ask: known.resolve,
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
      packs: account,
      known: known,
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
      source: sources.packs.source,
      retryFailed: sources.packs.retryFailed,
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
    known: sources.known,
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
  AccountPacks packs,
  KnownContent known,
  CollectionSource emojiPageSource,
  CollectionSource emojiPacks,
  DeferredLibraryView libraryShown,
  CollectionSource stickerPageSource,
  CollectionSource gifPageSource,
  SearchSource? gifSearch,
  CollectionSource? gifSuggestions,
});
