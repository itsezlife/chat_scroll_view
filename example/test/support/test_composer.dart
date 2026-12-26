import 'dart:async';

import 'package:attach_sheet/attach_sheet.dart' show AttachSentEdits;
import 'package:chat_scroll_view_example/src/backend/fake/account_library.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/mention_directory.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_message_cache_codec.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/app/data/app_stores.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_chrome_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/local_file_pictures.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/sent_document_history.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/attach_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/attach_edits.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/moving_content.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_stack_composition.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/playback_tuning.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/account_packs.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/known_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/packs_composition.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:content_assets/content_assets.dart' show ContentAssetScope;
import 'package:content_model/testing.dart';
import 'package:emoji_catalog_pack/emoji_catalog_pack.dart';
import 'package:emoji_data/emoji_data.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:mpx/testing.dart' show FakeDeviceSignals;
import 'package:mpx_capture/mpx_capture.dart' show CaptureCache;
import 'package:mpx_core/testing.dart' show FakePixelEncoder;
import 'package:mpx_editor/mpx_editor.dart' show EditFiles;
import 'package:mpx_library/testing.dart';
import 'package:panel_pages/panel_pages.dart' show ContentPreviewController;

/// What a composer test takes instead of the app: the composer's and the
/// attach sheet's groups and the chrome's, made by the features' own
/// compositions over fakes. No account, sync, outbox, database or
/// notifications.
///
/// No Lottie and no video plays, nothing is on disk, and neither Giphy nor a
/// sticker corpus is on unless the test gives one.
final class TestComposer {
  TestComposer._(
    this._teardowns, {
    required this.composer,
    required this.attach,
    required this.assets,
    required this.drafts,
    this.accountPacks,
  });

  /// The groups of [app], which stay the app's to free: for a test that has
  /// the whole app beside its composer.
  factory TestComposer.of(Dependencies app) => TestComposer._(
    TeardownStack(),
    composer: app.chat.composer,
    attach: app.chat.attach,
    assets: app.assets,
    drafts: app.chatStores.drafts,
  );

  final TeardownStack _teardowns;

  /// The account's packs, where [open] made them.
  final AccountPacks? accountPacks;

  /// What the composer under test takes.
  final ComposerDependencies composer;

  /// What the attach sheet takes.
  final AttachDependencies attach;

  /// The asset cache the pages draw through.
  final ContentAssetScope assets;

  /// The drafts kept in the storage.
  final DraftStore drafts;

  /// What the media editor takes.
  EditorDependencies get editor => attach.editor;

  /// What the panel lists.
  PanelContent get panel => composer.panel;

  /// The clipboard, which a test fills and reads back.
  FakeRichClipboard get clipboard => composer.clipboard as FakeRichClipboard;

  /// What the app-level scopes provide.
  AppChromeDependencies get chrome => AppChromeDependencies(
    assets: assets,
    tuning: PlaybackTuning.standard,
    glassLite: const AppConfig().glassLite,
  );

  /// Whether [dispose] ran.
  bool get isDisposed => _teardowns.isClosed;

  /// Frees everything made here.
  void dispose() => _teardowns.dispose();

  /// Makes the groups over [storage] (a new one unless given), with the
  /// stickers of [corpus] and, given a [giphyClient], Giphy's GIFs through it.
  ///
  /// The account's packs are in, unless [serve] says how the server
  /// answers: they are then asked for and not waited for, or not asked for
  /// at all where [asksForPacks] is false ([accountPacks] does then).
  static Future<TestComposer> open({
    FakeKeyValueStore? storage,
    CorpusStickerPack corpus = CorpusStickerPack.none,
    http.Client? giphyClient,
    void Function(ChatServerRequests requests)? serve,
    bool asksForPacks = true,
  }) async {
    final teardowns = TeardownStack();
    try {
      return await _open(
        teardowns,
        storage: storage ?? FakeKeyValueStore(),
        corpus: corpus,
        giphyClient: giphyClient,
        serve: serve,
        asksForPacks: asksForPacks,
      );
    } on Object {
      await teardowns.unwind();
      rethrow;
    }
  }

  static Future<TestComposer> _open(
    TeardownStack teardowns, {
    required FakeKeyValueStore storage,
    required CorpusStickerPack corpus,
    required http.Client? giphyClient,
    required void Function(ChatServerRequests requests)? serve,
    required bool asksForPacks,
  }) async {
    const tuning = PlaybackTuning.standard;
    const trace = MediaTrace.none;
    final loader = EmojiCatalogLoader(rootBundle.loadString);
    final catalog = EmojiCatalog(
      EmojiCatalogStructure.decode(
        await rootBundle.loadString(EmojiCatalogPackAssets.structure),
      ),
    );
    final keywords = BundledKeywordSource(loader);
    final bytes = teardowns.ownAsync(
      await MediaStackComposition.openBytes(directory: null, routed: false),
      (store) => store.close(),
      what: 'the bytes store',
      afterDependents: true,
    );
    final stores = await AppStores.load(storage, teardowns);
    final media = await MediaStackComposition.startDecoders(
      teardowns: teardowns,
      tuning: tuning,
      trace: trace,
      bytes: bytes,
      cacheDirectory: () async => null,
      frameTextures: false,
      lottieWorkers: 1,
      startLottie:
          ({
            required clock,
            required memoryPressure,
            textures,
            cacheDirectory,
            bytesStore,
          }) async => null,
      startVideo: ({required clock, required memoryPressure, textures}) async =>
          null,
    );
    final giphy = PacksComposition.giphy(
      apiKey: giphyClient == null ? '' : 'test-key',
      client: giphyClient,
      bytes: bytes,
      teardowns: teardowns,
    );
    final autoDownload = teardowns.own(
      MediaStackComposition.autoDownload(FakeDeviceSignals()),
      (policy) => policy.dispose(),
    );
    final server = teardowns.own(
      ChatServer$Fake(seed: BundledAccount.seed()),
      (server) => server.dispose(),
    );
    serve?.call(server.requests);
    final account = teardowns.own(
      AccountLibrary$Fake(server),
      (account) => account.dispose(),
    );
    final known = teardowns.own(
      KnownContent(
        held: stores.heldContent,
        corpus: corpus,
        giphy: giphy?.giphy,
      )..follow(account, account: 'demo'),
      (known) => known.dispose(),
    );
    final files = PacksComposition.files(
      bytes: bytes,
      known: known,
      teardowns: teardowns,
    );
    final library = teardowns.ownAsync(
      DeviceLibrary(),
      (library) => library.dispose(),
      what: 'the device library',
    );
    final editFiles = EditFiles.memory();
    final pipeline = MediaPipelineComposition.compose(
      teardowns: teardowns,
      deviceLibrary: library,
      bytes: bytes,
      bytesClient: giphy?.bytesClient,
      decoders: media.decoders,
      giphy: giphy?.giphy,
      known: known,
      files: files,
      edits: editFiles,
    );
    final opened = MediaStackComposition.openAssets(
      teardowns: teardowns,
      start: _start,
      pipeline: pipeline.pipeline,
      stack: media,
      autoDownload: autoDownload,
      tracked: null,
    );
    final glyphs = MediaStackComposition.probeGlyphs(
      teardowns: teardowns,
      start: _start,
      glyphs: [for (final entry in catalog.entries) entry.base.sequence],
      storage: storage,
      clock: opened.assets.clock,
      fontsReady: opened.fontsReady,
      cache: () => (cache: null, artVersion: null),
      artVersion: const AppConfig().emojiArtVersion,
      diskCache: false,
    );
    final emoji = PacksComposition.emoji(
      teardowns: teardowns,
      catalog: catalog,
      keywords: keywords,
      loader: loader,
      recents: stores.recents,
      preferences: stores.preferences,
      glyphSupport: glyphs.probe,
      languages: const ['en'],
      known: known,
    );
    final sources = await PacksComposition.panel(
      teardowns: teardowns,
      server: account,
      held: stores.heldContent,
      library: stores.library,
      seed: stores.packSeed,
      corpus: corpus,
      giphy: giphy?.giphy,
      known: known,
      emojiSource: emoji.source,
    );
    if (asksForPacks) {
      final packs = sources.packs.load();
      if (serve == null) await packs;
    }
    final panel = PacksComposition.content(
      catalog: catalog,
      emoji: emoji,
      sources: sources,
      giphy: giphy?.giphy,
      previews: teardowns.own(
        ContentPreviewController(library: stores.library),
        (previews) => previews.dispose(),
      ),
      recents: stores.recents,
      library: stores.library,
      preferences: stores.preferences,
      keyboardHeights: stores.keyboardHeights,
      dockWidths: stores.dockWidths,
      assets: opened.assets,
      media: media,
      glyphs: glyphs,
      trace: trace,
    );
    final edits = AttachEdits(
      storage: storage,
      directory: editFiles,
      sent: () async => const {},
    );
    final clipboard = FakeRichClipboard();
    final editor = EditorDependencies(
      edits: edits,
      sent: AttachSentEdits(
        storage: storage,
        files: edits.files,
        encoder: FakePixelEncoder(),
      ),
      kept: stores.keptEdits,
      moving: MovingContentSource(
        fetcher: pipeline.fetcher,
        startLottie: _noEngine,
        startVideo: _noEngine,
      ),
      panel: panel,
      clipboard: clipboard,
    );
    // The panel's sections, loaded as the app loads them behind its first
    // frame.
    final page = panel.emoji.collections;
    unawaited(
      Future.wait([
        for (final collection in page.collections.value)
          page.load(collection.id),
      ]),
    );
    return TestComposer._(
      teardowns,
      accountPacks: sources.packs,
      composer: ComposerDependencies(
        panel: panel,
        mentions: MentionDirectory$Fake(BundledAccount.seed()),
        clipboard: clipboard,
      ),
      attach: AttachDependencies(
        library: library,
        captures: CaptureCache(store: bytes),
        saver: FakeMediaSaver(),
        options: storage,
        samplesGlass: tuning.sheetSamplesGlass,
        emoji: panel.emoji,
        recents: panel.recents,
        keyboardHeights: panel.keyboardHeights,
        editor: editor,
        filePictures: LocalFilePictures(OutgoingMedia()),
        openSentHistory: ({required monthOf}) => SentDocumentHistory(
          cache: FakeMessageCache(),
          user: () => null,
          rowOf: const ChatMessageCacheCodec().decode,
          pathOf: (_) async => null,
          monthOf: monthOf,
        ),
      ),
      assets: opened.assets,
      drafts: stores.drafts,
    );
  }

  static Future<Never> _noEngine() async => throw UnsupportedError('No engine');

  static Future<void> _start(
    String what,
    Future<void> Function() work, {
    bool afterFirstFrame = false,
    bool closeWaits = false,
  }) => work();
}
