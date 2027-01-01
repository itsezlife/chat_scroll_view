import 'dart:async';
import 'dart:collection' show UnmodifiableMapView;

import 'package:account_cache_drift/account_cache_drift.dart'
    show DriftMessageCache;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/upload_transport.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_backend_supabase.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/platform/database.dart';
import 'package:chat_scroll_view_example/src/common/storage/database.dart';
import 'package:chat_scroll_view_example/src/common/util/mapped_value_listenable.dart';
import 'package:chat_scroll_view_example/src/common/util/server_return_watch.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_chat_facts.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_chat_rights.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_composition.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/app/controller/frame_rate_boost.dart';
import 'package:chat_scroll_view_example/src/feature/app/controller/pre_ime_back.dart';
import 'package:chat_scroll_view_example/src/feature/app/data/app_stores.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/recording_speech.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/audio_composition.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/hint_counts.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/left_chat_texts.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/message_sound_files.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/opened_content_report.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/page_recordings.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/playback_composition.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/recording_composition.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/take_player.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/tone_catalog_device.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/tone_picking.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/transcription_composition.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/unsent_chats.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_composition.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_stores.dart';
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
import 'package:chat_scroll_view_example/src/feature/lab/model/lab_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/app_pictures.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/editor_content.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/media_editor_composition.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/moving_content.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/device_files.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/controller/system_reduced_motion.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_stack_composition.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/reactions_composition.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/message_tones.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notice_sound_pickers.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/app_notice_strings.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notifications_composition.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notifications_group.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outbox_composition.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/platform/local_file.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/known_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/packs_composition.dart';
import 'package:chat_scroll_view_example/src/feature/speech/data/device_speech_start.dart';
import 'package:chat_scroll_view_example/src/feature/speech/data/last_heard_language_stored.dart';
import 'package:chat_scroll_view_example/src/feature/speech/data/likely_languages.dart';
import 'package:chat_scroll_view_example/src/feature/speech/data/speech_composition.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/data/app_wallpaper.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ValueListenableBridge;
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:control/control.dart';
import 'package:emoji_catalog_pack/emoji_catalog_pack.dart'
    show EmojiCatalogPackAssets, EmojiCatalogStructure;
import 'package:emoji_data/emoji_data.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:kv_shared_preferences/kv_shared_preferences.dart';
import 'package:l/l.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx_capture/mpx_capture.dart' show CaptureCache;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_transfer/mpx_transfer.dart' show TransferDownloads;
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
      'Route errors to the log': (_, _) => ErrorLog.install(),
      // Before anything that notifies exists: the packages leave the policy
      // to the host.
      'Report listener errors': (_, _) => ListenerErrors.install(),
      'Observe controllers': (_, _) {
        Controller.observer = const ControllerObserver();
      },
      'Install the input hooks': (dependencies, _) {
        FrameRateBoost.install();
        // In a browser a right-click opens the browser's own menu over the
        // app's (message menus, the composer's, the panel's) unless the app
        // takes it over.
        if (kIsWeb) unawaited(BrowserContextMenu.disableContextMenu());
        ChatPreImeBackNative$Channel.bind(
          onBack: () => dependencies.lab.onPreImeBack?.call(),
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
        config: dependencies.config.lab,
        teardowns: context.teardowns,
        ownsProcess: context.environment.ownsProcess,
        // Read on a tool's first use, once every step has run.
        app: () => LabDependencies(
          config: dependencies.config,
          account: dependencies.account,
          notifications: dependencies.notifications,
          journal: dependencies.journal,
          reactions: dependencies.chat.reactions,
          saver: dependencies.files.saver,
          transfers: context.transfers,
        ),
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
  // remembered for the keyboard and the dock, drafts), and the backend and
  // the packs seed below are read from them.
  'Load the stores': (dependencies, context) async {
    final storage = dependencies.keyValueStore =
        context.environment.keyValueStore ??
        await SharedPreferencesKeyValueStore.open();
    final stores = await AppStores.load(storage, context.teardowns);
    dependencies
      ..chatListStores = stores.chatList
      ..language = stores.language
      ..clipboard = context.environment.clipboard;
    context.stores = stores;
  },
  // Before anything that plays, sends or notifies: they all sound through it.
  // Nothing is awaited. The switches' read is started at once and until it
  // lands no cue plays; the samples are read after the first frame, which
  // needs none.
  'Compose the sound': (dependencies, context) {
    dependencies.audio = AudioComposition.compose(
      teardowns: context.teardowns,
      start: context.start,
      storage: dependencies.keyValueStore,
      ports: context.sound = context.environment.sound(),
      ownsProcess: context.environment.ownsProcess,
    );
  },
  // Awaited: the pipeline's decoder registry is built from what starts here,
  // synchronously, and a kind registered later would leave the media it was
  // asked for meanwhile at its placeholder. The memory pressure is shared
  // with the glyph atlas.
  'Start the media decoders': (dependencies, context) async {
    final environment = context.environment;
    context.media = await MediaStackComposition.startDecoders(
      teardowns: context.teardowns,
      tuning: dependencies.lab.tuning,
      trace: dependencies.lab.trace,
      bytes: context.bytes,
      cacheDirectory: () => environment.diskCacheFolder('media'),
      frameTextures: dependencies.config.frameTextures,
      lottieWorkers: dependencies.config.lottieWorkers,
      startLottie: environment.startLottie,
      startVideo: environment.startVideo,
    );
  },
  // Awaited (a stored list, no network): the pipeline and the panel's
  // sources take them synchronously. Content that is not bundled: the local
  // corpus, and Giphy, only with a key.
  'Load the corpus and Giphy': (dependencies, context) async {
    final environment = context.environment;
    final config = dependencies.config;
    context.corpus =
        environment.corpus ??
        await PacksComposition.corpus(directory: config.corpusDirectory);
    final giphy = PacksComposition.giphy(
      apiKey: config.giphyApiKey,
      client: environment.giphyHttpClient,
      bytes: context.bytes,
      teardowns: context.teardowns,
      wrap: dependencies.lab.giphyTransport,
    );
    context
      ..giphy = giphy?.giphy
      ..bytesClient = giphy?.bytesClient
      ..known = KnownContent(
        corpus: context.corpus,
        giphy: giphy?.giphy,
        held: context.stores.heldContent,
        items: dependencies.lab.bundledItems,
        kept: context.stores.keptEdits,
      )
      ..files = PacksComposition.files(
        bytes: context.bytes,
        known: context.known,
        teardowns: context.teardowns,
      );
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
    final policy = context.downloads = teardowns.own(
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
  // Awaited: only the folder's name, which the pipeline reads the edited
  // photos of the first frame's messages from; it is made with the first
  // edit. Beside the app database, whose folder the platform keeps: the disk
  // caches' may be purged under a draft. Without one, as without the database
  // that names the files, nothing is edited.
  'Place the edits': (dependencies, context) async {
    final environment = context.environment;
    final folder = environment.config.diskCache
        ? await environment.databaseDirectory?.call()
        : null;
    context
      ..filesFolder = folder
      ..keepsEdits = folder != null
      ..editFiles = MediaEditorComposition.filesIn(folder);
  },
  'Compose the media pipeline': (dependencies, context) {
    final teardowns = context.teardowns;
    // The device library for the attach sheet's Gallery, made on its
    // first use; its thumbnails go through the pipeline.
    final deviceLibrary = context.deviceLibrary = teardowns.ownAsync(
      DeviceLibrary(
        make: context.environment.mediaLibrary,
        players: context.environment.videoPlayers,
      ),
      (library) => library.dispose(),
      what: 'the device library',
    )..sound = dependencies.audio.arbiter;
    final media = MediaPipelineComposition.compose(
      teardowns: teardowns,
      deviceLibrary: deviceLibrary,
      bytes: context.bytes,
      bytesClient: context.bytesClient,
      decoders: context.media.decoders,
      giphy: context.giphy,
      known: context.known,
      files: context.files,
      edits: context.editFiles,
    );
    dependencies.chatStores = ChatStores(
      centerBands: context.stores.centerBands,
      drafts: context.stores.drafts,
      messages: context.stores.messages,
    );
    context
      ..fetcher = media.fetcher
      ..resolver = media.resolver;
    context
      ..outgoingMedia = media.outgoingMedia
      ..pipeline = media.pipeline;
  },
  // Before the backend, whose link opens on it. The network is the device's,
  // through the lab's switch where there is one: the status, the server and
  // the engine lose it together.
  'Follow the connection': (dependencies, context) {
    final device = context.signals.network;
    final network = context.network =
        dependencies.lab.deviceNetwork?.call(device) ?? device;
    context.connection = AccountComposition.connection(
      teardowns: context.teardowns,
      network: network,
    );
  },
  // The one place the build's choice of a server is read: the bundle it
  // makes is all the later steps and the app know of it. Before the outbox,
  // which uploads through it. Awaited: over Supabase the client restores the
  // session it kept on the device, which every call is made as; in process
  // the server's chats, with an earlier run's sends, and the account's update
  // log are read, which the first screen's chat list is of. Local reads only.
  'Connect the backend': (dependencies, context) async {
    final config = dependencies.config;
    final backend = switch (config.backend) {
      AppBackend.supabase => AccountBackend$Supabase(
        await context.environment.openSupabase(
          url: config.supabaseUrl,
          publishableKey: config.supabasePublishableKey,
        ),
        monitor: context.connection.monitor,
        store: dependencies.keyValueStore,
        // In the process, cut off with the app's network.
        uploads: UploadTransport$Fake.standIn(
          isCut: () => !context.connection.monitor.network,
        ),
        describe: context.known.describe,
      ),
      AppBackend.fake => await AccountBackend$Fake.open(
        server: context.teardowns.own(
          await context.environment.startChatServer(
              dependencies.keyValueStore,
              messages: config.bundledMessages,
              showcaseClips: dependencies.lab.showcaseBodies,
              showcaseFiles: dependencies.lab.bundledItems,
              readDelay: context.environment.peerReadDelay,
            )
            ..requests.latency = context.environment.serverLatency,
          (server) => server.dispose(),
        ),
        // Without account sync nothing reads the log: it lists no chat
        // and keeps nothing.
        draftOf: context.environment.accountSync
            ? (chat) async => AccountComposition.draftOf(
                await context.stores.drafts.read(chat),
              )
            : null,
        store: context.environment.accountSync
            ? dependencies.keyValueStore
            : null,
        monitor: context.connection.monitor,
        media: context.outgoingMedia,
        describe: context.known.describe,
        ids: LocalIdStore(dependencies.keyValueStore),
      ),
    };
    context.backend = context.teardowns.own<AccountBackend>(
      backend,
      (backend) => backend.dispose(),
    );
    // What the device holds is another account's until it is followed: the
    // server's packs are asked for behind it.
    context.known.follow(
      backend.library,
      account: backend.session.account,
      reachable: backend.reachable,
    );
    context.teardowns.add(context.known.dispose);
  },
  // Awaited: it restores the sends a previous run left pending, which the
  // first frame's rows show, and account sync follows it. Before the asset
  // cache: a cell's status control shows the engine's uploads through the
  // scope's tracked transfers.
  'Open the outbox': (dependencies, context) async {
    // Before the engine: its jobs write at once.
    context.workStartedAt = DateTime.now();
    final environment = context.environment;
    final outbox = await OutboxComposition.open(
      teardowns: context.teardowns,
      storage: dependencies.keyValueStore,
      session: context.backend.session,
      messages: context.backend.messages,
      reactions: context.backend.reactions,
      uploads: context.backend.uploads,
      bytes: context.bytes,
      downloads: TransferDownloads(
        fetcher: context.fetcher,
        resolver: context.resolver,
        store: context.bytes,
      ),
      deviceLibrary: context.deviceLibrary,
      outgoingMedia: context.outgoingMedia,
      describe: context.known.describe,
      lifecycle: context.lifecycle,
      network: context.network,
      transfers: environment.outboxTransfers,
      l10n: () => dependencies.language.value.value.localizations,
      // The journal is the outbox's truth, not a cache: the disk switch
      // leaves it on disk.
      directory: switch (environment.cacheDirectory) {
        final directory? => await directory('transfers'),
        null => null,
      },
      edits: context.editFiles,
      sentEdits: context.sentEdits.future,
      uploadServer: dependencies.config.uploadServer,
      uploadMiddleware: dependencies.lab.uploadMiddleware,
      onSent: dependencies.audio.messageSent,
    );
    final recordings = context.recordings = PageRecordings();
    context
      ..outbox = outbox.outbox
      ..transfers = outbox.transfers
      ..outboxTransfers = outbox.outboxTransfers
      ..envelope = outbox.envelope
      ..sentFiles = outbox.sentFiles
      ..trackedTransfers = outbox.tracked
      // The engine lends only what it cached. What the device holds outside
      // its cache is read where it is: the user's outgoing items, from the
      // files they went out as (else their sources).
      ..localTransfers = switch (outbox.tracked) {
        final engine? => ChatSaveWiring.withLocal(
          engine,
          sources: [
            // What an own item went out as before what it was picked as.
            outbox.sentFiles,
            context.outgoingMedia,
            recordings,
          ],
        ),
        null => null,
      };
  },
  // Beside the outbox, whose jobs may ask for the edits of what was sent.
  'Open the edits': (dependencies, context) {
    final opened = MediaEditorComposition.open(
      teardowns: context.teardowns,
      start: context.start,
      storage: dependencies.keyValueStore,
      files: context.editFiles,
      keepsEdits: context.keepsEdits,
      kept: context.stores.keptEdits,
      outbox: context.outbox,
      transfers: context.outboxTransfers,
      messages: context.backend.messages,
      sentFiles: context.sentFiles,
      captures: CaptureCache(store: context.bytes),
      library: () => context.deviceLibrary.library,
      // Asked for by a job alone: the asset cache is there by then.
      entityPicture: (key, maxSide) =>
          EditorPictures(dependencies.assets).still(key, maxSide),
      workFolder: (name) async =>
          await context.environment.cacheDirectory?.call(name),
      startedAt: context.workStartedAt,
    );
    context.edits = opened.edits;
    context.sentEdits.complete(opened.sent);
  },
  // Awaited: the first screen's chat list is the sync's, read from the
  // device, and a cache another log filled must be dropped before it reads
  // it (local reads only). The network part, the launch's difference and
  // the live feed, is started and lands behind the first frame; the status
  // shows Updating meanwhile.
  'Sync the account': (dependencies, context) async {
    final environment = context.environment;
    final InitializationContext(:backend, :connection, :outbox, :stores) =
        context;
    final followed = environment.accountSync
        ? await AccountComposition.sync(
            teardowns: context.teardowns,
            backend: backend,
            database: dependencies.database,
            messageCache: dependencies.messageCache,
            storage: dependencies.keyValueStore,
            drafts: stores.drafts,
            lastSeen: stores.lastSeen.value,
            connection: connection,
            outbox: outbox,
            network: context.signals.network,
            withPresence: environment.presence,
          )
        : null;
    final chatFacts = context.teardowns.own(
      AccountChatFacts(
        chats: backend.chats,
        storage: dependencies.keyValueStore,
        reachable: backend.reachable,
      ),
      (facts) => facts.dispose(),
    );
    if (followed?.sync.engine case final engine?) chatFacts.follow(engine);
    final chatRights = context.teardowns.own(
      AccountChatRights(
        facts: chatFacts,
        chats: switch (followed) {
          (:final sync, presence: _) => ValueListenableBridge(sync.chatList),
          null => null,
        },
      ),
      (rights) => rights.dispose(),
    );
    final chats = ChatComposition.repository(
      backend: backend,
      cache: dependencies.messageCache,
      outbox: outbox,
      centerBands: stores.centerBands,
      drafts: stores.drafts,
      facts: chatFacts,
      rights: chatRights,
      sync: followed?.sync,
      outliveLaunch: dependencies.config.chatsOutliveLaunch,
    );
    dependencies.account = switch (followed) {
      (:final sync, :final presence) => Account.synced(
        backend: backend,
        connection: connection,
        outbox: outbox,
        chats: chats,
        chatFacts: chatFacts,
        chatRights: chatRights,
        lastSeen: stores.lastSeen,
        sync: sync,
        presence: presence,
      ),
      null => Account.unsynced(
        backend: backend,
        connection: connection,
        outbox: outbox,
        chats: chats,
        chatFacts: chatFacts,
        chatRights: chatRights,
        lastSeen: stores.lastSeen,
      ),
    };
    // Started after the first frame: a chat opened to send what an earlier
    // run left reads its history, ahead of the first screen's reads.
    unawaited(
      context.start('the unsent messages', afterFirstFrame: true, () async {
        context.teardowns.own(
          UnsentChats(
            chats: chats,
            outbox: outbox,
            connection: connection.status,
          ),
          (unsent) => unsent.dispose(),
        );
      }),
    );
  },
  // Which reactions there are: the server's last answer, loaded with the
  // stores, shows from the start. The question goes out here and is started:
  // no frame waits for the answer. Behind the sync, which opened the session
  // it is asked in. What animates an emoji is the account's packs'.
  'Ask for the reactions': (dependencies, context) {
    context.reactions = ReactionsComposition.open(
      teardowns: context.teardowns,
      start: context.start,
      kept: context.stores.availableReactions,
      server: context.backend.reactions,
      reachable: context.backend.reachable,
      animated: context.known.animatedOf,
    );
  },
  // The message notifications beside the account's sync and presence. The
  // platform's plugin, its channels and the backend's settings read are
  // started, not awaited; the tap that launched the app and the answers
  // given while it was not running are read after the first frame. Only
  // the settings store's read is awaited: it decides what the first
  // commits notify, and it is one key-value read.
  'Show the notifications': (dependencies, context) async {
    final policy = AppPlatformPolicy.current().notificationPolicy;
    dependencies.notifications = await NotificationsComposition.show(
      teardowns: context.teardowns,
      start: context.start,
      platform: context.environment.notifications(
        strings: AppNoticeStrings(
          () => dependencies.language.value.value.localizations,
        ),
        policy: policy,
        store: dependencies.keyValueStore,
        envelope: context.envelope,
        // Asked as a notice is posted, once the account is there.
        toneUri: (id) async => switch (dependencies.notifications) {
          NotificationsGroup$Synced(:final tones) => await tones.systemUriOf(
            id,
          ),
          NotificationsGroup$Unsynced() => null,
        },
      ),
      policy: policy,
      storage: dependencies.keyValueStore,
      account: dependencies.account,
      tonesOf: (account) => AudioComposition.tones(
        teardowns: context.teardowns,
        storage: dependencies.keyValueStore,
        ports: context.sound,
        account: account,
      ),
      cuesOf: dependencies.audio.noticeCues,
      soundPickersOf: (settings, tones) => NoticeSoundPickers(
        settings: settings,
        tones: tones,
        previews: dependencies.audio.previews,
        platform: context.sound.platform,
        pickFile: TonePicking(
          intake: context.sound.fileIntake,
          maxBytes: tones.rules.maxBytes,
          read: $readLocalFile,
        ).pick,
      ),
      messageTonesOf: (tones) => MessageTones(
        tones: tones,
        read: context.soundBytes.of,
        voiceName: () =>
            dependencies.language.value.value.localizations.mediaVoiceKind,
        idOf: ToneCatalog$Device.idOf,
      ),
      playsPosted: context.sound.playsNotices,
      activity: () => dependencies.audio.activity,
      quietModes: context.sound.quietModes,
    );
    dependencies.audio.follow(dependencies.notifications);
  },
  // Made, not started: what there is of the device's is looked at behind the
  // first frame, or for the first voice the user asks about.
  'Compose the speech': (dependencies, context) {
    final server = context.serverSpeech = context.environment.serverSpeech(
      dependencies.config,
      context.teardowns,
    );
    final keyboards = context.teardowns.own(
      context.environment.keyboards(),
      (keyboards) => keyboards.dispose(),
    );
    final languages = context.likelyLanguages = LikelyLanguages(
      platform: context.sound.platform,
      keyboards: keyboards,
      app: () => [
        ?dependencies.language.value.value.locale,
        ...WidgetsBinding.instance.platformDispatcher.locales,
      ],
    );
    final lastHeard = LastHeardLanguage$Stored(dependencies.keyValueStore);
    final signals = context.signals;
    final isHot = context.teardowns.own(
      signals.thermal.map((heat) => heat.index >= ThermalStatus.serious.index),
      (isHot) => isHot.dispose(),
    );
    dependencies.speech = SpeechComposition.compose(
      teardowns: context.teardowns,
      start: context.start,
      storage: dependencies.keyValueStore,
      device: context.environment.deviceSpeech(
        platform: context.sound.platform,
        folder: context.filesFolder,
        conditions: () => DeviceSpeechStart.conditionsOf(
          context.network.value,
          isSavingPower: signals.powerSaving.value,
        ),
        fetchesOn: DeviceSpeechStart.networksOf(context.downloads.presets),
        isHot: isHot,
        memoryWarning: context.media.memoryPressure,
        candidates: () => languages.ofRecording,
        lastHeard: lastHeard,
        isKeyboardUp: () => const PlatformSoftKeyboard().restingHeight > 0,
      ),
      lastHeard: lastHeard,
      hasServer: server != null,
    );
  },
  // The one player of the chats' voices, music and round videos. Nothing is
  // awaited: what it remembers is read behind the first frame, and no engine
  // is made before something plays.
  'Compose the playback': (dependencies, context) {
    final Dependencies(:account, :audio) = dependencies;
    final messages = context.teardowns.own(
      MessageSoundFiles(
        sourcesOf: context.files.playerSourcesOf,
        read: (key) async => (await context.known.file(key))?.bytes,
      ),
      (files) => files.dispose(),
    );
    final pages = context.recordings;
    final hints = HintCounts();
    context.deviceLibrary.files = (otherwise) =>
        TakePlayer.route(pages.route(messages.route(otherwise)));
    // A chat that numbers what is sent on the device has rows of its own.
    Set<int> serverIdsOf(CachedChatId chat, Set<int> rows) =>
        switch (account.outbox.chat(ChatId.ofAccount(chat)).bindingOrNull) {
          final binding? => {for (final row in rows) binding.serverIdOf(row)},
          null => rows,
        };
    int? serverIdOf(CachedChatId chat, int row) =>
        switch (account.outbox.chat(ChatId.ofAccount(chat)).bindingOrNull) {
          final binding?
              when binding.isSendingAt(row) || binding.isFailedAt(row) =>
            null,
          final binding? => binding.serverIdOf(row),
          null => row,
        };
    dependencies.playback = PlaybackComposition.compose(
      teardowns: context.teardowns,
      start: context.start,
      storage: dependencies.keyValueStore,
      ports: context.sound,
      arbiter: audio.arbiter,
      library: context.deviceLibrary,
      files: messages,
      hints: hints,
      account: AccountCacheOwner(
        account.backend.session.account,
        user: account.backend.session.user?.id.value,
      ),
      // A phone plays a voice once it is here whole: the user's own is where
      // it was recorded, which the engine alone does not know.
      transfers: context.localTransfers,
      self: () => account.backend.session.user?.id,
      now: account.outbox.clock.now,
      mark: switch (account) {
        Account$Synced(:final sync) =>
          (chat, rows, at) =>
              sync.engine.openedHere(chat, serverIdsOf(chat, rows), at: at),
        Account$Unsynced() => (_, _, _) async {},
      },
      report: OpenedContentReport(
        server: account.backend.openedContent,
        reachable: account.backend.reachable,
        storage: dependencies.keyValueStore,
        account: account.backend.session.account,
        serverIdsOf: serverIdsOf,
      ),
      serverIdOf: serverIdOf,
      l10n: () => dependencies.language.value.value.localizations,
    );
    dependencies.recording = RecordingComposition.compose(
      teardowns: context.teardowns,
      start: context.start,
      storage: dependencies.keyValueStore,
      ports: context.sound,
      arbiter: audio.arbiter,
      backends: dependencies.playback.backends,
      cues: audio.door,
      pages: pages,
      hints: hints,
      lifecycle: context.lifecycle,
      speech: RecordingSpeech(
        recogniser: dependencies.speech.device.live,
        wantsText: dependencies.speech.liveText,
        languages: () => context.likelyLanguages.ofSpeaker,
        left: LeftChatTexts(
          drafts: dependencies.config.chatsOutliveLaunch
              ? context.stores.drafts
              : null,
          // Weighed as in the open chat: one the chat would not take goes
          // into its draft.
          send: (chat, body) {
            final rights = dependencies.recording.closedRightsOf(chat);
            if (rights == null) return false;
            final sent = account.outbox
                .chat(chat)
                .sendTextClosed(body, capabilities: rights.value);
            if (sent == null) return false;
            rights.startInterval();
            return true;
          },
          isOpen: (chat) => dependencies.recording.chatOf(chat) != null,
          onReopened: (chat, text) =>
              dependencies.recording.chatOf(chat)?.keepText(text),
        ),
      ),
      onMade: dependencies.playback.showPreviewsOf,
    );
  },
  // Nothing is awaited, and nothing is asked before a tap on a voice's button.
  'Compose the transcripts': (dependencies, context) {
    dependencies.transcription = TranscriptionComposition.compose(
      teardowns: context.teardowns,
      start: context.start,
      storage: dependencies.keyValueStore,
      account: AccountCacheOwner(
        context.backend.session.account,
        user: context.backend.session.user?.id.value,
      ),
      device: dependencies.speech.device.recogniser,
      server: context.serverSpeech,
      route: dependencies.speech.route,
      lend: context.soundBytes.lend,
    );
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
      tracked: context.trackedTransfers,
    );
    dependencies.assets = opened.assets;
    context.glyphFontsReady = opened.fontsReady;
    // A picture whose download was cut off is asked for again once the server
    // is reached.
    context.teardowns.own(
      ServerReturnWatch(
        context.backend.reachable,
        opened.assets.media.connectivityRestored,
      ),
      (watch) => watch.dispose(),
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
    context
      ..catalog = EmojiCatalog(await context.emojiStructure)
      ..keywords = BundledKeywordSource(context.emojiLoader);
  },
  // The probe's verdicts and the atlas plan are over the same glyphs:
  // the catalogue's, unfiltered. The wait for the emoji font is started: the
  // first frame shows placeholders until it is there.
  'Probe the glyphs': (dependencies, context) {
    final environment = context.environment;
    context.glyphs = MediaStackComposition.probeGlyphs(
      teardowns: context.teardowns,
      start: context.start,
      glyphs: [
        for (final entry in context.catalog.entries) entry.base.sequence,
      ],
      storage: dependencies.keyValueStore,
      clock: dependencies.assets.clock,
      fontsReady: context.glyphFontsReady,
      cache: environment.glyphCache,
      artVersion: environment.config.emojiArtVersion,
      diskCache: environment.config.diskCache,
    );
  },
  // Before the panel sources, whose emoji page lists the packs after them.
  'Make the emoji sources': (dependencies, context) {
    context.emoji = PacksComposition.emoji(
      teardowns: context.teardowns,
      catalog: context.catalog,
      keywords: context.keywords,
      loader: context.emojiLoader,
      recents: context.stores.recents,
      preferences: context.stores.preferences,
      glyphSupport: context.glyphs.probe,
      languages: context.environment.languages,
      known: context.known,
    );
  },
  // Awaited, on the device only: the user's packs it holds are looked up, so
  // the panel's first open and a sticker the first chat shows have them at
  // once. The server is asked behind it, started: before the first frame only
  // where the device holds nothing to show meanwhile.
  'Make the panel sources': (dependencies, context) async {
    final InitializationContext(:teardowns, :stores, :emoji, :giphy) = context;
    final sources = await PacksComposition.panel(
      teardowns: teardowns,
      server: context.backend.library,
      reachable: context.backend.reachable,
      held: stores.heldContent,
      library: stores.library,
      seed: stores.packSeed,
      corpus: context.corpus,
      giphy: giphy,
      known: context.known,
      emojiSource: emoji.source,
      firstGifs: dependencies.lab.firstGifs,
    );
    unawaited(
      context.start(
        "the account's packs",
        afterFirstFrame: stores.heldContent.record.value.installed.isNotEmpty,
        sources.packs.load,
      ),
    );
    final previews = teardowns.own(
      ContentPreviewController(library: stores.library),
      (previews) => previews.dispose(),
    );
    // Off, a preview's menu is over the dim alone.
    final previewBlur = dependencies.lab.tuning.previewBlur;
    void applyBlur() => previews.blursBackground = previewBlur.value;
    applyBlur();
    previewBlur.addListener(applyBlur);
    teardowns.add(() => previewBlur.removeListener(applyBlur));
    dependencies.panel = PacksComposition.content(
      catalog: context.catalog,
      emoji: emoji,
      sources: sources,
      giphy: giphy,
      previews: previews,
      recents: stores.recents,
      library: stores.library,
      preferences: stores.preferences,
      keyboardHeights: stores.keyboardHeights,
      dockWidths: stores.dockWidths,
      assets: dependencies.assets,
      media: context.media,
      glyphs: context.glyphs,
      trace: dependencies.lab.trace,
    );
  },
  // What is not local downloads through the engine's tracked transfers
  // before it is copied out.
  'Start the saver': (dependencies, context) {
    final tracked = context.localTransfers;
    final opener =
        context.environment.fileOpener ?? PlatformFileOpener.create();
    final saver = context.environment.startSaver(transfers: tracked);
    final environment = context.environment;
    final editor = dependencies.editor = EditorDependencies(
      edits: context.edits,
      sent: context.outbox.sentEdits!,
      kept: context.stores.keptEdits,
      moving: MovingContentSource(
        fetcher: context.fetcher,
        startLottie: environment.startLottieEngine,
        startVideo: environment.startVideoEngine,
      ),
      panel: dependencies.panel,
      clipboard: dependencies.clipboard,
    );
    final pictures = dependencies.pictures = context.teardowns.own(
      AppPictures(editor),
      (pictures) => pictures.dispose(),
    );
    dependencies
      ..files = DeviceFiles(saver: saver, localContent: tracked, opener: opener)
      // The last of what a chat takes is there.
      ..chat = ChatComposition.dependencies(
        account: dependencies.account,
        notifications: dependencies.notifications,
        audio: dependencies.audio,
        playback: dependencies.playback,
        transcription: dependencies.transcription,
        speech: dependencies.speech,
        recording: dependencies.recording,
        stores: dependencies.chatStores,
        reactions: context.reactions,
        panel: dependencies.panel,
        editor: editor,
        pictures: pictures,
        files: dependencies.files,
        assets: dependencies.assets,
        warmPreviews: context.pipeline.warmPreviews,
        deviceLibrary: context.deviceLibrary,
        captures: CaptureCache(store: context.bytes),
        messageCache: dependencies.messageCache,
        sentFiles: context.sentFiles,
        outgoingMedia: context.outgoingMedia,
        clipboard: dependencies.clipboard,
        storage: dependencies.keyValueStore,
        journal: dependencies.journal,
        config: dependencies.config,
        lab: dependencies.lab,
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
    dependencies.wallpaperArtwork = AppWallpaper.artworkOf(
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
    final page = dependencies.panel.emoji.collections;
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
