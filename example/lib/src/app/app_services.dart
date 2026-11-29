import 'dart:async';

import 'package:attach_sheet/attach_sheet.dart' show AttachMediaPreparation;
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/app/environment_specific/cache_directory.dart'
    as environment_specific;
import 'package:chat_scroll_view_example/src/app/environment_specific/library_players.dart';
import 'package:chat_scroll_view_example/src/app/lottie_playback.dart';
import 'package:chat_scroll_view_example/src/app/notification_prompt.dart';
import 'package:chat_scroll_view_example/src/app/scrolling_surfaces.dart';
import 'package:chat_scroll_view_example/src/app/system_reduced_motion.dart';
import 'package:chat_scroll_view_example/src/app/video_playback.dart';
import 'package:chat_scroll_view_example/src/common/capture_media.dart';
import 'package:chat_scroll_view_example/src/common/constant/demo_config.dart';
import 'package:chat_scroll_view_example/src/common/emoji_glyph_cache.dart';
import 'package:chat_scroll_view_example/src/common/emoji_glyph_probe.dart';
import 'package:chat_scroll_view_example/src/common/lab_media_trace.dart';
import 'package:chat_scroll_view_example/src/common/lab_net.dart';
import 'package:chat_scroll_view_example/src/common/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/chat_center_band_store.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/chat_draft_store.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/corpus_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/deferred_library_view.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/frame_counter_pack.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/giphy_client.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/giphy_content.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/giphy_gif_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/installed_packs_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/joined_collection_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/large_emoji_setting.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/library_content_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/sent_documents.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/shipped_packs_seed.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/static_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/video_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/features/chat/input/chat_attach.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_local_id_store.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_media.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_transfers.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_upload_transport.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/outbox_debug_actions.dart';
import 'package:chat_scroll_view_example/src/features/chat/save/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/features/chat/save/save_debug_actions.dart';
import 'package:chat_scroll_view_example/src/features/chat/wallpaper/demo_wallpaper.dart';
import 'package:chat_scroll_view_example/src/features/logs/data/diagnostics_journal.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:emoji_data/emoji_data.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:glyph_atlas/glyph_atlas.dart';
import 'package:http/http.dart' as http;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:kv_shared_preferences/kv_shared_preferences.dart';
import 'package:l/l.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx_capture/mpx_capture.dart' show CaptureCache;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_player/mpx_player.dart' show PlayerPool;
import 'package:mpx_svg/mpx_svg.dart';
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:panel_catalog/panel_catalog.dart' show PanelCatalogViewport;
import 'package:panel_pages/panel_pages.dart';
import 'package:panel_presentation/panel_presentation.dart';
import 'package:rich_clipboard/rich_clipboard.dart';
import 'package:vector_graphics/vector_graphics.dart' show BytesLoader;

/// The app's long-lived services: the composition root of the demo host.
///
/// [create] builds them once, in dependency order, and [dispose] frees what
/// [create] made, in the reverse order. Nothing here is a service locator:
/// every consumer is handed what it needs by constructor, and the per-chat
/// controllers (`ChatInputSet`) take this object as their one argument.
///
/// ## Order
///
/// 1. the [KeyValueStore] adapter (`kv_shared_preferences`);
/// 2. the stores, which arrive loaded: [recents] (the emoji's), the content
///    [library] (recent and favourite stickers, saved GIFs, packs; ADR 044),
///    [preferences], [keyboardHeights], [dockWidths], [centerBands], [drafts]
///    and [largeEmoji];
/// 3. the asset cache [assets] with its pause policies ([activity]: the app's
///    focus and visibility, the [lowPower] switch, the system's reduced-motion
///    setting and the overlays over the chat) and memory pressure, and
///    behind the glyph path an `AssetPipeline` for the bundled packs: one
///    bundle fetcher, an `ImageCodecDecoder` for the animated emoji's WebP
///    and, when the platform can run one, the Lottie decoder for the
///    stickers and, likewise, the video decoder for the WebM, MP4 and GIF
///    packs. The pipeline is told every descriptor of the packs up front,
///    so it needs no content resolver. The order inside this step is the
///    playback clock (made here so the Lottie frame scheduler can follow it
///    before the scope exists; the scope then does not own it), memory
///    pressure, the Lottie playback (probed by starting its render engine; a
///    platform without the library, or a failed probe, registers nothing and
///    logs once), the video playback (probed and skipped the same way), the
///    pipeline, the scope;
/// 4. the data sources: [catalog], [keywords], [emojiSource], [emojiSearch],
///    under the [glyphProbe] that hides what the system cannot draw, the
///    animated emoji pack, and [emojiPageSource], which lists that pack after
///    the catalogue's categories, and the [stickerPageSource] and
///    [gifPageSource] of the two dedicated pages, over the favourite and
///    recent stickers and the saved GIFs ([libraryShown], a view of the
///    library that catches up when the panel opens), and the [packs] source
///    over the bundled packs and the corpus.
///    The panel lists only real content: the stickers page the local corpus,
///    the GIF page Giphy. The bundled demo stickers and clips stay known to
///    the pipeline, for the showcase chat and the recents, but no page lists
///    them;
/// 5. the [clipboard]: the `rich_clipboard` adapter every copy and paste
///    goes through, so text keeps its entities (ADR 032);
/// 6. the [outbox] of every chat's outgoing messages, over the transfer
///    engine ([transfers], opened in step 3 before the asset cache, whose
///    status controls show its uploads), its sender registered at once;
/// 7. the [saver]: the one media saver every save goes through, over the
///    engine's tracked transfers, so content not downloaded yet downloads
///    first; reported as wired (`saverWired`) once it read its access.
///
/// ## Ownership
///
/// What the caller hands in (the key-value store, the glyph cache, the asset
/// loader) stays the caller's: it is used, never closed or cleared here.
/// Everything [create] makes is disposed by [dispose], the Lottie playback
/// after the scope and the pipeline that use its decoder, then the video
/// playback the same way, and the clock after them. Per-chat objects are
/// the chat screen's, and a disposed [ChatInputSet] leaves all of this
/// usable.
final class AppServices {
  AppServices._({
    required _DeviceLibrary deviceLibrary,
    required this.clipboard,
    required this.keyValueStore,
    required this.recents,
    required this.recentsShown,
    required this.library,
    required this.libraryShown,
    required this.packs,
    required this.preferences,
    required this.keyboardHeights,
    required this.dockWidths,
    required this.centerBands,
    required this.drafts,
    required this.largeEmoji,
    required this.memoryPressure,
    required this.assets,
    required this.activity,
    required this.lowPower,
    required this.catalog,
    required this.keywords,
    required this.emojiSource,
    required this.emojiSearch,
    required this.emojiPageSource,
    required this.stickerPageSource,
    required this.gifPageSource,
    required this.gifSearch,
    required this.gifSuggestions,
    required this.giphy,
    required this.corpus,
    required this.describe,
    required this.scrolling,
    required this.journal,
    required DiagnosticsJournal? ownedJournal,
    required List<CollectionSource> pageParts,
    required PlaybackClock clock,
    required LottiePlayback? lottiePlayback,
    required VideoPlayback? videoPlayback,
    required this.glyphProbe,
    required this.glyphArtVersion,
    required this.glyphBakeObserver,
    required this.glyphCache,
    required WidgetsPlaybackLifecycleSource lifecycleSource,
    required ValueNotifier<bool> reducedMotion,
    required PacedGlyphProbePass? webProbePass,
    required Future<bool> Function() glyphFontsSettled,
    required ValueNotifier<bool> glyphFontsReady,
    required AssetPipeline pipeline,
    required NetworkAutoDownloadPolicy autoDownload,
    required AutoDownloadPolicy downloads,
    required this.sentDocuments,
    required IDeviceSignals? ownedSignals,
    required IBytesStore bytes,
    required HttpBytesClient? bytesClient,
    required RangedBytes? rangedBytes,
    required this.outbox,
    required this.transfers,
    required this.notificationPrompt,
    required this.uploadTransport,
    required this.debugActions,
    required this.saver,
    required this.saveDebug,
    required DemoNetworkCut networkCut,
    required HttpBytesClient? devServerClient,
    required VoidCallback? stopNetworkFeed,
  }) : _deviceLibrary = deviceLibrary,
       _stopNetworkFeed = stopNetworkFeed,
       _networkCut = networkCut,
       _devServerClient = devServerClient,
       _autoDownload = autoDownload,
       _downloads = downloads,
       _bytes = bytes,
       _ownedSignals = ownedSignals,
       _bytesClient = bytesClient,
       _rangedBytes = rangedBytes,
       _pageParts = pageParts,
       _ownedJournal = ownedJournal,
       _clock = clock,
       _lottiePlayback = lottiePlayback,
       _videoPlayback = videoPlayback,
       _pipeline = pipeline,
       _lifecycleSource = lifecycleSource,
       _reducedMotion = reducedMotion,
       _webProbePass = webProbePass,
       _glyphFontsReady = glyphFontsReady {
    // The panel's collections are loaded now, at start: everything is in
    // memory, so the first open lays every
    // section out at its size, not a row of placeholders that then jumps.
    for (final collection in emojiPageSource.collections.value) {
      unawaited(emojiPageSource.load(collection.id));
    }
    // Started now, the emoji font downloads while the app boots. Glyphs drawn
    // as text show once it came, or once the wait gave up (text then, not
    // placeholders for good). The web probe pass runs only over the font:
    // without it there is nothing to judge the glyphs by.
    unawaited(
      glyphFontsSettled().then((arrived) {
        if (_disposed) return;
        _glyphFontsReady.value = true;
        if (arrived && webProbePass != null) unawaited(webProbePass.run());
      }),
    );
  }

  /// The key-value namespace of the recents store.
  static const String recentsNamespace = 'recents';

  /// The key-value namespace of the content library.
  static const String libraryNamespace = 'library';

  /// The limits of the content library without a subscription: 5 favourite
  /// stickers and 200 saved GIFs, and the 30 recent stickers it keeps.
  static const LibraryLimits libraryLimits = LibraryLimits(
    favouriteStickers: 5,
    savedGifs: 200,
  );

  /// The key-value namespace of the preference store.
  static const String preferencesNamespace = 'preferences';

  /// The services of the app's start: over the platform's folders and
  /// adapters, the baked glyph pages kept between launches, and [journal],
  /// the process's.
  static Future<AppServices> platform({DiagnosticsJournal? journal}) {
    final glyphCache = createExampleEmojiGlyphCache();
    return create(
      glyphCache: glyphCache.cache,
      glyphArtVersion: glyphCache.artVersion,
      // Giphy's stills and clips are in the bytes store's own folder; the
      // rendered Lottie frames in a folder beside it that counts against the
      // store's `lottie_frames` quota, so the store's one budget keeps both.
      bytesCacheDirectory: environment_specific.$appCacheDirectory(
        'http_bytes',
      ),
      lottieFramesDirectory: environment_specific
          .$appCacheDirectory('media')
          .then((root) => root == null ? null : '$root/lottie_frames'),
      journal: journal,
      // The transfer engine's journal: the outbox's sends survive a restart.
      transfersDirectory: environment_specific.$appCacheDirectory('transfers'),
    );
  }

  /// Builds the services in dependency order.
  ///
  /// [keyValueStore] is the platform adapter unless a host (a test) passes its
  /// own. [assetLoader] reads the bundled emoji catalogue (the app bundle
  /// unless a test passes its own). [glyphCache] is where baked emoji pages
  /// are kept between launches; null bakes in memory every launch.
  /// [glyphArtVersion] replaces the probe's fingerprint as the cache's art
  /// version (see `createExampleEmojiGlyphCache`). [languages] is the ordered
  /// language set of emoji search, the app language first. [startLottie]
  /// starts the Lottie decoder (the platform's unless a test passes its own);
  /// it answers null where there is none, and then nothing is registered.
  /// [startVideo]
  /// does the same for the video decoder: the platform's unless a test passes
  /// its own, and null where there is none.
  ///
  /// [giphyApiKey] turns the GIF page's Giphy source on (see
  /// [giphyApiKeyDefine]); empty leaves the page with the saved GIFs alone.
  /// [giphyHttpClient] is the transport it sends through, closed by the
  /// services only if they made it. [corpus] is the local sticker corpus;
  /// null looks for one in the app bundle and in the `CHAT_CORPUS_DIR`
  /// directory.
  ///
  /// [lottieFramesDirectory] is where the rendered Lottie frames are kept
  /// between launches (null: in memory only, as in a test). The folder
  /// counts against the bytes store's `lottie_frames` quota, which asks the
  /// frame cache to free files when that share or the store runs over: one
  /// disk budget, and no sweep of the host's.
  ///
  /// [bytesCacheDirectory] is the folder of the bytes store that keeps
  /// Giphy's stills and clips (null: in memory only). It is the store's
  /// alone; the frame folder is outside it.
  ///
  /// [deviceSignals] is what the auto-download policy reads the network class
  /// from: the platform's unless a test passes its own (the services dispose
  /// only the one they made).
  ///
  /// [diskCache] is the one switch over every disk tier (see
  /// [DemoConfig.diskCache]): false ignores [glyphCache],
  /// [lottieFramesDirectory] and [bytesCacheDirectory], and everything is
  /// kept in memory for this launch only.
  ///
  /// [journal] is the host's diagnostics journal, whose policies the host
  /// installed at start; the bytes store opens under its policy. Without
  /// one, a journal in memory is made (and freed) here, and no process-wide
  /// policy is touched.
  ///
  /// [startSaver] makes the media saver over the engine's tracked transfers
  /// (none when [outboxTransfers] stands in for the engine): the platform's
  /// unless a test passes its own.
  ///
  /// [mediaLibrary] makes the device library, on its first use: the
  /// platform's (Android and iOS) unless a test passes its own.
  ///
  /// [outboxTransfers] is what the outbox makes its publish jobs through:
  /// the transfer engine unless a test passes a fake, and then no engine is
  /// opened. The engine journals in [transfersDirectory], whatever
  /// [diskCache] says (the journal is the outbox's only store); the VM needs
  /// one, the web keeps it in the page's storage.
  static Future<AppServices> create({
    KeyValueStore? keyValueStore,
    EmojiAssetLoader? assetLoader,
    GlyphCacheStore? glyphCache,
    GlyphArtVersionSource? glyphArtVersion,
    List<String> languages = const <String>['ru', 'en'],
    RichClipboard clipboard = const SystemRichClipboard(),
    LottiePlaybackStarter startLottie = LottiePlayback.start,
    VideoPlaybackStarter startVideo = VideoPlayback.start,
    String giphyApiKey = giphyApiKeyDefine,
    http.Client? giphyHttpClient,
    Future<String?>? lottieFramesDirectory,
    Future<String?>? bytesCacheDirectory,
    CorpusStickerPack? corpus,
    IDeviceSignals? deviceSignals,
    bool diskCache = DemoConfig.diskCache,
    DiagnosticsJournal? journal,
    OutboxTransfers? outboxTransfers,
    Future<String?>? transfersDirectory,
    MediaSaverStarter startSaver = ChatSaveWiring.platform,
    MediaLibrary? Function()? mediaLibrary,
  }) async {
    if (!diskCache) {
      l.i(
        'Disk caches are off (--dart-define=DISK_CACHE=false): glyph pages, '
        'Lottie frames and Giphy files are kept in memory only',
      );
    }
    final glyphDisk = diskCache ? glyphCache : null;
    final framesDisk = diskCache ? lottieFramesDirectory : null;
    // What each step made, to free in reverse if a later one fails: a failed
    // boot must not leave a lifecycle listener or a pressure signal behind.
    // A close that is asynchronous is awaited before the one made before it.
    final unwind = <FutureOr<void> Function()>[];
    T owned<T>(T value, FutureOr<void> Function(T value) dispose) {
      unwind.add(() => dispose(value));
      return value;
    }

    // The host's journal, or one in memory this owns (a test's services).
    final diagnostics = journal ?? DiagnosticsJournal.memory();
    if (journal == null) unwind.add(diagnostics.dispose);

    try {
      // 0. The bytes store of fetched media (http_bytes_cache): Giphy's stills
      // and clips, kept by last use under its own quotas, and the one budget
      // the Lottie frame folder counts against (its `lottie_frames` quota).
      // In memory without a directory (a test, the web, or the disk switched
      // off).
      // Not awaited without one: the boot's steps keep their order.
      final bytesDirectory = diskCache && bytesCacheDirectory != null
          ? await bytesCacheDirectory
          : null;
      final bytes = owned<IBytesStore>(
        bytesDirectory == null
            ? MemoryBytesCache()
            // Opening installs its policy as the process's, so it is the
            // bridge into the media side's diagnostics, which the host's
            // start routed into the journal: the default here would silence
            // the bytes cache again.
            : await BytesCache.open(
                directory: bytesDirectory,
                diagnostics: journal == null
                    ? const BytesDiagnostics.silent()
                    : CacheDiagnosticsBridge.policy,
              ),
        (store) => store.close(),
      );

      // 1. The adapter.
      final storage =
          keyValueStore ?? await SharedPreferencesKeyValueStore.open();

      // 2. Stores, loaded. Each registers as it arrives, so one that loaded
      // beside a sibling that failed is still freed.
      final (
        recents,
        library,
        preferences,
        keyboardHeights,
        dockWidths,
        largeEmoji,
        packSeed,
        chatServer,
      ) = await (
        KeyValueRecentsStore.load(
          storage,
          namespace: recentsNamespace,
        ).then((store) => owned(store, (store) => store.dispose())),
        StoredContentLibrary.load(
          KeyValueLibraryStorage(storage, namespace: libraryNamespace),
          limits: libraryLimits,
        ).then((library) => owned(library, (library) => library.dispose())),
        KeyValuePreferenceStore.load(
          storage,
          namespace: preferencesNamespace,
        ).then((store) => owned(store, (store) => store.dispose())),
        KeyboardHeightStore.open(storage),
        DockWidthStore.open(storage),
        LargeEmojiSetting.load(
          storage,
        ).then((setting) => owned(setting, (setting) => setting.dispose())),
        ShippedPacksSeed.load(storage),
        // The demo server's chats, which an earlier run's sends are in.
        DemoChatServer.load(storage),
      ).wait;
      final centerBands = ChatCenterBandStore(storage);
      final drafts = ChatDraftStore(storage);

      // 3. The asset cache. Its memory pressure is shared with the glyph
      // atlas. Its budgets follow the memory the platform grants the app
      // (the chat's preset: a quarter of a phone's memory class for stills),
      // read once (below, once the scope exists); the web and a platform
      // that tells nothing keep fixed ones.
      final memoryPressure = owned(
        SystemMemoryPressure(),
        (pressure) => pressure.dispose(),
      );
      // The clock is the host's, not the scope's: the Lottie frame scheduler
      // follows it, and it must exist before the decoder does, which is
      // before the scope.
      final clock = owned(PlaybackClock(), (clock) => clock.dispose());
      // Whether the chat list or the panel scrolls: the pool creates no
      // texture while one does. The chat screen and the input set report
      // into it.
      final scrolling = owned(
        ScrollingSurfaces(),
        (scrolling) => scrolling.dispose(),
      );
      // The platform's texture host (ADR 043), behind its switch: off, or
      // where the platform has none, there is no pool and every playing
      // asset keeps its page slot. The decoders write into its textures, so
      // it exists before them; it outlives the scope (it is disposed after
      // it) and gives its idle textures back on memory pressure, through the
      // scope.
      final platformTextureHost = DemoConfig.frameTextures
          ? PlatformFrameTextureHost.forPlatform()
          : null;
      // The lab counts the textures made while a surface scrolls.
      final textureHost = DemoConfig.scrollLab && platformTextureHost != null
          ? ScrollLab.textureHost = LabTextureHost(
              platformTextureHost,
              scrolling,
            )
          : platformTextureHost;
      final textures = textureHost == null
          ? null
          : owned(
              FrameTexturePool(host: textureHost, scrolling: scrolling),
              (pool) => pool.dispose(),
            );
      if (DemoConfig.scrollLab) {
        ScrollLab.texturePool = textures;
        LabMediaTrace.pool = textures;
      }
      // The Lottie playback is probed by starting its engine. None (no
      // library here) leaves vector animations at their placeholder.
      final lottiePlayback = await startLottie(
        clock: clock,
        memoryPressure: memoryPressure,
        textures: textures,
        cacheDirectory: await framesDisk,
        bytesStore: bytes,
      );
      if (lottiePlayback != null) {
        owned(lottiePlayback, (playback) => playback.close());
      }
      // The video playback is probed the same way. None leaves video at its
      // placeholder.
      final videoPlayback = await startVideo(
        clock: clock,
        memoryPressure: memoryPressure,
        textures: textures,
      );
      if (videoPlayback != null) {
        owned(videoPlayback, (playback) => playback.close());
      }
      // The emoji pack is animated WebP and the static stickers are PNG: both
      // are the engine's image codecs' work, whether or not Lottie runs here.
      // SVG is one more kind: drawn under the standard limits for content
      // from anywhere, also when it arrives described as a plain image (the
      // image codecs report it unsupported and the still's fallback draws it).
      final svg = SvgDecoder();
      final decoders = DecoderRegistry()
        ..register(MediaKind.still, const ImageCodecDecoder())
        ..register(MediaKind.animatedImage, const ImageCodecDecoder())
        ..register(MediaKind.vectorImage, svg)
        ..registerFallback(MediaKind.still, svg);
      // The lab marks each decode start with whose content it is.
      Decoder traced(Decoder decoder, MediaKind kind) => DemoConfig.scrollLab
          ? LabMediaTrace.traceDecodes(decoder, kind)
          : decoder;
      if (lottiePlayback != null) {
        decoders.register(
          MediaKind.vectorAnimation,
          traced(lottiePlayback.decoder, MediaKind.vectorAnimation),
        );
      }
      if (videoPlayback != null) {
        decoders.register(
          MediaKind.video,
          traced(videoPlayback.decoder, MediaKind.video),
        );
        if (videoPlayback.fallback case final fallback?) {
          decoders.registerFallback(MediaKind.video, fallback);
        }
      }
      // Content that is not bundled: the local corpus, found in the bundle
      // and in the directory the build was given, and Giphy, only with a key.
      final corpusPacks =
          corpus ??
          await CorpusStickerPack.load(
            bundle: rootBundle,
            directory: CorpusStickerPack.directoryDefine,
          );
      GiphyContent? giphy;
      HttpBytesClient? bytesClient;
      RangedBytes? rangedBytes;
      if (giphyApiKey.isEmpty) {
        l.i(
          'Giphy GIFs are off: no GIPHY_API_KEY was given '
          '(--dart-define=GIPHY_API_KEY=...); the GIF page lists the saved '
          'GIFs alone',
        );
      } else {
        final live =
            giphyHttpClient ??
            owned<http.Client>(http.Client(), (client) => client.close());
        // The scroll lab records and replays Giphy's answers with its pointer
        // tape; every request of the Giphy code, API and media, goes through
        // this one client.
        final labNet = DemoConfig.scrollLab ? LabNet.instance : null;
        final transport = labNet == null ? live : LabNetClient(live, labNet);
        // Stills and clips are fetched through mpx's fetch adapter over the
        // bytes store, whose HTTP client sends through the same transport.
        // The store sits under the transport, not over it: a file it holds
        // is no request, so the lab's tape neither records nor replays it
        // (lab builds turn the disk off, see DemoConfig.diskCache). A file
        // the store does not hold downloads in parts, several in flight, at
        // the default part size and count; a store without files (memory,
        // the web) fetches whole.
        final mediaClient = bytesClient = owned<HttpBytesClient>(
          HttpBytesClient(client: transport),
          (client) => client.close(),
        );
        giphy = GiphyContent(
          GiphyClient(apiKey: giphyApiKey, client: transport),
          store: bytes,
          http: mediaClient,
          ranged: rangedBytes = owned<RangedBytes>(
            RangedBytes(store: bytes, client: mediaClient),
            (ranged) => ranged.close(),
          ),
        );
      }
      // Loading stages, as the media stack composes them by default: this
      // platform's auto-download limits per conversation class over the
      // device's network class (stills whatever their size; a clip or an
      // animation up to a size that shrinks on a metered or roaming network,
      // a head only or a tap beyond it), and previews the pipeline derives
      // kept in the bytes store (its `previews` quota), so a later launch
      // draws them at once. The panel's catalogue previews are content to
      // pick, not content someone sent: they download whatever their size
      // and the network, so every cell can show its content.
      final ownedSignals = deviceSignals == null
          ? owned<IDeviceSignals>(DeviceSignals(), (s) => s.dispose())
          : null;
      final autoDownload = owned(
        NetworkAutoDownloadPolicy(
          deviceSignals ?? ownedSignals!,
          presets: AutoDownloadPresets.forPlatform(
            defaultTargetPlatform,
          ).withContext(PanelCatalogViewport.catalogDownloadContext, _always),
        ),
        (policy) => policy.dispose(),
      );
      // An SVG document's preview is drawn only from bytes already here: its
      // tag never downloads (the user's download of the file still does).
      final downloads = SvgDocumentPreview.localOnly(autoDownload);
      // The app's visibility, which the pause policies below and the
      // transfer engine read.
      final lifecycleSource = owned(
        WidgetsPlaybackLifecycleSource(),
        (source) => source.dispose(),
      );
      // The transfer engine the outbox's publish jobs run in, uploading to
      // the demo's in-process remote end; its tracked jobs are the asset
      // cache scope's, so a cell's status control shows an upload. A test's
      // fake leaves it unopened.
      final signals = deviceSignals ?? ownedSignals!;
      // The debug panel's network cut, read by the engine's connectivity
      // feed and by every request to the dev upload server.
      final networkCut = owned(DemoNetworkCut(), (cut) => cut.dispose());
      final uploadTransport = DemoUploadTransport();
      final devServer = outboxTransfers == null
          ? DemoTransfers.devServer
          : null;
      final devServerClient = switch (devServer) {
        null => null,
        _ => owned(
          HttpBytesClient(
            middlewares: [
              networkCut.middleware,
              const HttpBytesTimeoutMiddleware().call,
            ],
          ),
          (client) => client.close(),
        ),
      };
      // The device library for the attach sheet's Gallery, made on its first
      // use (Android and iOS have adapters); its thumbnails go through the
      // pipeline below.
      final deviceLibrary = _DeviceLibrary(make: mediaLibrary)
        ..captures = bytes;
      // An item sent before it was prepared (the attach host sends at once)
      // is prepared in its publish job, as the host would have: read from
      // the library, a capture or its file only then.
      final sendPreparation = AttachMediaPreparation(
        () async => ChatAttach.preparationIn(
          await ChatAttach.workDirectory(),
          library: deviceLibrary.library,
          captures: CaptureCache(store: bytes),
          thumbnailFile: true,
        ),
      );
      // The OS envelope, kept to ask for its notification
      // (`notificationPrompt`).
      final envelope = outboxTransfers != null
          ? null
          : DemoTransfers.platformEnvelope();
      final transfers = outboxTransfers != null
          ? null
          : owned(
              await DemoTransfers.open(
                lifecycle: lifecycleSource,
                transports: DemoTransfers.transportsFor(
                  demo: uploadTransport,
                  devServer: devServer,
                  client: devServerClient,
                ),
                online: signals.network.value != NetworkClass.none,
                store: bytes,
                preparation: sendPreparation,
                envelope: envelope,
                // The journal is the outbox's truth, not a cache: the disk
                // switch leaves it on disk.
                directory: await transfersDirectory,
              ),
              (transfers) => transfers.dispose(),
            );
      final stopNetworkFeed = switch (transfers) {
        final transfers? => DemoTransfers.followNetwork(
          transfers,
          signals.network,
          cut: networkCut,
        ),
        null => null,
      };
      if (stopNetworkFeed != null) unwind.add(stopNetworkFeed);
      // The camera's captures are kept in the bytes store under local keys:
      // the pipeline reads their pictures from there.
      final captureClient =
          bytesClient ??
          owned<HttpBytesClient>(HttpBytesClient(), (client) => client.close());
      // The files the user sends as documents: known to the pipeline below
      // once sent, and read where they are.
      late final AssetPipeline pipeline;
      final sentDocuments = SentDocuments(
        know: (descriptor) {
          if (descriptor.mediaDescriptor case final media?) {
            pipeline.know(media);
          }
        },
      );
      // The user's outgoing media, before the server has it: its keys are
      // the outbox's items', and its pictures come from where each was
      // picked (the library, a capture, a file), through the routes below.
      final outgoingMedia = DemoOutgoingMedia(
        know: (descriptor) => pipeline.know(descriptor),
        warmPreview: (descriptor) => pipeline.warmPreview(descriptor),
      );
      deviceLibrary.outgoing = outgoingMedia;
      pipeline = owned(
        AssetPipeline(
          // Giphy first, then the corpus, then the bundle: each takes its own
          // keys and hands the rest on.
          fetcher: outgoingMedia.route(
            _LibraryRoute(
              deviceLibrary,
              CaptureMedia.fetcher(
                store: bytes,
                client: captureClient,
                otherwise: sentDocuments.route(
                  _contentFetcher(giphy, corpusPacks, rootBundle),
                ),
              ),
            ),
          ),
          decoders: decoders,
          // A chat of a few hundred media messages: each content's blurred
          // preview stays decoded (about 6 KB each, 6 MB in all), so content
          // scrolled back to draws its preview at once, before its picture.
          limits: const AssetPipelineLimits(decodedPreviews: 1024),
          resolver: switch (giphy) {
            final giphy? => ContentMediaResolver(
              giphy.resolver(otherwise: BundledPacks.resolver()),
            ),
            null => null,
          },
          previews: BytesCachePreviewStore(bytes),
        ),
        (pipeline) => pipeline.dispose(),
      );
      void know(ContentDescriptor descriptor) {
        if (descriptor.mediaDescriptor case final media?) pipeline.know(media);
      }

      BundledPacks.descriptors.forEach(know);
      corpusPacks.descriptors.forEach(know);
      // What a key is, for the recents: the bundled packs, the corpus and the
      // Giphy clips this session listed.
      ContentDescriptor? describe(ContentKey key) =>
          BundledPacks.describe(key) ??
          corpusPacks.of(key)?.descriptor ??
          giphy?.descriptorOf(key);
      // Whether the fonts that draw emoji as text are there: on the web the
      // emoji font downloads, and the grid shows placeholders, not
      // missing-glyph boxes, until it is (set once the probe's wait ends).
      final glyphFontsReady = owned(
        ValueNotifier<bool>(!kIsWeb),
        (ready) => ready.dispose(),
      );
      final assets = owned(
        ContentAssetScope.withMedia(
          producer: pipeline,
          budgets: ContentAssetPresets.unreadChatBudgets,
          clock: clock,
          memoryPressure: memoryPressure,
          systemFonts: PaintingBinding.instance.systemFonts,
          textGlyphsReady: glyphFontsReady,
          textures: textures,
          autoDownload: downloads,
          tracked: transfers?.tracked,
        ),
        (scope) => scope.dispose(),
      );
      // The device's memory arrives over a channel; start-up does not wait
      // for it, and nothing is decoded yet when it lands.
      unawaited(
        DeviceMemory.read().then(
          (memory) => assets.media.budgets = ContentAssetPresets.chatBudgets(
            appMemoryBytes: memory.appBytes,
            lowMemory: memory.lowRam,
          ),
        ),
      );
      // The pause policies (ADR 022): one object turns what the app and the
      // platform report into layers of the clock the chat and the panel share.
      // Dust and emoji alike stop when the app is hidden or minimised, is
      // covered by a dialog, or the switch below says power is short, and on
      // desktop and the web when the window loses focus; a phone's system
      // sheet over the app (the shade, a permission dialog) leaves them be.
      // A stub: nothing here detects the system's battery saver (the packages
      // take no battery plugin). A host feeds this from its own detection;
      // here it is a switch a test or a debug panel flips.
      final lowPower = owned(
        ValueNotifier<bool>(false),
        (switchValue) => switchValue.dispose(),
      );
      final reducedMotion = owned(
        SystemReducedMotion(),
        (setting) => setting.dispose(),
      );
      final activity = owned(
        PlaybackActivity(
          clock: assets.clock,
          lifecycle: lifecycleSource,
          lowPower: lowPower,
          reducedMotion: reducedMotion,
        ),
        (activity) => activity.dispose(),
      );

      // 4. Data sources over the stores.
      final loader = EmojiCatalogLoader(assetLoader ?? rootBundle.loadString);
      final catalog = EmojiCatalog(await loader.structure());
      final keywords = BundledKeywordSource(loader);
      // The probe's verdicts and the atlas plan are over the same glyphs: the
      // catalogue's, unfiltered.
      final glyphs = <String>[
        for (final entry in catalog.entries) entry.base.sequence,
      ];
      final probe = wireSystemEmojiGlyphProbe(glyphs: glyphs, store: storage);
      owned(probe.probe, (probe) => probe.dispose());
      // What the panel lists is a view that catches up with the store when the
      // panel opens and when search ends, not on every pick (see
      // [recentsShown]).
      final recentsShown = owned(
        DeferredRecentsStore(recents),
        (view) => view.dispose(),
      );
      final emojiSource = owned(
        EmojiCollectionSource(
          catalog: catalog,
          recents: recentsShown,
          preferences: preferences,
          glyphSupport: probe.probe,
          keywords: keywords,
          // The codes the pointer arrangement's tooltip shows.
          shortcodes: loader.shortcodes,
          // The recents hold the pack's emoji too, picked on the same page.
          resolver: BundledPacks.resolver(),
          languages: languages,
        ),
        (source) => source.dispose(),
      );
      final emojiSearch = owned(
        EmojiSearchSource(
          catalog: catalog,
          keywords: keywords,
          languages: languages,
          recents: recentsShown,
          preferences: preferences,
          glyphSupport: probe.probe,
          shortcodes: loader.shortcodes,
        ),
        (source) => source.dispose(),
      );
      // A pack by the id a sticker's or custom emoji's descriptor names: the
      // bundled packs and the corpus, all in memory, so the fetch never
      // fails and the source's memory tier holds them once found.
      final packs = owned(
        CachingPackSource(
          (id) async => BundledPacks.packOf(id) ?? corpusPacks.packOf(id),
        ),
        (source) => source.dispose(),
      );
      // The panel lists the packs the user installed. The ones it listed
      // before there was a library (the corpus, the animated emoji) are
      // installed once, on the first run that ships each, and so are the
      // bundled demo sticker packs (an install from before them gets them on
      // its next run). A pack not shipped this way shows Add in its sheet.
      await packSeed.install(library, [
        for (final pack in corpusPacks.packs)
          (id: pack.packId, kind: PackKind.stickers),
        for (final id in [
          LottieStickerPack.packId,
          StaticStickerPack.packId,
          VideoStickerPack.packId,
        ])
          (id: id, kind: PackKind.stickers),
        (id: AnimatedEmojiPack.packId, kind: PackKind.emoji),
      ]);
      // Looked up now, so the panel's first open finds them loaded.
      await Future.wait([
        for (final kind in PackKind.values)
          for (final id in library.installedPacks(kind).value) packs.lookup(id),
      ]);
      // The emoji page: the catalogue, then the installed packs of custom
      // emoji after its categories, in the library's order.
      final installedEmoji = owned(
        InstalledPacksSource(
          kind: PackKind.emoji,
          library: library,
          packs: packs,
        ),
        (source) => source.dispose(),
      );
      final emojiPageSource = owned(
        JoinedCollectionSource([emojiSource, installedEmoji]),
        (source) => source.dispose(),
      );
      // The library as the panel lists it: caught up when the panel opens,
      // as the emoji recents are (see [libraryShown]).
      final libraryShown = owned(
        DeferredLibraryView(library),
        (view) => view.dispose(),
      );
      // The stickers page: the favourite stickers and the recent ones, then
      // the installed sticker packs in the library's order. Without a corpus
      // (as on CI) the bundled demo packs follow the favourites and the
      // recents; a pack added from a sheet joins them.
      final recentStickers = owned(
        LibraryContentSource.stickers(
          recentStickers: libraryShown.recentStickers,
          favouriteStickers: libraryShown.favouriteStickers,
          describe: describe,
        ),
        (source) => source.dispose(),
      );
      final installedStickers = owned(
        InstalledPacksSource(
          kind: PackKind.stickers,
          library: library,
          packs: packs,
        ),
        (source) => source.dispose(),
      );
      final stickerPageSource = owned(
        JoinedCollectionSource([recentStickers, installedStickers]),
        (source) => source.dispose(),
      );
      // The GIF page: the saved GIFs as its recents, then Giphy's trending
      // when there is a key. Offline, trending fails and the page shows its
      // failure line with a retry; without a key the saved GIFs are all it
      // lists. No bundled clip is listed beneath either; a build with
      // FRAME_COUNTER_GIFS lists the frame counter clips first.
      final recentGifs = owned(
        LibraryContentSource.gifs(
          savedGifs: libraryShown.savedGifs,
          describe: describe,
        ),
        (source) => source.dispose(),
      );
      final giphyTrending = giphy == null
          ? null
          : owned(
              GiphyGifSource(client: giphy.client, content: giphy),
              (source) => source.dispose(),
            );
      final gifSearch = giphy == null
          ? null
          : owned(
              GiphyGifSearch(client: giphy.client, content: giphy),
              (search) => search.dispose(),
            );
      // The frame counter clips first, to read a recording by, when the
      // build asks for them.
      final frameCounters = DemoConfig.frameCounterGifs
          ? owned(FrameCounterPack.source(), (source) => source.dispose())
          : null;
      final gifPageSource = owned(
        JoinedCollectionSource([?frameCounters, recentGifs, ?giphyTrending]),
        (source) => source.dispose(),
      );

      // 6. The outbox over the engine, its sender registered now: a job of
      // an earlier run publishes once its chat is opened again. The demo
      // server and the local ids it is shown at live in the key-value
      // store, as a real server's history and a client's own ids outlive
      // the app: after a restart a sent message is still sent, where it was.
      final outbox = DemoOutbox(
        transfers: outboxTransfers ?? OutboxTransfers.of(transfers!),
        server: chatServer,
        media: outgoingMedia,
        positions: OutgoingPositionStore(storage),
        localIds: DemoLocalIdStore(storage),
      );
      unwind.add(outbox.dispose);
      // The outbox debug panel's actions, made once so a kill asked for
      // outlives the panel; debug builds only, like the panel.
      final debugActions = kDebugMode
          ? owned(
              OutboxDebugActions(
                engine: switch (transfers) {
                  final transfers? => TransferDebugHooks.engine(
                    transfers,
                    cut: networkCut,
                    transport: uploadTransport,
                  ),
                  null => null,
                },
              ),
              (actions) => actions.dispose(),
            )
          : null;

      // 7. The saver: what is not local downloads through the engine's
      // tracked transfers before it is copied out; what the app bundles is
      // read from the bundle, which the engine does not cache.
      final tracked = switch (transfers?.tracked) {
        final engine? => ChatSaveWiring.withBundled(
          engine,
          bundle: rootBundle,
          pathOf: (key) => BundledPacks.of(key)?.assetPath,
        ),
        null => null,
      };
      final saver = startSaver(transfers: tracked);
      unawaited(ChatSaveWiring.report(saver, transfers: tracked != null));
      // The save debug panel's actions (debug builds): a bundled photo to
      // each destination, for the device checks.
      final saveDebug = kDebugMode
          ? owned(
              SaveDebugActions(
                saver: saver,
                demoItem: () async => SaveItem.bytes(
                  (await rootBundle.load(_saveDemoAsset)).buffer.asUint8List(),
                  name: 'harbour.jpg',
                  mimeType: 'image/jpeg',
                  kind: SaveItemKind.photo,
                ),
              ),
              (actions) => actions.dispose(),
            )
          : null;

      return AppServices._(
        notificationPrompt: switch (envelope) {
          final envelope? => NotificationPrompt(
            envelope: envelope,
            store: storage,
          ),
          null => null,
        },
        saver: saver,
        saveDebug: saveDebug,
        outbox: outbox,
        transfers: transfers,
        uploadTransport: transfers == null ? null : uploadTransport,
        debugActions: debugActions,
        networkCut: networkCut,
        devServerClient: devServerClient,
        stopNetworkFeed: stopNetworkFeed,
        deviceLibrary: deviceLibrary,
        keyValueStore: storage,
        recents: recents,
        recentsShown: recentsShown,
        library: library,
        libraryShown: libraryShown,
        packs: packs,
        preferences: preferences,
        keyboardHeights: keyboardHeights,
        dockWidths: dockWidths,
        centerBands: centerBands,
        drafts: drafts,
        largeEmoji: largeEmoji,
        memoryPressure: memoryPressure,
        assets: assets,
        activity: activity,
        lowPower: lowPower,
        catalog: catalog,
        keywords: keywords,
        emojiSource: emojiSource,
        emojiSearch: emojiSearch,
        emojiPageSource: emojiPageSource,
        stickerPageSource: stickerPageSource,
        gifPageSource: gifPageSource,
        gifSearch: gifSearch,
        gifSuggestions: giphyTrending,
        giphy: giphy,
        corpus: corpusPacks,
        describe: describe,
        scrolling: scrolling,
        journal: diagnostics,
        ownedJournal: switch (journal) {
          null => diagnostics,
          _ => null,
        },
        pageParts: [
          recentStickers,
          recentGifs,
          ?giphyTrending,
          installedStickers,
          installedEmoji,
        ],
        clock: clock,
        lottiePlayback: lottiePlayback,
        videoPlayback: videoPlayback,
        glyphProbe: probe.probe,
        glyphArtVersion: glyphArtVersion ?? probe.artVersion,
        glyphBakeObserver: probe.bakeObserver,
        glyphCache: glyphDisk,
        lifecycleSource: lifecycleSource,
        reducedMotion: reducedMotion,
        webProbePass: kIsWeb
            ? _webPass(
                probe.probe,
                isPaused: () => assets.clock.pausedLayers.contains(
                  PlaybackPauseLayer.surfaceHidden,
                ),
              )
            : null,
        glyphFontsSettled: probe.fontsSettled,
        glyphFontsReady: glyphFontsReady,
        pipeline: pipeline,
        autoDownload: autoDownload,
        downloads: downloads,
        sentDocuments: sentDocuments,
        ownedSignals: ownedSignals,
        bytes: bytes,
        bytesClient: bytesClient,
        rangedBytes: rangedBytes,
        clipboard: clipboard,
      );
    } on Object {
      // Each close settles before the next starts: the ranged downloads and
      // their client before the bytes store they write into. One that fails
      // is reported, lets the next close and leaves the boot's own error.
      for (final undo in unwind.reversed) {
        try {
          await undo();
        } on Object catch (error, stackTrace) {
          _reportClose(error, stackTrace, 'what a failed boot made');
        }
      }
      rethrow;
    }
  }

  /// The adapter every store writes through.
  final KeyValueStore keyValueStore;

  /// The device photo library, on the platforms that have an adapter
  /// (Android, iOS); null elsewhere. The attach sheet's Gallery reads it;
  /// it is made on the first read.
  MediaLibrary? get mediaLibrary => _deviceLibrary.library;

  /// The players the viewers play videos on: the attach sheet's
  /// [mediaLibrary] videos (each read in place), the camera's captures and
  /// the chat's clips; null where there is no library or no native player.
  /// Made on the first read.
  PlayerPool? get libraryPlayers => _deviceLibrary.players;

  /// Where the attach sheet's camera keeps each shot: the bytes store the
  /// pipeline and the library players read captures from.
  late final CaptureCache captureCache = CaptureCache(store: _bytes);

  /// The files the user sent as documents this session.
  final SentDocuments sentDocuments;

  /// The wallpaper patterns' artwork; a downloaded one is kept compiled in
  /// the bytes store.
  late final Map<String, BytesLoader> wallpaperArtwork =
      DemoWallpaper.artworkOf(_bytes);

  final _DeviceLibrary _deviceLibrary;

  /// The clipboard every copy and paste goes through: plain text for other
  /// apps, and the text with its entities for this one. Not disposed: it
  /// holds nothing.
  final RichClipboard clipboard;

  /// What the user picked, per kind of content: the emoji recents, by
  /// frequency. The recent stickers and the GIF recents are the [library]'s.
  final RecentsStore recents;

  /// The recents as the panel shows them: those of [recents] as of the last
  /// `commit`. A pick is recorded in [recents] at once and listed here when
  /// the host commits, so the grid does not reorder under the finger that is
  /// picking from it.
  final DeferredRecentsStore recentsShown;

  /// The user's own lists: recent and favourite stickers, saved GIFs (the
  /// GIF recents) and installed packs, kept to [libraryLimits] and persisted
  /// in [libraryNamespace]. Sending a sticker adds it to the recents, sending
  /// a GIF saves it.
  final ContentLibrary library;

  /// The panel's content previews: the one that is up (which back closes
  /// first) and the [library] their menus read.
  late final ContentPreviewController previews = () {
    final previews = ContentPreviewController(library: library);
    if (DemoConfig.scrollLab) {
      // The lab's `preview_blur` switch: off, a preview's menu is over the
      // dim alone, the ceiling a blur is measured against.
      previews.blursBackground = ScrollLab.previewBlur.value;
      ScrollLab.previewBlur.addListener(_applyPreviewBlur);
    }
    return previews;
  }();

  void _applyPreviewBlur() =>
      previews.blursBackground = ScrollLab.previewBlur.value;

  /// The [library] as the panel shows it: as of the last
  /// [commitShownLists], except that what leaves the library leaves it at
  /// once and an edit the user asks for (`DeferredLibraryView.apply`) shows
  /// at once. The record of a send (`DeferredLibraryView.record`) waits.
  final DeferredLibraryView libraryShown;

  /// Every pack by its id, as a content's descriptor names it: the bundled
  /// packs and the local corpus.
  final PackSource packs;

  /// Lets the panel's lists catch up with what was picked: the emoji
  /// recents ([recentsShown]) and the library's lists ([libraryShown]).
  void commitShownLists() {
    recentsShown.commit();
    libraryShown.commit();
  }

  /// The variant chosen per emoji, the selected panel page and the dock
  /// choice.
  final PreferenceStore preferences;

  /// The keyboard height remembered per orientation.
  final KeyboardHeightStore keyboardHeights;

  /// The width the user dragged the docked panel to.
  final DockWidthStore dockWidths;

  /// The saved reading position of each chat.
  final ChatCenterBandStore centerBands;

  /// The unsent text of each chat's composer.
  final ChatDraftStore drafts;

  /// Whether an emoji-only message is shown large and without a bubble.
  final LargeEmojiSetting largeEmoji;

  /// Fires when the system asks for memory; the glyph atlas shares it.
  final SystemMemoryPressure memoryPressure;

  /// The asset cache the panel pages and the composer's inline content draw
  /// through. Glyphs are baked sprites where an atlas is registered with it
  /// and text where none is.
  final ContentAssetScope assets;

  /// Turns the app's focus and visibility, [lowPower], the system's
  /// reduced-motion setting and the overlays over the chat into pause layers
  /// of [assets]'s clock. `holdOverlay` is what the navigator observer calls.
  final PlaybackActivity activity;

  /// Whether the device is saving power; the clock pauses while it is true.
  ///
  /// A stub switch: the example detects nothing. A host sets it from the
  /// battery saver (macOS and Windows: Low Power Mode and Battery Saver; see
  /// docs/host-integration.md) and may combine several signals.
  final ValueNotifier<bool> lowPower;

  /// The emoji structure.
  final EmojiCatalog catalog;

  /// The shipped keyword packs.
  final KeywordSource keywords;

  /// The emoji collections.
  final EmojiCollectionSource emojiSource;

  /// Emoji search.
  final EmojiSearchSource emojiSearch;

  /// What the emoji page lists: the collections of [emojiSource], then the
  /// installed packs of custom emoji in the library's order. It owns none.
  final CollectionSource emojiPageSource;

  /// What the stickers page lists: the favourite stickers, the recent
  /// stickers, then the installed sticker packs in the library's order. It
  /// owns none.
  final CollectionSource stickerPageSource;

  /// What the GIF page lists: the saved GIFs, then Giphy's trending clips
  /// when there is a key. It owns none.
  final CollectionSource gifPageSource;

  /// Search of Giphy for the GIF page, or null without a key.
  final SearchSource? gifSearch;

  /// What the GIF page's search lists before anything is typed: Giphy's
  /// trending clips alone, the list the page shows under its recents (so no
  /// second request), or null without a key. It owns none.
  final CollectionSource? gifSuggestions;

  /// Whether the chat list or the panel scrolls now, as the chat screen and
  /// its input set report it: the texture pool of [assets] waits with its
  /// creations while it does (ADR 043, "Pool").
  final ScrollingSurfaces scrolling;

  /// Every diagnostics event of the process (the Logs screen's records):
  /// the host's journal, or one in memory when the host passed none.
  final DiagnosticsJournal journal;

  final DiagnosticsJournal? _ownedJournal;

  /// The Giphy clips this session lists and plays, or null without a key.
  final GiphyContent? giphy;

  /// The local corpus of Lottie stickers; [CorpusStickerPack.none] when the
  /// build has none.
  final CorpusStickerPack corpus;

  /// What the host knows of a key beyond the bundled packs: the corpus and
  /// the Giphy clips this session listed.
  final DescribeContent describe;

  /// The Giphy API key the build was given with
  /// `--dart-define=GIPHY_API_KEY=...`, or empty. It is only ever read here,
  /// handed to the client, and never logged.
  static const String giphyApiKeyDefine = String.fromEnvironment(
    'GIPHY_API_KEY',
  );

  /// The line Giphy's terms ask to be shown with its content.
  static const String giphyAttribution = 'Powered by GIPHY';

  static ContentFetcher _contentFetcher(
    GiphyContent? giphy,
    CorpusStickerPack corpus,
    AssetBundle bundle,
  ) {
    final bundled = corpus.fetcher(otherwise: BundledPacks.fetcher(bundle));
    return giphy == null ? bundled : giphy.fetcher(otherwise: bundled);
  }

  /// Which glyphs the system cannot draw.
  final MissingGlyphProbe glyphProbe;

  /// The art version in the atlas cache key: the probe's, unless the host
  /// overrode it.
  final GlyphArtVersionSource glyphArtVersion;

  /// Shows the probe each cell the bake draws.
  final GlyphBakeObserver glyphBakeObserver;

  /// Where baked pages persist, or null to bake in memory every launch.
  final GlyphCacheStore? glyphCache;

  final List<CollectionSource> _pageParts;
  final PlaybackClock _clock;
  final LottiePlayback? _lottiePlayback;
  final IBytesStore _bytes;
  final HttpBytesClient? _bytesClient;
  final RangedBytes? _rangedBytes;
  final VideoPlayback? _videoPlayback;
  final AssetPipeline _pipeline;

  /// What decides whether missing media downloads by itself: the platform's
  /// limits per conversation class over the device's network class, weighed
  /// per surface by the kind of chat it shows (`ChatKind.downloadContext`);
  /// the panel's catalogue previews always download
  /// (`PanelCatalogViewport.catalogDownloadContext`); an SVG document's
  /// preview never does (`SvgDocumentPreview.downloadContext`).
  AutoDownloadPolicy get autoDownload => _downloads;
  final NetworkAutoDownloadPolicy _autoDownload;
  final AutoDownloadPolicy _downloads;

  // The limits of content that downloads whatever its size and network.
  static const AutoDownloadNetworkLimits _always =
      AutoDownloadNetworkLimits.all(
        AutoDownloadLimits(
          still: AutoDownloadLimit.any(),
          video: AutoDownloadLimit.any(),
          animatedImage: AutoDownloadLimit.any(),
        ),
      );

  final IDeviceSignals? _ownedSignals;

  /// The outgoing messages of every chat: the outbox, its fake server, each
  /// chat's binding (`DemoOutbox.chat`).
  final DemoOutbox outbox;

  /// The transfer engine the outbox's jobs run in, for a debug panel; null
  /// when a test gave the outbox a fake.
  final Transfers? transfers;

  /// The ask for the notification permission the transfer envelope's
  /// notification needs, run when the first screen shows
  /// (`NotificationPromptGate`); null without an envelope (desktop, the
  /// web, a test's fake outbox).
  final NotificationPrompt? notificationPrompt;

  /// The in-process upload transport the engine sends to, for the debug
  /// panel's switches; null when a test gave the outbox a fake.
  final DemoUploadTransport? uploadTransport;

  /// The outbox debug panel's actions: kill, network cut, system
  /// interruption (without an engine only the kill acts); null in a
  /// release or profile build, which has no panel.
  final OutboxDebugActions? debugActions;

  /// The one media saver: the chat's menus, the viewer and the debug panel
  /// save through it.
  final MediaSaver saver;

  /// The save debug panel's actions; debug builds only.
  final SaveDebugActions? saveDebug;

  /// The bundled photo the save debug panel saves.
  static const String _saveDemoAsset = 'assets/media_photos/harbour.jpg';

  final DemoNetworkCut _networkCut;
  final HttpBytesClient? _devServerClient;

  final VoidCallback? _stopNetworkFeed;
  final WidgetsPlaybackLifecycleSource _lifecycleSource;
  final ValueNotifier<bool> _reducedMotion;
  final PacedGlyphProbePass? _webProbePass;
  final ValueNotifier<bool> _glyphFontsReady;
  var _disposed = false;

  /// Whether [dispose] has run.
  bool get isDisposed => _disposed;

  /// The glyphs the emoji atlas is planned for, in the order that decides
  /// where each is baked: the catalogue as the page shows it (each emoji as
  /// its chosen variant), then recents the catalogue lacks, sorted.
  ///
  /// Unlike [GlyphPlan.of] this does not follow the glyph probe: an emoji the
  /// system cannot draw stays in the plan, so a verdict never changes the
  /// cache key and never re-bakes a page (ADR 006). `null` while the page's
  /// collections are not all loaded.
  GlyphPlan? planGlyphs(List<Collection> collections) {
    final shown = GlyphPlan.of(collections);
    if (shown == null) return null;
    final catalogue = <String>[
      for (final entry in catalog.entries)
        emojiSource.shownKeyOf(entry).sequence,
    ];
    final known = catalogue.toSet();
    final extras = <String>[
      for (final glyph in shown.glyphs)
        if (!known.contains(glyph)) glyph,
    ]..sort();
    return GlyphPlan([...catalogue, ...extras]);
  }

  /// Starts closing [playback] and reports a failure instead of leaving it
  /// to an unhandled future: a close is not awaited at shutdown, and one
  /// that fails has no caller to tell. Each path calls it once.
  static void _closePlayback(LottiePlayback playback) =>
      _closeReporting(playback.close(), 'the Lottie playback');

  /// [_closePlayback] for the video playback.
  static void _closeVideoPlayback(VideoPlayback playback) =>
      _closeReporting(playback.close(), 'the video playback');

  static void _closeReporting(Future<void> closing, String what) {
    unawaited(
      closing.then<void>(
        (_) {},
        onError: (Object error, StackTrace stackTrace) =>
            _reportClose(error, stackTrace, what),
      ),
    );
  }

  static void _reportClose(Object error, StackTrace stackTrace, String what) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'chat_scroll_view_example',
        context: ErrorDescription('while closing $what'),
      ),
    );
  }

  /// Frees what [create] made, in the reverse of the order it made it.
  /// Idempotent. What was handed in is left as it is.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    // The outbox first: it stops watching the jobs and frees the chats'
    // message sources; the engine after it, its jobs journaled.
    debugActions?.dispose();
    saveDebug?.dispose();
    _stopNetworkFeed?.call();
    _networkCut.dispose();
    final engine = transfers;
    final devServerClient = _devServerClient;
    _closeReporting(
      outbox
          .dispose()
          .then((_) => engine?.dispose())
          .then((_) => devServerClient?.close()),
      'the outbox and the transfer engine',
    );
    _ownedJournal?.dispose();
    _webProbePass?.cancel();
    _deviceLibrary.dispose();
    stickerPageSource.dispose();
    gifPageSource.dispose();
    for (final part in _pageParts) {
      part.dispose();
    }
    emojiPageSource.dispose();
    emojiSearch.dispose();
    emojiSource.dispose();
    recentsShown.dispose();
    libraryShown.dispose();
    packs.dispose();
    glyphProbe.dispose();
    // The activity first: it clears the layers it set on the clock.
    activity.dispose();
    _reducedMotion.dispose();
    lowPower.dispose();
    _lifecycleSource.dispose();
    assets.dispose();
    // The scope leaves its texture pool to its owner.
    assets.textures?.dispose();
    scrolling.dispose();
    _glyphFontsReady.dispose();
    _pipeline.dispose();
    // After the scope that listens to it.
    _autoDownload.dispose();
    _ownedSignals?.dispose();
    // After the scope and the pipeline: dropping their entries frees the
    // animations the decoder made, through its engine.
    if (_lottiePlayback case final playback?) _closePlayback(playback);
    if (_videoPlayback case final playback?) _closeVideoPlayback(playback);
    _clock.dispose();
    memoryPressure.dispose();
    largeEmoji.dispose();
    preferences.dispose();
    if (DemoConfig.scrollLab) {
      ScrollLab.previewBlur.removeListener(_applyPreviewBlur);
    }
    previews.dispose();
    // Commits what is still in an undo window.
    library.dispose();
    recents.dispose();
    _closeReporting(_closeBytes(), 'the bytes store');
  }

  // The ranged downloads, then the client, before the store they write
  // through, each closed once the one before it has: a part still landing
  // writes into an open store, and the store's last writes land before it
  // closes. One that fails still lets the next close.
  Future<void> _closeBytes() async {
    try {
      await _rangedBytes?.close();
    } finally {
      try {
        await _bytesClient?.close();
      } finally {
        await _bytes.close();
      }
    }
  }

  // The web bakes nothing, so the probe has no bake to share: it draws its
  // own cells, a few a frame, once the engine has the fonts that draw them
  // (the probe also distrusts a pass in which every cell is flagged).

  static PacedGlyphProbePass _webPass(
    MissingGlyphProbe probe, {
    required bool Function() isPaused,
  }) {
    final reader = GlyphPixelReader(ParagraphGlyphRasteriser());
    return PacedGlyphProbePass(
      probe: probe,
      cellOf: reader.pixelsOf,
      nextFrame: () => SchedulerBinding.instance.endOfFrame,
      isPaused: isPaused,
      glyphsPerFrame: () => 8,
    );
  }
}

/// The device library, made on first use where an adapter exists.
final class _DeviceLibrary {
  /// A library [make] makes (the platform's where it has one, unless
  /// given).
  _DeviceLibrary({MediaLibrary? Function()? make}) : _make = make ?? _platform;

  final MediaLibrary? Function() _make;
  MediaLibrary? _$library;
  bool _$made = false;

  static MediaLibrary? _platform() =>
      !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)
      ? PlatformMediaLibrary()
      : null;

  MediaLibrary? get library {
    if (!_$made) _$library = _make();
    _$made = true;
    return _$library;
  }

  /// The library if it was made, without making it.
  MediaLibrary? get made => _$library;

  /// The players the library's videos play on, made with the first read
  /// after the library; null without a library or a native player.
  PlayerPool? get players => switch (library) {
    final library? => $libraryPlayers(
      library,
      captures: captures,
      route: outgoing?.players,
    ),
    null => null,
  };

  /// The capture cache's store, where the players read captured videos.
  IBytesStore? captures;

  /// The user's outgoing media: an item's video plays from where it was
  /// picked until the server has it.
  DemoOutgoingMedia? outgoing;

  void dispose() {
    $disposeLibraryPlayers();
    unawaited(_$library?.dispose());
  }
}

/// Sends the device library's keys to its fetcher and every other key on.
final class _LibraryRoute implements ContentFetcher {
  _LibraryRoute(this._device, this._otherwise);

  final _DeviceLibrary _device;
  final ContentFetcher _otherwise;

  // A library key's picture is a use of the library: it is made here if
  // nothing made it yet. Waiting for the attach sheet or a player to make
  // it left every picked item of a message restored after a restart
  // without its picture (its preview alone) until one of them did.
  LibraryFetcher? _libraryFor(MediaKey key) =>
      switch (LibraryFetcher.handles(key) ? _device.library : null) {
        final library? => LibraryFetcher(library),
        null => null,
      };

  @override
  Future<FetchedContent> fetch(FetchRequest request) =>
      switch (_libraryFor(request.descriptor.key)) {
        final library? => library.fetch(request),
        null => _otherwise.fetch(request),
      };

  @override
  bool needsDownload(MediaKey key) => switch (_libraryFor(key)) {
    final library? => library.needsDownload(key),
    null => _otherwise.needsDownload(key),
  };
}
