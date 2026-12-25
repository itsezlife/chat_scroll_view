import 'dart:async';
import 'dart:collection' show UnmodifiableMapView;

import 'package:account_cache_drift/account_cache_drift.dart'
    show DriftMessageCache;
import 'package:chat_outbox/chat_outbox.dart' show OutboxNumbering;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_backend_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_history_remote_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/upload_transport_fake.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_backend_supabase.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/platform/database.dart';
import 'package:chat_scroll_view_example/src/common/storage/database.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_composition.dart';
import 'package:chat_scroll_view_example/src/feature/app/controller/frame_rate_boost.dart';
import 'package:chat_scroll_view_example/src/feature/app/controller/pre_ime_back.dart';
import 'package:chat_scroll_view_example/src/feature/app/data/app_stores.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/diagnostics_composition.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/app_migrator.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/controller_observer.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/error_log.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_context.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_metrics.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/listener_errors.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_composition.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/controller/system_reduced_motion.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_stack_composition.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/app_notice_strings.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notifications_composition.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/account_messages_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outbox_composition.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/packs_composition.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/data/demo_wallpaper.dart';
import 'package:content_assets/content_assets.dart';
import 'package:control/control.dart';
import 'package:emoji_catalog_pack/emoji_catalog_pack.dart'
    show EmojiCatalogPackAssets, EmojiCatalogStructure;
import 'package:emoji_data/emoji_data.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:kv_shared_preferences/kv_shared_preferences.dart';
import 'package:l/l.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx_capture/mpx_capture.dart' show CaptureCache;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:panel_pages/panel_pages.dart';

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
  required InitializationEnvironment environment,
  void Function(int progress, String message)? onProgress,
  @visibleForTesting void Function(String step)? beforeStep,
  @visibleForTesting Future<void> Function(String work)? beforeStarted,
}) async {
  final dependencies = Dependencies(config: environment.config);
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
      'Install the input hooks': (dependencies, _) {
        FrameRateBoost.install();
        // In a browser a right-click opens the browser's own menu over the
        // app's (message menus, the composer's, the panel's) unless the app
        // takes it over.
        if (kIsWeb) unawaited(BrowserContextMenu.disableContextMenu());
        bindExamplePreImeBack(
          onBack: () => dependencies.lab?.onPreImeBack?.call(),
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
        ? DiagnosticsComposition.openProcessJournal(
            start: context.start,
            directory: switch (context.environment.cacheDirectory) {
              final directory? => () => directory('diagnostics_journal'),
              null => null,
            },
          )
        : context.teardowns.own(
            DiagnosticsJournal.memory(),
            (journal) => journal.dispose(),
          );
  },
  // Before anything reads a seam the lab fills (the decoders, Giphy, the
  // panel's sources). The one test of whether the build carries the lab: with
  // the constant false nothing of the app names it, and its code is dropped.
  'Compose the lab': (dependencies, context) {
    if (AppConfig.labBuilt && dependencies.config.lab.enabled) {
      dependencies.lab = LabComposition.compose(
        dependencies: dependencies,
        teardowns: context.teardowns,
        ownsProcess: context.environment.ownsProcess,
        networkCut: () => context.networkCut,
        serverSilent: () => context.serverSilent,
      );
    }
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
      final directory? when environment.config.diskCache => Database.lazy(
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
  // Awaited: the media pipeline, the decoders' frame cache, the outbox and
  // the wallpaper take the store synchronously.
  'Open the bytes store': (_, context) async {
    final environment = context.environment;
    if (!environment.config.diskCache) {
      l.i(
        'Disk caches are off (--dart-define=DISK_CACHE=false): glyph '
        'pages, Lottie frames and Giphy files are kept in memory only',
      );
    }
    context.bytes = context.teardowns.ownAsync(
      await MediaStackComposition.openBytes(
        directory: await environment.diskCacheFolder('http_bytes'),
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
    // The in-process server's chats, the ones an earlier run's sends are in:
    // the fake backend's own state, read beside the app's stores. The outbox
    // disposes it too once open; a second dispose does nothing.
    final (stores, chatServer) = await (
      AppStores.load(storage, context.teardowns),
      DemoChatServer.load(
        storage,
        readDelay: context.environment.peerReadDelay,
      ).then(
        (server) => context.teardowns.own(server, (server) => server.dispose()),
      ),
    ).wait;
    dependencies
      ..recents = stores.recents
      ..library = stores.library
      ..preferences = stores.preferences
      ..keyboardHeights = stores.keyboardHeights
      ..dockWidths = stores.dockWidths
      ..largeEmoji = stores.largeEmoji
      ..largeEmojiDesktopLimit = stores.largeEmojiDesktopLimit
      ..messageCorners = stores.messageCorners
      ..lastSeen = stores.lastSeen
      ..archiveHidden = stores.archiveHidden
      ..archiveHintShown = stores.archiveHintShown
      ..archiveHelpShown = stores.archiveHelpShown
      ..swipeAction = stores.swipeAction
      ..language = stores.language
      ..centerBands = stores.centerBands
      ..drafts = stores.drafts
      ..clipboard = context.environment.clipboard;
    context
      ..chatServer = chatServer
      ..packSeed = stores.packSeed;
  },
  // Awaited: the pipeline's decoder registry is built from what starts here,
  // synchronously, and a kind registered later would leave the media it was
  // asked for meanwhile at its placeholder. The memory pressure is shared
  // with the glyph atlas.
  'Start the media decoders': (dependencies, context) async {
    final environment = context.environment;
    final media = context.media = await MediaStackComposition.startDecoders(
      teardowns: context.teardowns,
      tuning: dependencies.tuning,
      trace: dependencies.mediaTrace,
      bytes: context.bytes,
      cacheDirectory: () => environment.diskCacheFolder('media'),
      frameTextures: dependencies.config.frameTextures,
      lottieWorkers: dependencies.config.lottieWorkers,
      startLottie: environment.startLottie,
      startVideo: environment.startVideo,
    );
    dependencies
      ..memoryPressure = media.memoryPressure
      ..scrolling = media.scrolling;
  },
  // Awaited (a stored list, no network): the pipeline and the panel's
  // sources take them synchronously. Content that is not bundled: the local
  // corpus, and Giphy, only with a key.
  'Load the corpus and Giphy': (dependencies, context) async {
    final environment = context.environment;
    final config = dependencies.config;
    dependencies.corpus =
        environment.corpus ??
        await PacksComposition.corpus(directory: config.corpusDirectory);
    final giphy = PacksComposition.giphy(
      apiKey: config.giphyApiKey,
      client: environment.giphyHttpClient,
      bytes: context.bytes,
      teardowns: context.teardowns,
      wrap: dependencies.lab?.giphyTransport,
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
      MediaStackComposition.autoDownload(signals),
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
  'Compose the media pipeline': (dependencies, context) {
    final teardowns = context.teardowns;
    // The device library for the attach sheet's Gallery, made on its
    // first use; its thumbnails go through the pipeline.
    final deviceLibrary = dependencies.deviceLibrary = teardowns.own(
      DeviceLibrary(make: context.environment.mediaLibrary),
      (library) => library.dispose(),
    );
    final media = MediaPipelineComposition.compose(
      teardowns: teardowns,
      deviceLibrary: deviceLibrary,
      bytes: context.bytes,
      bytesClient: context.bytesClient,
      decoders: context.media.decoders,
      giphy: dependencies.giphy,
      corpus: dependencies.corpus,
      extra: dependencies.lab?.bundledItems ?? const [],
    );
    dependencies
      ..sentDocuments = media.sentDocuments
      ..warmPreviews = media.pipeline.warmPreviews
      ..captureCache = CaptureCache(store: context.bytes);
    context
      ..outgoingMedia = media.outgoingMedia
      ..pipeline = media.pipeline;
  },
  // Before the backend and the outbox: the network cut their server and
  // engine read cuts the status's network too.
  'Follow the connection': (dependencies, context) {
    final account = AccountComposition.connection(
      teardowns: context.teardowns,
      network: context.signals.network,
      synced: context.environment.accountSync,
    );
    dependencies.connection = account.connection;
    context
      ..networkCut = account.networkCut
      ..serverSilent = account.serverSilent;
  },
  // The one place the build's choice of a server is read: the bundle it
  // makes is all the later steps and the app know of it. Before the outbox,
  // which uploads through it. Awaited: over Supabase the client restores the
  // session it kept on the device, which every call is made as; in process
  // the account's update log is read, which the first screen's chat list is
  // of. Local reads only.
  'Connect the backend': (dependencies, context) async {
    final config = dependencies.config;
    // Both send through the outbox's own senders until each has its own;
    // the outbox is made after them.
    AccountMessages messages(OutboxNumbering numbering) =>
        AccountMessages$Outbox(() => dependencies.outbox, numbering: numbering);
    dependencies.backend = context.teardowns.own<AccountBackend>(
      switch (config.backend) {
        AppBackend.supabase => AccountBackend$Supabase(
          await context.environment.openSupabase(
            url: config.supabaseUrl,
            publishableKey: config.supabasePublishableKey,
          ),
          monitor: dependencies.connection.monitor,
          store: dependencies.keyValueStore,
          cache: dependencies.messageCache,
          startChatId: config.backendChatId,
          uploads: DemoUploadTransport(),
          messages: messages(const OutboxNumbering.server()),
        ),
        AppBackend.fake => await AccountBackend$Fake.open(
          server: context.chatServer,
          // Without account sync nothing reads the log: it lists no chat
          // and keeps nothing.
          draftOf: context.environment.accountSync
              ? (chat) async => AccountComposition.draftOf(
                  await dependencies.drafts.read(chat),
                )
              : null,
          store: context.environment.accountSync
              ? dependencies.keyValueStore
              : null,
          link: dependencies.connection.serverLink,
          reachable: dependencies.connection.serverReachable,
          cut: () =>
              context.networkCut.value ||
              context.signals.network.value == NetworkClass.none,
          // A stand-in engine (a test's fake) answers at once.
          commandLatency: context.environment.outboxTransfers == null
              ? DemoOutbox.defaultEditLatency
              : Duration.zero,
          bundledMessages: config.bundledMessages,
          showcaseClips: dependencies.lab?.showcaseBodies ?? const [],
          messages: messages(
            OutboxNumbering.local(
              history: OutboxHistory$Fake(context.chatServer),
              ids: OutboxIdStore$Stored(
                DemoLocalIdStore(dependencies.keyValueStore),
              ),
            ),
          ),
        ),
      },
      (backend) => backend.dispose(),
    );
  },
  // Awaited: it restores the sends a previous run left pending, which the
  // first frame's rows show, and account sync follows it. Before the asset
  // cache: a cell's status control shows the engine's uploads through the
  // scope's tracked transfers.
  'Open the outbox': (dependencies, context) async {
    final environment = context.environment;
    final outbox = await OutboxComposition.open(
      teardowns: context.teardowns,
      storage: dependencies.keyValueStore,
      session: dependencies.backend.session,
      server: context.chatServer,
      uploads: dependencies.backend.uploads,
      networkCut: context.networkCut,
      bytes: context.bytes,
      deviceLibrary: dependencies.deviceLibrary,
      outgoingMedia: context.outgoingMedia,
      lifecycle: context.lifecycle,
      network: context.signals.network,
      transfers: environment.outboxTransfers,
      l10n: () => dependencies.language.value.value.localizations,
      // The journal is the outbox's truth, not a cache: the disk switch
      // leaves it on disk.
      directory: switch (environment.cacheDirectory) {
        final directory? => await directory('transfers'),
        null => null,
      },
      uploadServer: dependencies.config.uploadServer,
    );
    dependencies
      ..outbox = outbox.outbox
      ..transfers = outbox.transfers;
    context
      ..envelope = outbox.envelope
      ..sentFiles = outbox.sentFiles;
  },
  // Awaited: the first screen's chat list is the sync's, read from the
  // device, and a cache another log filled must be dropped before it reads
  // it (local reads only). The network part, the launch's difference and
  // the live feed, is started and lands behind the first frame; the status
  // shows Updating meanwhile.
  'Sync the account': (dependencies, context) async {
    final environment = context.environment;
    final account = environment.accountSync
        ? await AccountComposition.sync(
            teardowns: context.teardowns,
            backend: dependencies.backend,
            database: dependencies.database,
            messageCache: dependencies.messageCache,
            storage: dependencies.keyValueStore,
            drafts: dependencies.drafts,
            lastSeen: dependencies.lastSeen.value,
            connection: dependencies.connection,
            outbox: dependencies.outbox,
            network: context.signals.network,
            withPresence: environment.presence,
          )
        : null;
    dependencies
      ..accountSync = account?.sync
      ..presence = account?.presence;
  },
  // The message notifications beside the account's sync and presence. The
  // platform's plugin, its channels and the backend's settings read are
  // started, not awaited; the tap that launched the app and the answers
  // given while it was not running are read after the first frame. Only
  // the settings store's read is awaited: it decides what the first
  // commits notify, and it is one key-value read.
  'Show the notifications': (dependencies, context) async {
    final policy = AppPlatformPolicy.current().notificationPolicy;
    final notices = await NotificationsComposition.show(
      teardowns: context.teardowns,
      start: context.start,
      platform: context.environment.notifications(
        strings: AppNoticeStrings(
          () => dependencies.language.value.value.localizations,
        ),
        policy: policy,
        store: dependencies.keyValueStore,
        envelope: context.envelope,
      ),
      policy: policy,
      storage: dependencies.keyValueStore,
      server: dependencies.backend.notifySettings,
      sync: dependencies.accountSync,
      outbox: dependencies.outbox,
      opens: dependencies.chatOpens,
    );
    dependencies
      ..notificationAccess = notices.access
      ..notificationPrompt = notices.prompt
      ..notificationSettings = notices.settings
      ..notifications = notices.notifications;
  },
  // Over the pipeline, the decoders and the outbox's transfers. The device's
  // memory, which its budgets follow, is read behind it: started.
  'Open the asset cache': (dependencies, context) {
    final opened = MediaStackComposition.openAssets(
      teardowns: context.teardowns,
      start: context.start,
      pipeline: context.pipeline,
      stack: context.media,
      autoDownload: dependencies.autoDownload,
      tracked: dependencies.transfers?.tracked,
    );
    dependencies.assets = opened.assets;
    context.glyphFontsReady = opened.fontsReady;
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
  // the catalogue's, unfiltered. The wait for the emoji font is started: the
  // first frame shows placeholders until it is there.
  'Probe the glyphs': (dependencies, context) {
    final environment = context.environment;
    final glyphs = MediaStackComposition.probeGlyphs(
      teardowns: context.teardowns,
      start: context.start,
      glyphs: [
        for (final entry in dependencies.catalog.entries) entry.base.sequence,
      ],
      storage: dependencies.keyValueStore,
      clock: dependencies.assets.clock,
      fontsReady: context.glyphFontsReady,
      cache: environment.glyphCache,
      artVersion: environment.config.emojiArtVersion,
      diskCache: environment.config.diskCache,
    );
    dependencies
      ..glyphProbe = glyphs.probe
      ..glyphBakeObserver = glyphs.bakeObserver
      ..glyphArtVersion = glyphs.artVersion
      ..glyphCache = glyphs.cache;
  },
  // Before the panel sources, whose emoji page lists the packs after them.
  'Make the emoji sources': (dependencies, context) {
    final emoji = PacksComposition.emoji(
      teardowns: context.teardowns,
      catalog: dependencies.catalog,
      keywords: dependencies.keywords,
      loader: context.emojiLoader,
      recents: dependencies.recents,
      preferences: dependencies.preferences,
      glyphSupport: dependencies.glyphProbe,
      languages: context.environment.languages,
    );
    dependencies
      ..recentsShown = emoji.shown
      ..emojiSource = emoji.source
      ..emojiSearch = emoji.search;
  },
  // Awaited, in memory only: the shipped packs are installed in the library
  // and looked up, so a sticker the first chat shows is described at once.
  'Make the panel sources': (dependencies, context) async {
    final teardowns = context.teardowns;
    final panel = await PacksComposition.panel(
      teardowns: teardowns,
      library: dependencies.library,
      seed: context.packSeed,
      corpus: dependencies.corpus,
      giphy: dependencies.giphy,
      emojiSource: dependencies.emojiSource,
      extra: dependencies.lab?.bundledItems ?? const [],
      firstGifs: dependencies.lab?.firstGifs,
    );
    final previews = teardowns.own(
      ContentPreviewController(library: dependencies.library),
      (previews) => previews.dispose(),
    );
    // Off, a preview's menu is over the dim alone.
    final previewBlur = dependencies.tuning.previewBlur;
    void applyBlur() => previews.blursBackground = previewBlur.value;
    applyBlur();
    previewBlur.addListener(applyBlur);
    teardowns.add(() => previewBlur.removeListener(applyBlur));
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
            pathOf: (key) => BundledPacks.of(
              key,
              extra: dependencies.lab?.bundledItems ?? const [],
            )?.assetPath,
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
    dependencies.wallpaperArtwork = DemoWallpaper.artworkOf(
      dependencies.config.wallpaperArtwork,
      compiled: context.bytes,
    );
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

/// How many messages the message cache keeps, tombstones counted, after the
/// launch's shrink: a few hundred chats read deep, some tens of megabytes.
const int _maxCachedMessages = 20000;
