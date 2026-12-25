import 'dart:async';
import 'dart:collection' show UnmodifiableMapView;

import 'package:account_cache_drift/account_cache_drift.dart'
    show DriftMessageCache, DriftSyncStore;
import 'package:attach_sheet/attach_sheet.dart'
    show AttachPreparation, AttachSentEdits, AttachWorkFiles;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatListLocalChange;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_chat_history.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_media_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/presence_source_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source_fake.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_chat_filter_writer.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_chat_state_writer.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_message_changes.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/observed_backend_transport.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/presence_source_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/supabase_backend_transport.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/sync_source_supabase.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_kind.dart';
import 'package:chat_scroll_view_example/src/common/platform/database.dart';
import 'package:chat_scroll_view_example/src/common/storage/database.dart';
import 'package:chat_scroll_view_example/src/common/strings/demo_chrome_strings.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_presence.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/connection_status.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/chat_state_writer.dart';
import 'package:chat_scroll_view_example/src/feature/app/controller/frame_rate_boost.dart';
import 'package:chat_scroll_view_example/src/feature/app/controller/pre_ime_back.dart';
import 'package:chat_scroll_view_example/src/feature/app/data/app_stores.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_filter_writer.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/chat_draft_store.dart'
    as draft_store
    show ChatDraft;
import 'package:chat_scroll_view_example/src/feature/contacts/data/contact_writer.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/journal_store.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/app_migrator.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/controller_observer.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/error_log.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_context.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_metrics.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/listener_errors.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/lab_media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/outbox_debug_actions.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/save_debug_actions.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/pointer_tape.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/editor_content.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/attach_edits.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/demo_pictures.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/moving_content.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/controller/scrolling_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/controller/system_reduced_motion.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/emoji_glyph_probe.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_setup.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_stack_setup.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/account_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_prompt.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notify_settings_server.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/demo_sent_edits.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outbox_setup.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/packs_setup.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/widget/demo_wallpaper.dart';
import 'package:chat_ui/chat_ui.dart' show NotificationStringsWords;
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart'
    as summary
    show ChatDraft, ChatKind;
import 'package:content_model/content_model.dart' hide ChatDraft, ChatKind;
import 'package:control/control.dart';
import 'package:emoji_catalog_pack/emoji_catalog_pack.dart'
    show EmojiCatalogPackAssets, EmojiCatalogStructure;
import 'package:emoji_data/emoji_data.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show PaintingBinding;
import 'package:glyph_atlas/glyph_atlas.dart';
import 'package:http_bytes_cache/http_bytes_cache.dart' show BytesDiagnostics;
import 'package:kv_shared_preferences/kv_shared_preferences.dart';
import 'package:l/l.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx_capture/mpx_capture.dart'
    show CaptureCache, PlatformPixelEncoder;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart' show EditFiles;
import 'package:mpx_library/mpx_library.dart';
import 'package:panel_pages/panel_pages.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Initializes the app and returns its [Dependencies].
///
/// Runs the steps in order, each over the container the earlier ones filled:
/// first the process's own steps when [environment] owns the process, then
/// the app's. Each step registers what it makes on the run's teardowns as it
/// makes it. A step that throws ends the run: what the steps before it made
/// is freed, in reverse, and the failure is rethrown, naming the step, once
/// every close has settled. On success the teardowns are what
/// [Dependencies.dispose] frees.
///
/// Every await of a step delays the first frame, so a step awaits only what
/// the first frame needs; the rest is started behind it
/// ([InitializationContext.start]) and its readiness kept in
/// [Dependencies.startedWork].
///
/// [beforeStep] is called with each step's name before it runs; a test
/// throws from it to fail the run at that step. [beforeStarted] is awaited
/// before each started work runs; a test holds or fails the work there.
Future<Dependencies> $initializeDependencies({
  InitializationEnvironment environment = const InitializationEnvironment(),
  void Function(int progress, String message)? onProgress,
  @visibleForTesting void Function(String step)? beforeStep,
  @visibleForTesting Future<void> Function(String work)? beforeStarted,
}) async {
  final dependencies = Dependencies();
  final context = InitializationContext(
    environment,
    beforeStarted: beforeStarted,
  );
  final steps = <String, _InitializationStep>{
    if (environment.ownsProcess) ..._processSteps,
    ..._dependencySteps,
  };
  final totalSteps = steps.length;
  var currentStep = 0;
  final stepMetrics = <InitializationStepMetric>[];
  final overall = Stopwatch()..start();
  for (final step in steps.entries) {
    final stepWatch = Stopwatch()..start();
    try {
      currentStep++;
      final percent = (currentStep * 100 ~/ totalSteps).clamp(0, 100);
      onProgress?.call(percent, step.key);
      l.v6(
        'Initialization '
        '| ${currentStep.toString().padLeft(2, '0')}/'
        '${totalSteps.toString().padLeft(2, '0')} '
        '($percent%) | "${step.key}"',
      );
      beforeStep?.call(step.key);
      await step.value(dependencies, context);
      stepWatch.stop();
      stepMetrics.add(
        InitializationStepMetric(name: step.key, elapsed: stepWatch.elapsed),
      );
      l.v6(
        'Initialization | benchmark | "${step.key}" | '
        '${stepWatch.elapsedMilliseconds} ms',
      );
    } on Object catch (error, stackTrace) {
      stepWatch.stop();
      l.e('Initialization failed at step "${step.key}": $error', stackTrace);
      // A failed start must not leave a lifecycle listener or a pressure
      // signal behind: everything made so far is freed before the error
      // goes up.
      await context.teardowns.unwind();
      Error.throwWithStackTrace(
        InitializationStepError(step: step.key, error: error),
        stackTrace,
      );
    }
  }
  overall.stop();
  l.v6(
    'Initialization | benchmark | total | ${overall.elapsedMilliseconds} ms',
  );
  dependencies
    ..teardowns = context.teardowns
    ..startedWork = UnmodifiableMapView(context.started)
    ..initializationMetrics = InitializationMetrics(
      steps: List.unmodifiable(stepMetrics),
      completedAt: DateTime.now(),
    );
  return dependencies;
}

/// A step of the initialization failed: [step] names it, [error] is why.
final class InitializationStepError extends Error {
  /// The failure of [step] with [error].
  InitializationStepError({required this.step, required this.error});

  /// The step's name, as the steps declare it.
  final String step;

  /// What the step threw.
  final Object error;

  @override
  String toString() => 'Initialization failed at step "$step": $error';
}

typedef _InitializationStep =
    FutureOr<void> Function(
      Dependencies dependencies,
      InitializationContext context,
    );

// What only the process's start sets: process-wide policies a test leaves as
// the test binding set them. Errors first, so every later failure is logged
// in full.
final Map<String, _InitializationStep> _processSteps =
    <String, _InitializationStep>{
      'Route errors to the log': (_, _) => logEveryError(),
      // Before anything that notifies exists: the packages leave the policy
      // to the host.
      'Report listener errors': (_, _) => reportListenerErrors(),
      'Observe controllers': (_, _) {
        Controller.observer = const ControllerObserver();
      },
      'Install the input hooks': (_, _) {
        if (DemoConfig.scrollLab) ScrollLab.install();
        FrameRateBoost.install();
        // In a browser a right-click opens the browser's own menu over the
        // app's (message menus, the composer's, the panel's) unless the app
        // takes it over.
        if (kIsWeb) unawaited(BrowserContextMenu.disableContextMenu());
        bindExamplePreImeBack(
          onBack: DemoConfig.scrollLab
              ? () => PointerTape.note(TapeSystemEvent.backPreIme)
              : null,
        );
      },
    };

// The order is the dependency order: each step reads what the ones above it
// made. Each step's comment says why the first frame waits for it
// (awaited) or what waits for it instead (started behind the first frame).
final Map<String, _InitializationStep>
_dependencySteps = <String, _InitializationStep>{
  // First, so every later step's events are in it. Not awaited: the
  // journal records at once over a store that opens behind it (lines wait
  // in memory meanwhile). What the previous run kept is restored after the
  // first frame: parsing up to the cap's 20 MiB runs on this isolate; the
  // logs page shows what is there when opened.
  'Open the diagnostics journal': (dependencies, context) {
    dependencies.journal = context.environment.ownsProcess
        ? _openProcessJournal(context)
        : context.teardowns.own(
            DiagnosticsJournal.memory(),
            (journal) => journal.dispose(),
          );
  },
  // Started: the catalogue's asset is read, and in the process's own start
  // parsed on another isolate, while the steps below wait on the disk;
  // "Load the emoji catalogue" takes the future. Parsed here, on this
  // isolate, it would cost the first frame the same wherever it ran.
  'Start reading the emoji catalogue': (_, context) {
    final environment = context.environment;
    final load = environment.assetLoader ?? rootBundle.loadString;
    context.emojiLoader = EmojiCatalogLoader(load);
    // A failure is the catalogue step's to throw; until then nothing
    // listens, and an early failure must not be reported as uncaught.
    context.emojiStructure = load(EmojiCatalogPackAssets.structure).then(
      (source) => environment.ownsProcess
          // A test's frames run on fake time, which an isolate's
          // answer never reaches; it parses here.
          ? compute(EmojiCatalogStructure.decode, source)
          : EmojiCatalogStructure.decode(source),
    )..ignore();
  },
  // Awaited: the first screen (the chat list) reads the account cache, and
  // every store below writes into this database. In memory under a test
  // and with the disk tiers off, else a file in the app's database folder
  // (the browser's storage on the web). Its first query opens it and makes
  // or migrates its schema; a failed migration of the app's own tables
  // fails this step, one of the account cache's tables drops all of them:
  // messages, chat list and sync state (they refill from the server).
  'Connect to database': (dependencies, context) async {
    final environment = context.environment;
    void dropped(int from, int to, Object? error, StackTrace? stackTrace) =>
        l.w(
          'The account cache at schema $from was dropped for $to: '
          '${error ?? 'no step keeps it'}',
          stackTrace,
        );
    final database = switch (environment.databaseDirectory) {
      final directory? when environment.diskCache => Database.lazy(
        path: switch (await directory()) {
          final folder? => '$folder/${Database.defaultName}.sqlite',
          null => null,
        },
        onAccountCacheDropped: dropped,
      ),
      _ => Database.memory(onAccountCacheDropped: dropped),
    };
    dependencies.database = context.teardowns.ownAsync(
      database,
      (database) => database.close(),
      what: 'the app database',
      // The message cache and the catch-up write into it to the end.
      afterDependents: true,
    );
    await database.refresh();
    dependencies.messageCache = DriftMessageCache(database);
  },
  // Started after the first frame: nothing reads the shrink's result, a
  // weekly vacuum of a large file takes seconds, and the database
  // serialises its statements, so begun now it would hold the first
  // screen's reads behind it. Its close waits for it. The
  // message cache grows with every chat read; it is held to a number of
  // messages, the least recently changed chats cleared first. The rest of
  // the account cache (the chat list, one summary per chat, and the sync
  // state) is not trimmed: it is small, and a chat cleared here keeps its row
  // in the list. The file is rewritten without its free pages once a week.
  'Shrink database': (dependencies, context) {
    final database = dependencies.database;
    unawaited(
      context.start(
        'the database shrink',
        afterFirstFrame: true,
        closeWaits: true,
        () async {
          await DriftMessageCache(
            database,
          ).trim(maxMessages: _maxCachedMessages);
          if (await database.vacuumIfDue(now: DateTime.now())) {
            l.i('The app database was vacuumed');
          }
        },
      ),
    );
  },
  // Awaited: a migration moves what the steps below read (stores, files),
  // and an up-to-date launch, all but the first of a version, is one read of
  // the database's values. Once per app version, keyed by the version the
  // database holds. The first launch with the app database deletes the
  // message cache file of the builds before it (disposable, and nothing
  // reads it any more).
  'Migrate app from previous version': (dependencies, context) async {
    final cacheDirectory = context.environment.cacheDirectory;
    await AppMigrator.migrate(
      dependencies.database,
      deleteLegacyStores: () async => $deleteDatabase(
        'message_cache',
        path: switch (await cacheDirectory?.call('message_cache')) {
          final folder? => '$folder/messages.sqlite',
          null => null,
        },
      ),
    );
  },
  // Awaited, only with CHAT_SOURCE=backend: the account sync and the backend
  // chats take the client synchronously. It reads the stored session from
  // the device; refreshing it over the network runs behind, in the client.
  'Connect the backend': (_, _) async {
    if (DemoConfig.chatSource != 'backend') return;
    await Supabase.initialize(
      url: DemoConfig.supabaseUrl,
      publishableKey: DemoConfig.supabasePublishableKey,
    );
  },
  // Awaited: the media pipeline, the decoders' frame cache, the outbox and
  // the wallpaper take the store synchronously.
  'Open the bytes store': (_, context) async {
    final environment = context.environment;
    if (!environment.diskCache) {
      l.i(
        'Disk caches are off (--dart-define=DISK_CACHE=false): glyph '
        'pages, Lottie frames and Giphy files are kept in memory only',
      );
    }
    context.bytes = context.teardowns.ownAsync(
      await MediaStackSetup.openBytes(
        directory: await _cacheDirectory(environment, 'http_bytes'),
        routed: environment.ownsProcess,
      ),
      (store) => store.close(),
      what: 'the bytes store',
      // Its last writes land before it closes.
      afterDependents: true,
    );
  },
  // Awaited: the first frame shows what they hold (preferences, the sizes
  // remembered for the keyboard and the dock, drafts), and the demo server
  // and the packs seed below are read from them.
  'Load the stores': (dependencies, context) async {
    final storage = dependencies.keyValueStore =
        context.environment.keyValueStore ??
        await SharedPreferencesKeyValueStore.open();
    final stores = await AppStores.load(
      storage,
      context.teardowns,
      peerReadDelay: context.environment.peerReadDelay,
    );
    dependencies
      ..recents = stores.recents
      ..library = stores.library
      ..preferences = stores.preferences
      ..keyboardHeights = stores.keyboardHeights
      ..dockWidths = stores.dockWidths
      ..largeEmoji = stores.largeEmoji
      ..messageCorners = stores.messageCorners
      ..lastSeen = stores.lastSeen
      ..archiveHidden = stores.archiveHidden
      ..archiveHint = stores.archiveHint
      ..swipeAction = stores.swipeAction
      ..keptEdits = stores.keptEdits
      ..centerBands = stores.centerBands
      ..drafts = stores.drafts
      ..clipboard = context.environment.clipboard;
    context
      ..chatServer = stores.chatServer
      ..packSeed = stores.packSeed;
  },
  // Awaited: the pipeline's decoder registry is built from what starts here,
  // synchronously, and a kind registered later would leave the media it was
  // asked for meanwhile at its placeholder. The memory pressure is shared
  // with the glyph atlas. The texture host
  // (ADR 043) is behind its switch: off, or where the platform has none,
  // there is no pool and every playing asset keeps its page slot. The
  // decoders write into its textures, so it exists before them, and it
  // outlives the scope, giving its idle textures back on memory pressure
  // through it.
  'Start the media decoders': (dependencies, context) async {
    final teardowns = context.teardowns;
    final memoryPressure = dependencies.memoryPressure = teardowns.own(
      SystemMemoryPressure(),
      (pressure) => pressure.dispose(),
    );
    final clock = context.clock = teardowns.own(
      PlaybackClock(),
      (clock) => clock.dispose(),
    );
    final scrolling = dependencies.scrolling = teardowns.own(
      ScrollingSurfaces(),
      (scrolling) => scrolling.dispose(),
    );
    final platformTextureHost = DemoConfig.frameTextures
        ? PlatformFrameTextureHost.forPlatform()
        : null;
    // The lab counts the textures made while a surface scrolls.
    final textureHost = DemoConfig.scrollLab && platformTextureHost != null
        ? ScrollLab.textureHost = LabTextureHost(platformTextureHost, scrolling)
        : platformTextureHost;
    final textures = context.textures = switch (textureHost) {
      final host? => teardowns.own<FrameTexturePool>(
        FrameTexturePool(host: host, scrolling: scrolling),
        (pool) => pool.dispose(),
      ),
      null => null,
    };
    if (DemoConfig.scrollLab) {
      ScrollLab.texturePool = textures;
      LabMediaTrace.pool = textures;
    }
    final environment = context.environment;
    // Each is probed by starting its engine. None (no library here)
    // leaves its content at its placeholder. Closed after the scope and
    // the pipeline: dropping their entries frees what the decoder made.
    final lottie = context.lottiePlayback = await environment.startLottie(
      clock: clock,
      memoryPressure: memoryPressure,
      textures: textures,
      cacheDirectory: switch (await _cacheDirectory(environment, 'media')) {
        final root? => '$root/lottie_frames',
        null => null,
      },
      bytesStore: context.bytes,
    );
    if (lottie != null) {
      teardowns.ownAsync(
        lottie,
        (playback) => playback.close(),
        what: 'the Lottie playback',
      );
    }
    final video = context.videoPlayback = await environment.startVideo(
      clock: clock,
      memoryPressure: memoryPressure,
      textures: textures,
    );
    if (video != null) {
      teardowns.ownAsync(
        video,
        (playback) => playback.close(),
        what: 'the video playback',
      );
    }
    context.decoders = MediaStackSetup.decoders(lottie: lottie, video: video);
  },
  // Awaited (a stored list, no network): the pipeline and the panel's
  // sources take them synchronously. Content that is not bundled: the local
  // corpus, and Giphy, only with a key.
  'Load the corpus and Giphy': (dependencies, context) async {
    final environment = context.environment;
    dependencies.corpus = environment.corpus ?? await PacksSetup.corpus();
    final giphy = PacksSetup.giphy(
      apiKey: environment.giphyApiKey,
      client: environment.giphyHttpClient,
      bytes: context.bytes,
      teardowns: context.teardowns,
    );
    dependencies.giphy = giphy?.giphy;
    context.bytesClient = giphy?.bytesClient;
  },
  // What the media reads of the device: the network class the
  // auto-download policy weighs, and the app's visibility the pause
  // policies and the engine read.
  'Follow the device': (dependencies, context) {
    final teardowns = context.teardowns;
    final signals = context.signals =
        context.environment.deviceSignals ??
        teardowns.own<IDeviceSignals>(
          DeviceSignals(),
          (signals) => signals.dispose(),
        );
    final policy = teardowns.own(
      MediaStackSetup.autoDownload(signals),
      (policy) => policy.dispose(),
    );
    // An SVG document's preview is drawn only from bytes already here:
    // its tag never downloads (the user's download of the file still
    // does).
    dependencies.autoDownload = SvgDocumentPreview.localOnly(policy);
    context.lifecycle = teardowns.own(
      WidgetsPlaybackLifecycleSource(),
      (source) => source.dispose(),
    );
  },
  // Awaited: only the folder's name, which the pipeline reads the edited
  // photos of the first frame's messages from; it is made with the first
  // edit. Beside the app database, whose folder the platform keeps: the disk
  // caches' may be purged under a draft. Without one, as without the database
  // that names the files, nothing is edited.
  'Place the edits': (dependencies, context) async {
    final environment = context.environment;
    final folder = environment.diskCache
        ? await environment.databaseDirectory?.call()
        : null;
    context
      ..keepsEdits = folder != null
      ..editFiles = switch (folder) {
        final folder? => EditFiles.directory('$folder/attach_edits'),
        null => EditFiles.memory(),
      };
  },
  'Compose the media pipeline': (dependencies, context) {
    final teardowns = context.teardowns;
    // The device library for the attach sheet's Gallery, made on its
    // first use; its thumbnails go through the pipeline.
    final deviceLibrary = dependencies.deviceLibrary = teardowns.own(
      DeviceLibrary(make: context.environment.mediaLibrary),
      (library) => library.dispose(),
    );
    final media = MediaPipelineSetup.compose(
      teardowns: teardowns,
      deviceLibrary: deviceLibrary,
      bytes: context.bytes,
      bytesClient: context.bytesClient,
      decoders: context.decoders,
      giphy: dependencies.giphy,
      corpus: dependencies.corpus,
      edits: context.editFiles,
      created: dependencies.keptEdits.value.stickers,
    );
    dependencies
      ..sentDocuments = media.sentDocuments
      ..movingContent = MovingContentSource(
        fetcher: media.fetcher,
        startLottie: context.environment.startLottieEngine,
        startVideo: context.environment.startVideoEngine,
      )
      ..warmPreviews = media.pipeline.warmPreviews
      ..captureCache = CaptureCache(store: context.bytes);
    context
      ..outgoingMedia = media.outgoingMedia
      ..pipeline = media.pipeline;
  },
  // Awaited: it restores the sends a previous run left pending, which the
  // first frame's rows show, and account sync follows it. Before the asset
  // cache: a cell's status control shows the engine's uploads through the
  // scope's tracked transfers.
  'Open the outbox': (dependencies, context) async {
    // Before the engine: its jobs write at once.
    context.workStartedAt = DateTime.now();
    final environment = context.environment;
    final outbox = await OutboxSetup.open(
      teardowns: context.teardowns,
      storage: dependencies.keyValueStore,
      server: context.chatServer,
      bytes: context.bytes,
      deviceLibrary: dependencies.deviceLibrary,
      outgoingMedia: context.outgoingMedia,
      lifecycle: context.lifecycle,
      network: context.signals.network,
      transfers: environment.outboxTransfers,
      // The journal is the outbox's truth, not a cache: the disk switch
      // leaves it on disk.
      directory: switch (environment.cacheDirectory) {
        final directory? => await directory('transfers'),
        null => null,
      },
      edits: context.editFiles,
      sentEdits: context.sentEdits.future,
    );
    dependencies
      ..outbox = outbox.outbox
      ..transfers = outbox.transfers
      ..uploadTransport = outbox.uploadTransport;
    context
      ..outboxTransfers = outbox.outboxTransfers
      ..envelope = outbox.envelope
      ..networkCut = outbox.networkCut
      ..sentFiles = outbox.sentFiles
      ..trackedTransfers = outbox.tracked;
  },
  // Beside the outbox: what was sent names its files too, and so do the
  // pictures the app keeps for itself. The sweep of the
  // files nothing names is started after the first frame, as nothing waits
  // for it: it lists a folder and, only when that holds something, reads the
  // drafts and the journal.
  'Open the edits': (dependencies, context) {
    final outbox = dependencies.outbox;
    late final DemoSentEdits sent;
    final edits = dependencies.attachEdits = AttachEdits(
      storage: dependencies.keyValueStore,
      directory: context.editFiles,
      isAvailable: context.keepsEdits,
      sent: () async => {
        ...await sent.files(),
        ...await dependencies.keptEdits.files(),
      },
    );
    final kept = outbox.sentEdits = AttachSentEdits(
      storage: dependencies.keyValueStore,
      files: edits.files,
      encoder: const PlatformPixelEncoder(),
      library: () => dependencies.deviceLibrary.library,
      capturedFile: AttachPreparation.capturedIn(dependencies.captureCache),
      entityPicture: EditorPictures(dependencies).still,
    );
    context.sentEdits.complete(kept);
    sent = DemoSentEdits(
      transfers: context.outboxTransfers,
      server: outbox.server,
      media: outbox.media,
      kept: kept,
    );
    context.teardowns.addAsync('the sent edits', sent.follow().cancel);
    dependencies.pictures = context.teardowns.own(
      DemoPictures(dependencies),
      (pictures) => pictures.dispose(),
    );
    outbox.onEditFilesLetGo = (files) => unawaited(edits.files.letGo(files));
    unawaited(
      context.start(
        "the edits' sweep",
        afterFirstFrame: true,
        closeWaits: true,
        edits.sweep,
      ),
    );
    // The same for the cache's work folders: the prepared files of what was
    // sent, and the excerpts of a chosen quality, which nothing names.
    Future<AttachWorkFiles> work(String name) async => AttachWorkFiles(
      await _cacheDirectory(context.environment, name) ?? '',
      startedAt: context.workStartedAt,
    );
    unawaited(
      context.start(
        "the prepared files' sweep",
        afterFirstFrame: true,
        closeWaits: true,
        () async => (await work('attach')).sweep(
          // The drafts first: one that is sent meanwhile is in a job before it
          // is gone.
          () async => {
            ...await edits.draftedPaths(),
            ...await sent.workFiles(context.sentFiles),
          },
        ),
      ),
    );
    unawaited(
      context.start(
        "the excerpts' sweep",
        afterFirstFrame: true,
        () async => (await work('excerpts')).sweep(),
      ),
    );
  },
  // Beside the outbox: the network cut its engine reads cuts the status's
  // network too. The lab's silent-server switch keeps the device's network
  // and stops the demo server answering: the status reads connecting.
  'Follow the connection': (dependencies, context) {
    final teardowns = context.teardowns;
    final serverSilent = context.serverSilent = teardowns.own(
      ValueNotifier<bool>(false),
      (silent) => silent.dispose(),
    );
    dependencies.connection = teardowns.own(
      DemoConnection(
        network: context.signals.network,
        cut: context.networkCut,
        serverSilent: serverSilent,
        grace: AppPlatformPolicy.current().connectionGrace,
        // Account sync shows Updating for its own differences.
        actsCatchUp: !context.environment.accountSync,
      ),
      (connection) => connection.dispose(),
    );
  },
  // Awaited: the first screen's chat list is the sync's, read from the
  // device, and a cache another log filled must be dropped before it reads
  // it (local reads only). The network part, the launch's difference and
  // the live feed, is started by `sync.start` and lands behind the first
  // frame; the status shows Updating meanwhile. Account sync: the engine
  // over the app database's account cache (the
  // disposal group: rows, chat list, cursor), the chat list from the device
  // first, and the outbox's receipts. The log is the backend's with
  // CHAT_SOURCE=backend (its Realtime feed, the session's user), else the
  // demo server's in-process one. The app's visibility is the engine's
  // foreground and the live feed's resubscribe its reconnect. A cache
  // filled from another log is dropped first.
  'Sync the account': (dependencies, context) async {
    if (!context.environment.accountSync) {
      dependencies
        ..accountSync = null
        ..backendSync = null
        ..chatFilters = null
        ..contacts = null
        ..presence = null
        ..demoPresence = null;
      return;
    }
    final store = DriftSyncStore(dependencies.database);
    final AccountSync sync;
    if (DemoConfig.chatSource == 'backend') {
      sync = await _backendSync(dependencies, context, store);
    } else {
      dependencies.backendSync = null;
      sync = await _demoSync(dependencies, context, store);
    }
    dependencies.accountSync = sync;
    dependencies.outbox.followSync(sync.engine, sync.receipts);
    // The launch's count cutoff: the larger one on a network the user does
    // not pay for by the byte.
    sync.start(onWifi: context.signals.network.value == NetworkClass.unmetered);
    // Presence beside it, shown from the start when the app is in front:
    // its first heartbeat and requests go out behind the first frame.
    dependencies.presence?.start();
  },
  // The message notifications beside the account's sync and presence. The
  // platform's plugin, its channels and the backend's settings read are
  // started, not awaited; the tap that launched the app and the answers
  // given while it was not running are read after the first frame. Only
  // the settings store's read is awaited: it decides what the first
  // commits notify, and it is one key-value read.
  'Show the notifications': (dependencies, context) async {
    final teardowns = context.teardowns;
    final policy = AppPlatformPolicy.current().notificationPolicy;
    final platform = context.environment.notifications(
      strings: NotificationStringsWords.of(demoChromeStrings),
      policy: policy,
      store: dependencies.keyValueStore,
      envelope: context.envelope,
    );
    dependencies
      ..notificationAccess = platform.access
      ..notificationPrompt = switch (platform.access) {
        final access? when platform.asksAtStart => NotificationPrompt(
          access: access,
          store: dependencies.keyValueStore,
          explainsRefusals: platform.explainsRefusals,
        ),
        _ => null,
      };
    unawaited(context.start('the notifications plugin', platform.start));
    unawaited(
      context.start(
        'the notification launch',
        afterFirstFrame: true,
        platform.afterFirstFrame,
      ),
    );
    final sync = dependencies.accountSync;
    if (sync == null) {
      teardowns.add(platform.dispose);
      dependencies
        ..notificationSettings = null
        ..notifications = null;
      return;
    }
    final settings = teardowns.own<NotificationSettingsStore>(
      await NotificationSettingsStore.load(
        dependencies.keyValueStore,
        defaults: policy.defaults,
      ),
      (settings) => settings.dispose(),
    );
    dependencies.notificationSettings = settings;
    if (switch ((sync.log, dependencies.backendSync)) {
          (final log?, _) => DemoNotifySettingsServer(log),
          (null, final backend?) => BackendNotifySettingsServer(
            backend.transport,
          ),
          (null, null) => null,
        }
        case final server?) {
      settings.connect(server);
    }
    final outbox = dependencies.outbox;
    final notifications = teardowns.own<AccountNotifications>(
      AccountNotifications(
        platform: platform,
        policy: policy,
        settings: settings,
        engine: sync.engine,
        chats: () => sync.chatList.value,
        opens: dependencies.chatOpens,
        reply: (chat, text) => outbox.chat(chat.value).sendText(text),
        // The list shows the read at once (its counter drops before the
        // server answers), as a read in the open chat does.
        read: (chat, upTo) {
          outbox.chat(chat.value).markRead(upTo);
          sync.localChanges.put(chat, ChatListLocalChange.readUpTo(upTo));
        },
      ),
      (notifications) => notifications.dispose(),
    );
    dependencies.notifications = notifications;
    notifications.start();
  },
  // Its budgets follow the memory the platform grants the app (the
  // chat's preset: a quarter of a phone's memory class for stills), read
  // once the scope exists; the web and a platform that tells nothing
  // keep fixed ones.
  'Open the asset cache': (dependencies, context) {
    final teardowns = context.teardowns;
    // Whether the fonts that draw emoji as text are there: on the web the
    // emoji font downloads, and the grid shows placeholders, not
    // missing-glyph boxes, until it is (set once the probe's wait ends).
    final glyphFontsReady = context.glyphFontsReady = teardowns.own(
      ValueNotifier<bool>(!kIsWeb),
      (ready) => ready.dispose(),
    );
    final assets = dependencies.assets = teardowns.own(
      ContentAssetScope.withMedia(
        producer: context.pipeline,
        budgets: ContentAssetPresets.unreadChatBudgets,
        clock: context.clock,
        memoryPressure: dependencies.memoryPressure,
        systemFonts: PaintingBinding.instance.systemFonts,
        textGlyphsReady: glyphFontsReady,
        textures: context.textures,
        autoDownload: dependencies.autoDownload,
        tracked: context.trackedTransfers,
      ),
      // It leaves its texture pool to its owner.
      (scope) => scope.dispose(),
    );
    // The device's memory arrives over a channel; started, start-up does
    // not wait for it, and nothing is decoded yet when it lands.
    unawaited(
      context.start('the device memory read', () async {
        final memory = await DeviceMemory.read();
        if (teardowns.isClosed) return;
        assets.media.budgets = ContentAssetPresets.chatBudgets(
          appMemoryBytes: memory.appBytes,
          lowMemory: memory.lowRam,
        );
      }),
    );
  },
  // The pause policies (ADR 022): one object turns what the app and the
  // platform report into layers of the clock the chat and the panel
  // share. Dust and emoji alike stop when the app is hidden or
  // minimised, is covered by a dialog, or the switch says power is
  // short, and on desktop and the web when the window loses focus; a
  // phone's system sheet over the app (the shade, a permission dialog)
  // leaves them be. The switch is a stub: nothing here detects the
  // system's battery saver (the packages take no battery plugin). A host
  // feeds it from its own detection; here a test or a debug panel flips
  // it.
  'Follow the pause policies': (dependencies, context) {
    final teardowns = context.teardowns;
    final lowPower = dependencies.lowPower = teardowns.own(
      ValueNotifier<bool>(false),
      (value) => value.dispose(),
    );
    final reducedMotion = teardowns.own(
      SystemReducedMotion(),
      (setting) => setting.dispose(),
    );
    // Disposed first of the three: it clears the layers it set on the
    // clock.
    dependencies.activity = teardowns.own(
      PlaybackActivity(
        clock: dependencies.assets.clock,
        lifecycle: context.lifecycle,
        lowPower: lowPower,
        reducedMotion: reducedMotion,
      ),
      (activity) => activity.dispose(),
    );
  },
  // Awaited, the read started at the run's start: the chat screen's emoji
  // and sticker sources and the panel's pages below are built from the
  // catalogue synchronously. By now the read has mostly landed.
  'Load the emoji catalogue': (dependencies, context) async {
    dependencies
      ..catalog = EmojiCatalog(await context.emojiStructure)
      ..keywords = BundledKeywordSource(context.emojiLoader);
  },
  // The probe's verdicts and the atlas plan are over the same glyphs:
  // the catalogue's, unfiltered.
  'Probe the glyphs': (dependencies, context) {
    final environment = context.environment;
    final teardowns = context.teardowns;
    final probe = wireSystemEmojiGlyphProbe(
      glyphs: [
        for (final entry in dependencies.catalog.entries) entry.base.sequence,
      ],
      store: dependencies.keyValueStore,
    );
    teardowns.own(probe.probe, (probe) => probe.dispose());
    final glyphCache = environment.glyphCache();
    dependencies
      ..glyphProbe = probe.probe
      ..glyphBakeObserver = probe.bakeObserver
      ..glyphArtVersion = glyphCache.artVersion ?? probe.artVersion
      ..glyphCache = environment.diskCache ? glyphCache.cache : null;
    final assets = dependencies.assets;
    final webPass = kIsWeb
        ? teardowns.own(
            _webProbePass(
              probe.probe,
              isPaused: () => assets.clock.pausedLayers.contains(
                PlaybackPauseLayer.surfaceHidden,
              ),
            ),
            (pass) => pass.cancel(),
          )
        : null;
    // Started, the emoji font downloads while the app starts. Glyphs
    // drawn as text show once it came, or once the wait gave up (text
    // then, not placeholders for good): `glyphFontsReady` is the grid's
    // readiness. The web probe pass runs only over the font: without it
    // there is nothing to judge the glyphs by.
    unawaited(
      context.start('the emoji font wait', () async {
        final arrived = await probe.fontsSettled();
        if (teardowns.isClosed) return;
        context.glyphFontsReady.value = true;
        if (arrived && webPass != null) {
          unawaited(context.start('the web glyph probe pass', webPass.run));
        }
      }),
    );
  },
  // What the panel lists is a view that catches up with the store when
  // the panel opens and when search ends, not on every pick.
  'Make the emoji sources': (dependencies, context) {
    final teardowns = context.teardowns;
    final environment = context.environment;
    final loader = context.emojiLoader;
    final recentsShown = dependencies.recentsShown = teardowns.own(
      DeferredRecentsStore(dependencies.recents),
      (view) => view.dispose(),
    );
    dependencies
      ..emojiSource = teardowns.own(
        EmojiCollectionSource(
          catalog: dependencies.catalog,
          recents: recentsShown,
          preferences: dependencies.preferences,
          glyphSupport: dependencies.glyphProbe,
          keywords: dependencies.keywords,
          // The codes the pointer arrangement's tooltip shows.
          shortcodes: loader.shortcodes,
          // The recents hold the pack's emoji too, picked on the same
          // page.
          resolver: BundledPacks.resolver(),
          languages: environment.languages,
        ),
        (source) => source.dispose(),
      )
      ..emojiSearch = teardowns.own(
        EmojiSearchSource(
          catalog: dependencies.catalog,
          keywords: dependencies.keywords,
          languages: environment.languages,
          recents: recentsShown,
          preferences: dependencies.preferences,
          glyphSupport: dependencies.glyphProbe,
          shortcodes: loader.shortcodes,
        ),
        (source) => source.dispose(),
      );
  },
  // Awaited, in memory only: the shipped packs are installed in the library
  // and looked up, so a sticker the first chat shows is described at once.
  'Make the panel sources': (dependencies, context) async {
    final teardowns = context.teardowns;
    final panel = await PacksSetup.panel(
      teardowns: teardowns,
      library: dependencies.library,
      seed: context.packSeed,
      corpus: dependencies.corpus,
      giphy: dependencies.giphy,
      kept: dependencies.keptEdits,
      emojiSource: dependencies.emojiSource,
    );
    final previews = teardowns.own(
      ContentPreviewController(library: dependencies.library),
      (previews) => previews.dispose(),
    );
    if (DemoConfig.scrollLab) {
      // The lab's `preview_blur` switch: off, a preview's menu is over
      // the dim alone, the ceiling a blur is measured against.
      void applyBlur() =>
          previews.blursBackground = ScrollLab.previewBlur.value;
      applyBlur();
      ScrollLab.previewBlur.addListener(applyBlur);
      teardowns.add(() => ScrollLab.previewBlur.removeListener(applyBlur));
    }
    dependencies
      ..packs = panel.packs
      ..describe = panel.describe
      ..emojiPageSource = panel.emojiPageSource
      ..libraryShown = panel.libraryShown
      ..stickerPageSource = panel.stickerPageSource
      ..gifPageSource = panel.gifPageSource
      ..gifSearch = panel.gifSearch
      ..gifSuggestions = panel.gifSuggestions
      ..previews = previews;
  },
  // What is not local downloads through the engine's tracked transfers
  // before it is copied out. What the device holds outside the engine's
  // cache is read where it is: the user's outgoing items from the files
  // they went out as (else their sources), the sent documents from their
  // files, the bundled content from the bundle.
  'Start the saver': (dependencies, context) {
    final tracked = switch (dependencies.transfers?.tracked) {
      final engine? => ChatSaveWiring.withLocal(
        engine,
        sources: [
          // What an own item went out as before what it was picked as.
          context.sentFiles,
          context.outgoingMedia,
          dependencies.sentDocuments,
          ChatSaveWiring.bundled(
            bundle: rootBundle,
            pathOf: (key) => BundledPacks.of(key)?.assetPath,
          ),
        ],
      ),
      null => null,
    };
    dependencies
      ..localContent = tracked
      ..fileOpener =
          context.environment.fileOpener ?? PlatformFileOpener.create();
    final saver = dependencies.saver = context.environment.startSaver(
      transfers: tracked,
    );
    // Started after the first frame: what the saver may reach is a
    // diagnostics line, not a frame's input.
    unawaited(
      context.start(
        'the saver report',
        afterFirstFrame: true,
        () => ChatSaveWiring.report(saver, transfers: tracked != null),
      ),
    );
  },
  'Prepare the wallpaper artwork': (dependencies, context) {
    dependencies.wallpaperArtwork = DemoWallpaper.artworkOf(context.bytes);
  },
  // The debug panels' actions, made once so a kill asked for outlives
  // the panel; debug builds only, like the panels.
  'Install the lab tools': (dependencies, context) {
    final teardowns = context.teardowns;
    dependencies
      ..debugActions = kDebugMode
          ? teardowns.own<OutboxDebugActions>(
              OutboxDebugActions(
                serverSilent: context.serverSilent,
                engine: switch (dependencies.transfers) {
                  final transfers? => TransferDebugHooks.engine(
                    transfers,
                    cut: context.networkCut,
                    transport: dependencies.uploadTransport,
                  ),
                  null => null,
                },
              ),
              (actions) => actions.dispose(),
            )
          : null
      // A bundled photo to each destination, for the device checks.
      ..saveDebug = kDebugMode
          ? teardowns.own<SaveDebugActions>(
              SaveDebugActions(
                saver: dependencies.saver,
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
  },
  // Started after the first frame, once everything the collections read
  // exists: the panel is not open at the first frame, and building its
  // sections runs on this isolate. By its first open everything is in
  // memory, so it lays every section out at its size, not a row of
  // placeholders that then jumps; a section still loading shows its own
  // loading state.
  "Load the panel's collections": (dependencies, context) {
    final page = dependencies.emojiPageSource;
    unawaited(
      context.start("the panel's collections", afterFirstFrame: true, () async {
        await Future.wait([
          for (final collection in page.collections.value)
            page.load(collection.id),
        ]);
      }),
    );
  },
};

// The demo chats' account sync: the demo server's update log over the
// demo entries, its live feed down while the server link is.
Future<AccountSync> _demoSync(
  Dependencies dependencies,
  InitializationContext context,
  SyncStore store,
) async {
  await AccountCacheOwner.claim(
    dependencies.keyValueStore,
    store,
    AccountCacheOwner.demo,
  );
  // Each chat of the list ships its own history (DemoChatHistory): the
  // log lists how many messages and the newest, which the row previews, as
  // the chat that opens ends with it.
  final manifest = await CommentsDataSource.readManifest();
  final user = dependencies.outbox.sender;
  final now = DateTime.now().toUtc();
  final chats = <DemoSyncChat>[];
  final drafts = <String, summary.ChatDraft>{};
  // The archived ones after the others, older: the archive starts with
  // them (the demo's seed), one unread.
  for (final (index, entry) in [
    ...ChatListScreen.demoEntries,
    ...ChatListScreen.archivedDemoEntries,
  ].indexed) {
    final shipped = CommentsDataSource.demoChat(
      manifest,
      DemoChatHistory.of(entry.id, user: user),
      tailMedia: DemoMediaMessages.all,
    );
    chats.add(
      DemoSyncChat(
        id: entry.id,
        title: entry.title,
        kind: switch (entry.kind) {
          ChatKind.privateChat ||
          ChatKind.savedMessages => summary.ChatKind.direct,
          ChatKind.group => summary.ChatKind.group,
          ChatKind.channel => summary.ChatKind.channel,
        },
        // The demo's peers are users of their own, one per direct chat.
        peer: switch (entry.kind) {
          ChatKind.privateChat => UserId(DemoSyncChat.firstPeer + index),
          _ => null,
        },
        contact: ChatListScreen.demoContacts.contains(entry.id),
        bot: ChatListScreen.demoBots.contains(entry.id),
        shippedCount: shipped.shippedCount,
        newest: shipped.shippedNewest,
        // The entries' own order, newest first.
        date: now.subtract(Duration(hours: index + 1)),
      ),
    );
    shipped.dispose();
    // A draft kept on the device dates its chat from the first frame; one
    // that edits a message is not a draft of the list.
    if (await dependencies.drafts.read(WidgetChatScreen.demoChatKey(entry.id))
        case draft_store.ChatDraft(:final markdown, editing: null)
        when markdown.trim().isNotEmpty) {
      drafts[entry.id] = summary.ChatDraft(
        text: ChatBodyMarkdown.decodeDraft(markdown),
        date: now,
      );
    }
  }
  final log = context.teardowns.own(
    await DemoUpdateLog.load(
      server: context.chatServer,
      chats: chats,
      user: user,
      drafts: drafts,
      seedArchived: {
        for (final entry in ChatListScreen.archivedDemoEntries) entry.id,
      },
      seedUnread: const {ChatListScreen.archivedUnreadDemoEntry},
      reachable: dependencies.connection.serverReachable,
      store: dependencies.keyValueStore,
    ),
    (log) => log.dispose(),
  );
  // The chat list's commands (mark unread, mute, pin, archive, delete)
  // reach the demo server's account log through the outbox's action log.
  final outbox = dependencies.outbox;
  // The user's own media in the chats' newest messages comes from where it
  // was picked: told again now, the chat list's thumbs of it draw and warm
  // before any chat is opened.
  outbox.knowServerMedia([
    for (final chat in log.directory)
      if (context.chatServer.history(chat.id) case [..., final newest]) newest,
  ]);
  outbox.chatStateWriter = DemoLogChatStateWriter(
    log,
    cut: () => outbox.serverCut,
    latency: outbox.editLatency,
  );
  // The user's chat filters (folder tabs) go to the same log.
  dependencies.chatFilters = DemoLogChatFilterWriter(
    log,
    cut: () => outbox.serverCut,
  );
  // And the user's contacts.
  dependencies.contacts = DemoLogContactWriter(
    log,
    cut: () => outbox.serverCut,
  );
  // The composer's draft of a demo chat is the account's draft of it: the
  // row shows it, dates the chat by it, and a send clears it.
  final byKey = {
    for (final entry in [
      ...ChatListScreen.demoEntries,
      ...ChatListScreen.archivedDemoEntries,
    ])
      WidgetChatScreen.demoChatKey(entry.id): entry.id,
  };
  dependencies.drafts.onWrite = (key, draft) {
    if (byKey[key] case final chatId?) {
      log.putDraft(chatId, switch (draft) {
        draft_store.ChatDraft(:final markdown, editing: null) =>
          ChatBodyMarkdown.decodeDraft(markdown),
        _ => null,
      });
    }
  };
  context.teardowns.add(() => dependencies.drafts.onWrite = null);
  final sync = context.teardowns.own<AccountSync>(
    AccountSync(
      source: log,
      log: log,
      store: store,
      outbox: dependencies.outbox.outbox,
      connection: dependencies.connection.monitor,
      policy: AppPlatformPolicy.current().syncPolicy,
    ),
    (sync) => sync.dispose(),
  );
  if (!context.environment.presence) {
    dependencies
      ..presence = null
      ..demoPresence = null;
    return sync;
  }
  // The demo's presence: its peers type before they post, come and go as
  // the debug sheet drives them, and see the user as the privacy says.
  final presence = context.teardowns.own(
    DemoPresence(
      log: log,
      server: context.chatServer,
      self: DemoPresence.user,
      reachable: dependencies.connection.serverReachable,
    ),
    (presence) => presence.dispose(),
  );
  dependencies
    ..demoPresence = presence
    ..lastSeen.publishTo(presence.setPrivacy);
  dependencies.presence = _accountPresence(
    dependencies,
    context,
    sync,
    source: presence,
    self: DemoPresence.user,
    senderOf: (chat, sender) =>
        sender == user ? null : presence.userOf(chat, sender),
  );
  return sync;
}

// The account's presence over [source], beside [sync]: its chat list
// gives a chat's kind and peer, its engine the messages heard, and the
// outbox's uploads are the user's upload actions.
AccountPresence _accountPresence(
  Dependencies dependencies,
  InitializationContext context,
  AccountSync sync, {
  required PresenceSource source,
  required UserId self,
  required UserId? Function(CachedChatId chat, String sender) senderOf,
}) {
  final platform = AppPlatformPolicy.current();
  return context.teardowns.own(
    AccountPresence(
      source: source,
      self: self,
      policy: platform.presencePolicy,
      blurHides: platform.presenceBlurHides,
      engine: sync.engine,
      isSaved: ChatListScreen.isSavedChat,
      summaryOf: (chat) {
        for (final summary in sync.chatList.value) {
          if (summary.chat == chat) return summary;
        }
        return null;
      },
      senderOf: senderOf,
    ),
    (presence) => presence.dispose(),
  )..followUploads(
    dependencies.outbox.unsentChanges,
    () => dependencies.outbox.uploadingKinds,
  );
}

// The backend's account sync: the session's user's log over the account
// sync Edge Functions and Realtime. The feed's link is the connection
// status's (connecting while it is down). When the log answers too long,
// each cached chat catches up on its own (`changes_since`, the engine's
// chat-box tier); that is the only place the per-chat catch-up still runs.
Future<AccountSync> _backendSync(
  Dependencies dependencies,
  InitializationContext context,
  SyncStore store,
) async {
  final client = Supabase.instance.client;
  final supabase = SupabaseBackendTransport.demo(client);
  // The backend's own link on the status, read from its calls' answers: a
  // network the device reports that carries nothing reads connecting at
  // the first call it leaves unanswered, and Auth's health endpoint is
  // probed until it answers. Up at launch: the launch's first call tells.
  final link = context.teardowns.own(
    TransportLink(
      dependencies.connection.monitor,
      reachable: true,
      probe: supabase.probe,
    ),
    (link) => link.dispose(),
  );
  final transport = ObservedBackendTransport(supabase, link: link);
  final session = BackendSession(
    transport: transport,
    store: dependencies.keyValueStore,
  );
  // The chat list's commands and the list's read marks are the signed-in
  // user's RPCs.
  dependencies.outbox.chatStateWriter = BackendChatStateWriter(transport);
  dependencies.chatFilters = BackendChatFilterWriter(transport);
  dependencies.contacts = BackendContactWriter(transport);
  final source = dependencies.backendSync = context.teardowns
      .own<BackendSyncSource>(
        BackendSyncSource(transport: transport, session: session),
        (source) => source.dispose(),
      );
  final storedUser = await session.storedUserId();
  await AccountCacheOwner.claim(
    dependencies.keyValueStore,
    store,
    AccountCacheOwner('backend:${DemoConfig.supabaseUrl}', user: storedUser),
  );
  final sync = context.teardowns.own<AccountSync>(
    AccountSync(
      source: source,
      store: store,
      outbox: dependencies.outbox.outbox,
      chatBoxes: MessageCatchUp(
        cache: dependencies.messageCache,
        server: BackendMessageChanges(
          invoke: (name, body) => BackendChatDataSource.invokeFunction(
            client,
            name,
            body,
            timeout: const Duration(seconds: 10),
          ),
        ),
      ),
      connection: dependencies.connection.monitor,
      policy: AppPlatformPolicy.current().syncPolicy,
    ),
    (sync) => sync.dispose(),
  );
  context.teardowns.add(dependencies.connection.followLink(source.live));
  // Presence over the user's private broadcast channel and RPCs.
  dependencies.demoPresence = null;
  if (!context.environment.presence) {
    dependencies.presence = null;
    return sync;
  }
  final presence = BackendPresenceSource(
    transport: transport,
    session: session,
  );
  dependencies.lastSeen.publishTo(presence.setPrivacy);
  dependencies.presence = _accountPresence(
    dependencies,
    context,
    sync,
    source: presence,
    // The user's own actions never come back to them; before the first
    // join the id is unknown and nothing is the user's.
    self: UserId(session.knownUserId ?? storedUser ?? -1),
    senderOf: (chat, sender) => switch (sender.startsWith('user')) {
      true => switch (int.tryParse(sender.substring(4))) {
        final id? => UserId(id),
        null => null,
      },
      false => null,
    },
  );
  return sync;
}

/// How many messages the message cache keeps, tombstones counted, after the
/// launch's shrink: a few hundred chats read deep, some tens of megabytes.
const int _maxCachedMessages = 20000;

/// The bundled photo the save debug panel saves.
const String _saveDemoAsset = 'assets/media_photos/harbour.jpg';

// The folder [name] of the app's cache when the disk tiers are on; null
// keeps the tier in memory.
Future<String?> _cacheDirectory(
  InitializationEnvironment environment,
  String name,
) async => switch (environment.cacheDirectory) {
  final directory? when environment.diskCache => await directory(name),
  _ => null,
};

// The diagnostics journal of the process: every chat package's events
// through `ChatDiagnostics.current`, the media side's through
// `MpxDiagnostics.current` as `JournalSource.media` records, and the bytes
// cache's bridged into the media side's (`CacheDiagnosticsBridge`, category
// `cache`). It lives as long as the process and is never freed.
//
// The store opens behind the start (`PendingJournalStore`); one that cannot
// open leaves the journal in memory for this run: the logs are a tool, and a
// full disk must not stop the app starting.
DiagnosticsJournal _openProcessJournal(InitializationContext context) {
  final environment = context.environment;
  final store = PendingJournalStore(
    Future(
      () async => JournalStore.open(
        directory: switch (environment.cacheDirectory) {
          final directory? => await directory('diagnostics_journal'),
          null => null,
        },
        capBytes: DiagnosticsJournal.defaultCapBytes,
      ),
    ),
    onFallback: (error, stackTrace) =>
        l.w('The diagnostics journal stays in memory: $error', stackTrace),
  );
  final journal = DiagnosticsJournal(store: store);
  ChatDiagnostics.current = journal.chatDiagnostics;
  MpxDiagnostics.current = journal.mediaDiagnostics;
  BytesDiagnostics.current = CacheDiagnosticsBridge.policy;
  // Restored behind the start: what arrives meanwhile goes after it.
  unawaited(
    context.start(
      'the journal restore',
      afterFirstFrame: true,
      journal.restore,
    ),
  );
  return journal;
}

// The web bakes nothing, so the probe has no bake to share: it draws its own
// cells, a few a frame, once the engine has the fonts that draw them (the
// probe also distrusts a pass in which every cell is flagged).
PacedGlyphProbePass _webProbePass(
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
