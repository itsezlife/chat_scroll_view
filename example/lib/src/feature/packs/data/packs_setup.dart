import 'dart:async';

import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/frame_counter_pack.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_net.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/created_stickers.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/kept_edits.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/deferred_library_view.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_client.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_gif_source.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/installed_packs_source.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/joined_collection_source.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/library_content_source.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/shipped_packs_seed.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/static_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/video_sticker_pack.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:l/l.dart';

/// What the panel lists beyond the emoji catalogue: the local sticker
/// corpus, Giphy, the packs by id, and the stickers and GIF pages over the
/// user's library.
///
/// The panel lists only real content: the stickers page the local corpus,
/// the GIF page Giphy. The bundled demo stickers and clips stay known to the
/// pipeline, for the showcase chat and the recents, but no page lists them.
abstract final class PacksSetup {
  /// The local corpus of Lottie stickers, found in the app bundle and in the
  /// `CHAT_CORPUS_DIR` directory the build was given;
  /// [CorpusStickerPack.none] when there is none.
  static Future<CorpusStickerPack> corpus() => CorpusStickerPack.load(
    bundle: rootBundle,
    directory: CorpusStickerPack.directoryDefine,
  );

  /// Giphy's content over [bytes], or null without an [apiKey] (the GIF page
  /// then lists the saved GIFs alone).
  ///
  /// [client] is the transport, closed by [teardowns] only if it is made
  /// here. The scroll lab records and replays Giphy's answers with its
  /// pointer tape: every request of the Giphy code, API and media, goes
  /// through the one client. The returned bytes client is the one the store
  /// fetches files through.
  static ({GiphyContent giphy, HttpBytesClient bytesClient})? giphy({
    required String apiKey,
    required http.Client? client,
    required IBytesStore bytes,
    required TeardownStack teardowns,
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
    final labNet = DemoConfig.scrollLab ? LabNet.instance : null;
    final transport = labNet == null ? live : LabNetClient(live, labNet);
    // Stills and clips are fetched through mpx's fetch adapter over the
    // bytes store, whose HTTP client sends through the same transport. The
    // store sits under the transport, not over it: a file it holds is no
    // request, so the lab's tape neither records nor replays it (lab builds
    // turn the disk off, see DemoConfig.diskCache). A file the store does not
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

  /// The pack source and the panel's stickers and GIF pages over [library],
  /// and the emoji page's packs after [emojiSource]'s categories.
  ///
  /// The packs the panel listed before there was a library (the corpus, the
  /// animated emoji) are installed once, on the first run that ships each,
  /// and so are the bundled demo sticker packs (an install from before them
  /// gets them on its next run): [seed] remembers which. A pack not shipped
  /// this way shows Add in its sheet. Every installed pack is looked up now,
  /// so the panel's first open finds them loaded.
  static Future<PanelSources> panel({
    required TeardownStack teardowns,
    required ContentLibrary library,
    required ShippedPacksSeed seed,
    required CorpusStickerPack corpus,
    required GiphyContent? giphy,
    required KeptEdits kept,
    required CollectionSource emojiSource,
  }) async {
    // What a key is, for the recents: the bundled packs, the corpus, the
    // stickers the user made and the Giphy clips this session listed.
    ContentDescriptor? describe(ContentKey key) =>
        BundledPacks.describe(key) ??
        corpus.of(key)?.descriptor ??
        CreatedStickers.describe(kept.value, key) ??
        giphy?.descriptorOf(key);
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
        describe: describe,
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
    // lists. No bundled clip is listed beneath either; a build with
    // FRAME_COUNTER_GIFS lists the frame counter clips first, to read a
    // recording by.
    final recentGifs = teardowns.own(
      LibraryContentSource.gifs(
        savedGifs: libraryShown.savedGifs,
        describe: describe,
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
    final frameCounters = DemoConfig.frameCounterGifs
        ? teardowns.own(FrameCounterPack.source(), (source) => source.dispose())
        : null;
    final gifPageSource = teardowns.own(
      JoinedCollectionSource([?frameCounters, recentGifs, ?giphyTrending]),
      (source) => source.dispose(),
    );
    return (
      packs: packs,
      describe: describe,
      emojiPageSource: emojiPageSource,
      libraryShown: libraryShown,
      stickerPageSource: stickerPageSource,
      gifPageSource: gifPageSource,
      gifSearch: gifSearch,
      gifSuggestions: giphyTrending,
    );
  }
}

/// What [PacksSetup.panel] makes for the panel's pages.
typedef PanelSources = ({
  PackSource packs,
  DescribeContent describe,
  CollectionSource emojiPageSource,
  DeferredLibraryView libraryShown,
  CollectionSource stickerPageSource,
  CollectionSource gifPageSource,
  SearchSource? gifSearch,
  CollectionSource? gifSuggestions,
});
