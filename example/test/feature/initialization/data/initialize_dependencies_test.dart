/// The composition root: what it builds, in which order, and who frees what.
library;

import 'dart:async';
import 'dart:io';

import 'package:chat_scroll_view_example/src/backend/fake/account_backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/static_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/video_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/app/data/app_stores.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/emoji_panel_page.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/app_migrator.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_context.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialize_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/debug_tools_lab.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/lottie_playback.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/video_playback.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_client.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_gif_source.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:glyph_atlas/glyph_atlas.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx/testing.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' hide RecordingDiagnostics;
import 'package:mpx_library/testing.dart';
import 'package:panel_catalog/panel_catalog.dart' show PanelCatalogViewport;

import '../../../support/disposal_watch.dart';
import '../../../support/test_dependencies.dart';

/// A key-value store that logs each read into [log] with the others' reads.
final class _LoggingStore implements KeyValueStore {
  _LoggingStore(this.log);

  final List<String> log;
  final _inner = FakeKeyValueStore();

  @override
  Future<StoredValue?> read(String namespace, String key) {
    log.add('kv:$namespace');
    return _inner.read(namespace, key);
  }

  @override
  Future<void> write(String namespace, String key, StoredValue value) =>
      _inner.write(namespace, key, value);

  @override
  Future<void> remove(String namespace, String key) =>
      _inner.remove(namespace, key);
}

/// A store whose reads fail.
final class _FailingStore implements KeyValueStore {
  @override
  Future<StoredValue?> read(String namespace, String key) =>
      Future.error(StateError('unreadable'));

  @override
  Future<void> write(String namespace, String key, StoredValue value) async {}

  @override
  Future<void> remove(String namespace, String key) async {}
}

/// The app's steps, in their order: a run that does not own the process runs
/// these and nothing else.
const _steps = [
  'Open the diagnostics journal',
  'Compose the lab',
  'Start reading the emoji catalogue',
  'Connect to database',
  'Shrink database',
  'Migrate app from previous version',
  'Open the bytes store',
  'Load the stores',
  'Compose the sound',
  'Start the media decoders',
  'Load the corpus and Giphy',
  'Follow the device',
  'Place the edits',
  'Compose the media pipeline',
  'Follow the connection',
  'Connect the backend',
  'Open the outbox',
  'Open the edits',
  'Sync the account',
  'Ask for the reactions',
  'Show the notifications',
  'Compose the playback',
  'Compose the speech',
  'Compose the transcripts',
  'Open the asset cache',
  'Follow the pause policies',
  'Load the emoji catalogue',
  'Probe the glyphs',
  'Make the emoji sources',
  'Make the panel sources',
  'Start the saver',
  'Prepare the wallpaper artwork',
  "Load the panel's collections",
];

/// The run failed at [step] (any, without one) with an error [error]
/// matches.
Matcher _failsWith(Matcher error, {String? step}) => throwsA(
  isA<InitializationStepError>()
      .having((failure) => failure.error, 'error', error)
      .having((failure) => failure.step, 'step', step ?? anything),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the panel\'s collections are loaded before it first opens', () async {
    // Loaded on the first open, every section showed a row of placeholders
    // and then jumped to its size.
    final dependencies = await createTestDependencies();
    addTearDown(dependencies.dispose);

    final source = dependencies.panel.emoji.collections;
    expect(source.collections.value, isNotEmpty);
    for (final collection in source.collections.value) {
      expect(
        collection.contents,
        isNot(isA<CollectionContents$Idle>()),
        reason: '${collection.id} waits for the panel',
      );
    }
    // A load in flight answers with its own future.
    await Future.wait([
      for (final collection in source.collections.value)
        source.load(collection.id),
    ]);
    for (final collection in source.collections.value) {
      expect(
        collection.contents,
        isA<CollectionContents$Loaded>(),
        reason: '${collection.id}',
      );
    }
  });

  group('composition order', () {
    test('the key-value store is read before any data source reads the '
        "catalogue; only the catalogue's structure is read from the run's "
        'start', () async {
      final log = <String>[];

      final dependencies = await $initializeDependencies(
        environment: testEnvironment(
          storage: _LoggingStore(log),
          loader: (key) {
            log.add('asset:${key.split('/').last}');
            return rootBundle.loadString(key);
          },
        ),
      );
      addTearDown(dependencies.dispose);

      // The structure is no source's: it is read while the database opens.
      final firstAsset = log.indexWhere(
        (entry) => entry.startsWith('asset:') && !entry.contains('structure'),
      );
      expect(
        log.indexWhere((entry) => entry.contains('structure')),
        lessThan(log.indexWhere((entry) => entry.startsWith('kv:'))),
        reason: '$log',
      );
      final lastRead = log.lastIndexWhere((entry) => entry.startsWith('kv:'));
      expect(firstAsset, isPositive, reason: 'the stores read first: $log');
      expect(lastRead, lessThan(firstAsset), reason: '$log');
      expect(
        log.where((entry) => entry.startsWith('kv:')).toSet(),
        containsAll(<String>{
          'kv:${AppStores.recentsNamespace}',
          'kv:${AppStores.libraryNamespace}',
          'kv:${AppStores.preferencesNamespace}',
          'kv:panel_presentation',
        }),
      );
    });

    test('the stores arrive loaded: what an earlier launch saved is there '
        'when the sources are', () async {
      final storage = FakeKeyValueStore();
      final first = await createTestDependencies(storage: storage);
      await first.panel.recents.record(
        const ContentKey.unicode('\u{1F44D}'),
        kind: SemanticKind.unicodeEmoji,
      );
      first.dispose();

      final second = await createTestDependencies(storage: storage);
      addTearDown(second.dispose);

      expect(second.panel.recents.recents(SemanticKind.unicodeEmoji), [
        const ContentKey.unicode('\u{1F44D}'),
      ]);
      await second.panel.emoji.emoji.load(CollectionId.recent);
      await Future<void>.value();
      final recent = second.panel.emoji.emoji.collections.value.firstWhere(
        (collection) => collection.id == CollectionId.recent,
      );
      expect(recent.contents, isA<CollectionContents$Loaded>());
    });
  });

  group('the content library', () {
    test('keeps the host\'s limits: 5 favourite stickers, 200 saved GIFs, '
        '30 recent stickers', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);

      expect(
        dependencies.panel.packs.library.limits,
        const LibraryLimits(
          favouriteStickers: 5,
          savedGifs: 200,
          recentStickers: 30,
        ),
      );
    });

    test('arrives loaded: what an earlier launch kept is there', () async {
      final storage = FakeKeyValueStore();
      final first = await createTestDependencies(storage: storage);
      final sticker = LottieStickerPack.stickers.first.key;
      final gif = VideoStickerPack.gifs.first.key;
      final outcomes = [
        first.panel.packs.library
            .apply(LibraryEdit.favouriteSticker(sticker))
            .outcome,
        first.panel.packs.library.apply(LibraryEdit.saveGif(gif)).outcome,
      ];
      expect(await Future.wait(outcomes), [
        EditOutcome.committed,
        EditOutcome.committed,
      ]);
      first.dispose();

      final second = await createTestDependencies(storage: storage);
      addTearDown(second.dispose);

      expect(second.panel.packs.library.favouriteStickers.value, [sticker]);
      expect(second.panel.packs.library.savedGifs.value, [gif]);
    });
  });

  group('the pack source', () {
    test('serves a bundled pack by the id its stickers name', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);
      final sticker = LottieStickerPack.stickers.first;

      final lookup = await dependencies.panel.packs.source.lookup(
        sticker.descriptor.pack!,
      );

      expect(lookup, PackLookup.found(LottieStickerPack.pack));
    });

    test('serves a corpus pack by the id its stickers name', () async {
      final dir = Directory.systemTemp.createTempSync('corpus_packs');
      addTearDown(() => dir.deleteSync(recursive: true));
      Directory('${dir.path}/fox').createSync();
      File('${dir.path}/fox/0.json').writeAsStringSync('{}');
      final corpus = await CorpusStickerPack.load(
        bundle: rootBundle,
        directory: dir.path,
      );
      final dependencies = await createTestDependencies(corpus: corpus);
      addTearDown(dependencies.dispose);
      final fox = corpus.packs.singleWhere((pack) => pack.folder == 'fox');

      final lookup = await dependencies.panel.packs.source.lookup(
        fox.stickers.single.descriptor.pack!,
      );

      expect(lookup, PackLookup.found(fox.pack));
    });

    test('answers not found for an id no source has', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);

      expect(
        await dependencies.panel.packs.source.lookup(const PackId('nowhere')),
        PackLookup.notFound,
      );
    });
  });

  group('the Lottie decoder', () {
    // A starter that records what it was given and hands out a fake decoder.
    late FakeDecoder decoder;
    late int closed;
    PlaybackClock? givenClock;
    Listenable? givenPressure;
    String? givenCacheDirectory;
    IBytesStore? givenBytesStore;

    Future<LottiePlayback?> start({
      required PlaybackClock clock,
      required Listenable memoryPressure,
      FrameTexturePool? textures,
      String? cacheDirectory,
      IBytesStore? bytesStore,
    }) async {
      givenClock = clock;
      givenPressure = memoryPressure;
      givenCacheDirectory = cacheDirectory;
      givenBytesStore = bytesStore;
      return LottiePlayback(decoder: decoder, shutdown: [() async => closed++]);
    }

    setUp(() {
      decoder = FakeDecoder();
      closed = 0;
      givenClock = null;
      givenPressure = null;
    });

    // The app's cache in [root] when given; in memory without one.
    Future<Dependencies> create({
      LottiePlaybackStarter? startLottie,
      String? root,
      bool diskCache = true,
    }) => $initializeDependencies(
      environment: testEnvironment(
        storage: FakeKeyValueStore(),
        loader: rootBundle.loadString,
        clipboard: FakeRichClipboard(),
        startLottie: startLottie ?? start,
        cacheDirectory: switch (root) {
          final root? => (name) async => '$root/$name',
          null => null,
        },
        config: AppConfig(diskCache: diskCache),
        // The platform's signals have no plugin here; their channel's error
        // would land in whichever test runs then.
        deviceSignals: FakeDeviceSignals(),
      ),
    );

    test('is started on the clock and the memory pressure the app shares, '
        'and registered for vector animation', () async {
      final dependencies = await create();
      addTearDown(dependencies.dispose);

      expect(givenClock, same(dependencies.assets.clock));
      expect(givenPressure, same(dependencies.panel.emoji.memoryPressure));
      final sticker = LottieStickerPack.stickers.first;
      final binding = dependencies.assets.attach(
        sticker.key,
        const AssetSpec(pixelWidth: 128, pixelHeight: 128),
        const AssetProfile(animate: true),
      );
      addTearDown(binding.detach);
      for (var i = 0; i < 200 && decoder.decodes.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(decoder.decodes, isNotEmpty);
      expect(
        decoder.decodes.first.request.descriptor,
        sticker.descriptor.mediaDescriptor,
      );
    });

    test('keeps its frames in the folder for them, counted by the bytes '
        'store, else in memory', () async {
      final without = await create();
      addTearDown(without.dispose);
      expect(givenCacheDirectory, isNull);

      final root = Directory.systemTemp.createTempSync('lottie_frames');
      addTearDown(() => root.deleteSync(recursive: true));
      final with_ = await create(root: root.path);
      addTearDown(with_.dispose);
      expect(givenCacheDirectory, '${root.path}/media/lottie_frames');
      expect(givenBytesStore, isNotNull);
    });

    test('is given no cache directory when the disk caches are off', () async {
      final root = Directory.systemTemp.createTempSync('lottie_frames');
      addTearDown(() => root.deleteSync(recursive: true));
      final dependencies = await create(root: root.path, diskCache: false);
      addTearDown(dependencies.dispose);

      expect(givenCacheDirectory, isNull);
    });

    test('is closed once, when the dependencies are disposed', () async {
      final dependencies = await create();

      dependencies.dispose();
      dependencies.dispose();

      expect(closed, 1);
    });

    test('is closed when a later step fails the boot', () async {
      await expectLater(
        $initializeDependencies(
          environment: testEnvironment(
            storage: FakeKeyValueStore(),
            loader: (key) async => throw StateError('no catalogue'),
            startLottie: start,
          ),
        ),
        _failsWith(isStateError),
      );

      expect(closed, 1);
    });

    group('whose close fails', () {
      late List<FlutterErrorDetails> reported;

      setUp(() {
        reported = [];
        final previous = FlutterError.onError;
        FlutterError.onError = reported.add;
        addTearDown(() => FlutterError.onError = previous);
      });

      Future<LottiePlayback?> failing({
        required PlaybackClock clock,
        required Listenable memoryPressure,
        FrameTexturePool? textures,
        String? cacheDirectory,
        IBytesStore? bytesStore,
      }) async => LottiePlayback(
        decoder: decoder,
        shutdown: [() async => throw StateError('engine would not close')],
      );

      test('is reported once when the dependencies are disposed', () async {
        final dependencies = await create(startLottie: failing);

        dependencies.dispose();
        dependencies.dispose();
        await Future<void>.delayed(Duration.zero);

        expect(reported, hasLength(1));
        expect(reported.single.exception, isA<StateError>());
      });

      test('is reported once when a later step fails the boot', () async {
        await expectLater(
          $initializeDependencies(
            environment: testEnvironment(
              storage: FakeKeyValueStore(),
              loader: (key) async => throw StateError('no catalogue'),
              startLottie: failing,
              // As above: only the Lottie close may be reported.
              deviceSignals: FakeDeviceSignals(),
            ),
          ),
          _failsWith(isStateError),
        );
        await Future<void>.delayed(Duration.zero);

        expect(reported, hasLength(1));
        expect(reported.single.exception, isA<StateError>());
      });
    });

    test('is left unregistered when the platform has none: the app boots '
        'and its other packs still play', () async {
      final dependencies = await create(
        startLottie:
            ({
              required clock,
              required memoryPressure,
              textures,
              cacheDirectory,
              bytesStore,
            }) async => null,
      );
      addTearDown(dependencies.dispose);

      expect(dependencies.assets.clock, isNotNull);
      expect(decoder.decodes, isEmpty);
      expect(
        dependencies.panel.emoji.collections.collections.value,
        isNotEmpty,
      );
    });
  });

  group('the video decoder', () {
    // A starter that records what it was given and hands out a fake decoder.
    late FakeDecoder decoder;
    late int closed;
    PlaybackClock? givenClock;
    Listenable? givenPressure;

    Future<VideoPlayback?> start({
      required PlaybackClock clock,
      required Listenable memoryPressure,
      FrameTexturePool? textures,
    }) async {
      givenClock = clock;
      givenPressure = memoryPressure;
      return VideoPlayback(decoder: decoder, shutdown: [() async => closed++]);
    }

    setUp(() {
      decoder = FakeDecoder();
      closed = 0;
      givenClock = null;
      givenPressure = null;
    });

    Future<Dependencies> create({VideoPlaybackStarter? startVideo}) =>
        createTestDependencies(startVideo: startVideo ?? start);

    test('is started on the clock and the memory pressure the app shares, '
        'and registered for video', () async {
      final dependencies = await create();
      addTearDown(dependencies.dispose);

      expect(givenClock, same(dependencies.assets.clock));
      expect(givenPressure, same(dependencies.panel.emoji.memoryPressure));
      final item = VideoStickerPack.stickers.first;
      final binding = dependencies.assets.attach(
        item.key,
        const AssetSpec(pixelWidth: 128, pixelHeight: 128),
        const AssetProfile(animate: true),
      );
      addTearDown(binding.detach);
      for (var i = 0; i < 200 && decoder.decodes.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(decoder.decodes, isNotEmpty);
      expect(
        decoder.decodes.first.request.descriptor,
        item.descriptor.mediaDescriptor,
      );
    });

    test('is closed once, when the dependencies are disposed', () async {
      final dependencies = await create();

      dependencies.dispose();
      dependencies.dispose();

      expect(closed, 1);
    });

    test('is closed when a later step fails the boot', () async {
      await expectLater(
        $initializeDependencies(
          environment: testEnvironment(
            storage: FakeKeyValueStore(),
            loader: (key) async => throw StateError('no catalogue'),
            startLottie:
                ({
                  required clock,
                  required memoryPressure,
                  textures,
                  cacheDirectory,
                  bytesStore,
                }) async => null,
            startVideo: start,
          ),
        ),
        _failsWith(isStateError),
      );

      expect(closed, 1);
    });

    test('is left unregistered when the platform has none: the app boots '
        'and its other packs still play', () async {
      final dependencies = await create(
        startVideo:
            ({required clock, required memoryPressure, textures}) async => null,
      );
      addTearDown(dependencies.dispose);

      expect(decoder.decodes, isEmpty);
      expect(
        dependencies.panel.emoji.collections.collections.value,
        isNotEmpty,
      );
    });
  });

  group('the still decoder', () {
    // Stills are the engine's image codecs' work, so they need no native
    // library: they decode with the Lottie decoder absent, as on the web.
    test('is registered beside the animated image one, with no Lottie '
        'decoder', () async {
      final dependencies = await $initializeDependencies(
        environment: testEnvironment(
          storage: FakeKeyValueStore(),
          loader: rootBundle.loadString,
          clipboard: FakeRichClipboard(),
          startLottie:
              ({
                required clock,
                required memoryPressure,
                textures,
                cacheDirectory,
                bytesStore,
              }) async => null,
        ),
      );
      addTearDown(dependencies.dispose);

      for (final (key, animated) in [
        (StaticStickerPack.stickers.first.key, false),
        (AnimatedEmojiPack.emoji.first.key, true),
      ]) {
        final binding = dependencies.assets.attach(
          key,
          const AssetSpec(pixelWidth: 96, pixelHeight: 96),
          const AssetProfile(animate: true),
        );
        addTearDown(binding.detach);
        for (
          var i = 0;
          i < 300 && binding.readiness.stage != AssetStage.full;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }

        expect(binding.readiness.stage, AssetStage.full, reason: '$key');
        expect(binding.paintable.isAnimated, animated, reason: '$key');
      }
    });
  });

  group("the server's files", () {
    const photo = BundledPhotos.harbour;

    // What the photo is is known by then, as of one in a message: its file is
    // what the server is asked for.
    Future<AssetBinding> attach(
      Dependencies dependencies, {
      void Function()? before,
    }) async {
      await dependencies.panel.known.resolve([photo.key]);
      before?.call();
      final binding = dependencies.assets.attach(
        photo.key,
        const AssetSpec(pixelWidth: 96, pixelHeight: 96),
        const AssetProfile(animate: false),
      );
      addTearDown(binding.detach);
      return binding;
    }

    Future<void> until(bool Function() isSo) async {
      for (var i = 0; i < 500 && !isSo(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }

    test('a picture whose server does not answer keeps the preview it came '
        'with, and is whole once the server is reached', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);
      final silent = (dependencies.account.backend as AccountBackend$Fake)
          .serverLink
          .silent;
      final binding = await attach(
        dependencies,
        before: () => silent.value = true,
      );

      await until(() => binding.lastError != null);
      expect(binding.lastError, isNotNull);
      expect(binding.readiness.stage, AssetStage.preview);

      silent.value = false;
      await until(() => binding.readiness.stage == AssetStage.full);
      expect(binding.readiness.stage, AssetStage.full);
    });

    test('one the server refuses keeps its preview too', () async {
      final dependencies = await createTestDependencies(
        serverRefusals: {ChatServerRequest.file: 'not_now'},
      );
      addTearDown(dependencies.dispose);
      final binding = await attach(dependencies);

      await until(() => binding.lastError != null);
      expect(binding.readiness.stage, AssetStage.preview);
    });

    test('a slow one shows its preview meanwhile', () async {
      final dependencies = await createTestDependencies(
        serverLatency: const Duration(milliseconds: 100),
      );
      addTearDown(dependencies.dispose);
      final binding = await attach(dependencies);

      await until(() => binding.readiness.stage != AssetStage.none);
      expect(binding.readiness.stage, AssetStage.preview);
      await until(() => binding.readiness.stage == AssetStage.full);
      expect(binding.readiness.stage, AssetStage.full);
    });
  });

  group('the steps', () {
    test("run in their order, each timed, and only the app's when the run "
        'does not own the process', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);

      expect([
        for (final step in dependencies.initializationMetrics.steps) step.name,
      ], _steps);
    });

    test('a step that fails names itself, frees what the earlier steps made '
        'and rethrows once every close has settled', () async {
      // What the environment hands in is the test's, made before the watch.
      final environment = testEnvironment(
        loader: (key) async => throw StateError('no catalogue'),
      );
      final watch = DisposalWatch();
      addTearDown(watch.stop);

      await expectLater(
        $initializeDependencies(environment: environment),
        _failsWith(isStateError, step: 'Load the emoji catalogue'),
      );
      expect(watch.undisposed, isEmpty);
    });

    test('a store that cannot be read fails its step the same way', () async {
      final environment = testEnvironment(storage: _FailingStore());
      final watch = DisposalWatch();
      addTearDown(watch.stop);

      await expectLater(
        $initializeDependencies(environment: environment),
        _failsWith(
          isA<ParallelWaitError<Object?, Object?>>(),
          step: 'Load the stores',
        ),
      );
      expect(watch.undisposed, isEmpty);
    });

    for (final step in _steps) {
      test('a failure at "$step" frees everything made before it', () async {
        var lottieClosed = 0;
        final environment = testEnvironment(
          startLottie:
              ({
                required clock,
                required memoryPressure,
                textures,
                cacheDirectory,
                bytesStore,
              }) async => LottiePlayback(
                decoder: FakeDecoder(),
                shutdown: [() async => lottieClosed++],
              ),
        );
        final watch = DisposalWatch();
        addTearDown(watch.stop);

        await expectLater(
          $initializeDependencies(
            environment: environment,
            beforeStep: (name) {
              if (name == step) throw StateError('failed at $name');
            },
          ),
          _failsWith(isStateError, step: step),
        );

        expect(watch.undisposed, isEmpty);
        final lottieMade =
            _steps.indexOf(step) > _steps.indexOf('Start the media decoders');
        expect(lottieClosed, lottieMade ? 1 : 0);
      });
    }
  });

  group('work started behind the first frame', () {
    test('the run does not wait for it, and its readiness settles once it '
        'ends', () async {
      final held = Completer<void>();
      final begun = <String>[];
      final dependencies = await $initializeDependencies(
        environment: testEnvironment(),
        beforeStarted: (work) {
          begun.add(work);
          return held.future;
        },
      );
      addTearDown(dependencies.dispose);

      expect(
        begun,
        containsAll(['the database shrink', "the panel's collections"]),
      );
      expect(dependencies.startedWork.keys, containsAll(begun));
      var settled = 0;
      for (final readiness in dependencies.startedWork.values) {
        unawaited(readiness.then((_) => settled++));
      }
      await pumpEventQueue();
      expect(settled, 0, reason: 'every started work is still held');

      held.complete();
      await Future.wait(dependencies.startedWork.values);
      expect(settled, dependencies.startedWork.length);
    });

    test('the work for after the first frame waits for it; the rest '
        'begins with the run', () async {
      final frame = Completer<void>();
      final begun = <String>[];
      final dependencies = await $initializeDependencies(
        environment: testEnvironment(firstFrame: () => frame.future),
        beforeStarted: (work) async => begun.add(work),
      );
      addTearDown(dependencies.dispose);
      await pumpEventQueue();
      const afterFrame = [
        'the database shrink',
        "the panel's collections",
        'the saver report',
      ];
      expect(begun, isNot(anyElement(isIn(afterFrame))));
      expect(begun, contains('the emoji font wait'));

      frame.complete();
      await Future.wait(dependencies.startedWork.values);
      expect(begun, containsAll(afterFrame));
    });

    test('work for after the first frame does not begin once the app is '
        'disposed', () async {
      final frame = Completer<void>();
      final begun = <String>[];
      final dependencies = await $initializeDependencies(
        environment: testEnvironment(firstFrame: () => frame.future),
        beforeStarted: (work) async => begun.add(work),
      );
      dependencies.dispose();
      frame.complete();
      await Future.wait(dependencies.startedWork.values);
      expect(begun, isNot(contains('the database shrink')));
    });

    test('a failure is journaled, the run and the app go on, and its '
        'readiness settles without an error', () async {
      final diagnostics = RecordingDiagnostics.install();
      final dependencies = await $initializeDependencies(
        environment: testEnvironment(),
        beforeStarted: (work) async {
          if (work == 'the database shrink') throw StateError('disk full');
        },
      );
      addTearDown(dependencies.dispose);
      await dependencies.startedWork['the database shrink'];

      final failed = diagnostics
          .whereCategory(ChatEventCategory.startup)
          .single;
      expect(failed.op, InitializationOp.startedWorkFailed);
      expect(failed.level, ChatEventLevel.warning);
      expect(failed.fields['work'], 'the database shrink');
      expect(failed.error, isStateError);
    });

    test("the catalogue is read from the run's start, and the step that "
        'needs it waits for that read', () async {
      final log = <String>[];
      final structure = Completer<void>();
      final run = $initializeDependencies(
        environment: testEnvironment(
          loader: (key) async {
            log.add('read:$key');
            if (key.contains('structure')) await structure.future;
            return rootBundle.loadString(key);
          },
        ),
        beforeStep: log.add,
      );
      var done = false;
      unawaited(run.then((_) => done = true));
      await pumpEventQueue();

      expect(
        log.indexWhere((line) => line.startsWith('read:')),
        lessThan(log.indexOf('Connect to database')),
        reason: 'read while the database opens',
      );
      expect(done, isFalse, reason: 'the catalogue step waits for the read');
      expect(log.last, 'Load the emoji catalogue');

      structure.complete();
      final dependencies = await run;
      addTearDown(dependencies.dispose);
      expect(dependencies.panel.emoji.catalog.entries, isNotEmpty);
    });
  });

  group('disposal order', () {
    test('is the reverse of the order things were made: the decoder closes '
        'after the scope that drew with it', () async {
      final events = <String>[];
      late Dependencies dependencies;
      bool scopeClosed() {
        try {
          dependencies.assets
              .attach(
                const ContentKey.document('1'),
                const AssetSpec(pixelWidth: 8, pixelHeight: 8),
                const AssetProfile(),
              )
              .detach();
          return false;
          // A closed scope refuses an attach.
          // ignore: avoid_catching_errors
        } on StateError {
          return true;
        }
      }

      dependencies = await createTestDependencies(
        startLottie:
            ({
              required clock,
              required memoryPressure,
              textures,
              cacheDirectory,
              bytesStore,
            }) async => LottiePlayback(
              decoder: FakeDecoder(),
              shutdown: [
                () async =>
                    events.add('lottie, scope closed: ${scopeClosed()}'),
              ],
            ),
      );

      dependencies.dispose();
      await pumpEventQueue();

      expect(events, ['lottie, scope closed: true']);
      expect(dependencies.isDisposed, isTrue);
    });

    test('a close that waits for the ones made after it starts once they '
        'have settled; the others start at once', () async {
      final stack = TeardownStack();
      final events = <String>[];
      final outboxClosing = Completer<void>();
      stack
        ..addAsync(
          'the store',
          () async => events.add('store'),
          afterDependents: true,
        )
        ..add(() => events.add('clock'))
        ..addAsync('the decoder', () async => events.add('decoder'))
        ..addAsync(
          'the outbox',
          () => outboxClosing.future.then((_) => events.add('outbox')),
        );

      stack.dispose();
      expect(events, [
        'decoder',
        'clock',
      ], reason: 'the outbox is still closing; the store waits for it');

      outboxClosing.complete();
      await pumpEventQueue();
      expect(events, ['decoder', 'clock', 'outbox', 'store']);
    });

    test('unwinding closes one after the other, each awaited', () async {
      final stack = TeardownStack();
      final events = <String>[];
      stack
        ..add(() => events.add('first made'))
        ..addAsync('the second', () async {
          await Future<void>.delayed(Duration.zero);
          events.add('second made');
        })
        ..add(() => events.add('third made'));

      await stack.unwind();

      expect(events, ['third made', 'second made', 'first made']);
    });
  });

  group('the pause policies', () {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();

    // The binding's lifecycle is process-wide state, and `hidden` turns its
    // frames off: give it back as found.
    tearDown(() {
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });

    Set<PlaybackPauseLayer> layers(Dependencies dependencies) =>
        dependencies.assets.clock.pausedLayers;

    test('on a desktop the window losing focus pauses the shared clock and '
        'getting it back resumes', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(layers(dependencies), isEmpty);

      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      expect(layers(dependencies), {PlaybackPauseLayer.appInactive});
      expect(dependencies.assets.clock.isPaused, isTrue);

      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(layers(dependencies), isEmpty);
    });

    test('on a phone a system sheet over the app (focus lost, still shown) '
        'leaves playback alone', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      expect(layers(dependencies), isEmpty);
      expect(dependencies.assets.clock.isPaused, isFalse);

      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(layers(dependencies), isEmpty);
    });

    test(
      'minimising pauses it twice over, and restoring clears both',
      () async {
        final dependencies = await createTestDependencies();
        addTearDown(dependencies.dispose);
        binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

        binding
          ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
          ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        expect(layers(dependencies), {
          PlaybackPauseLayer.appInactive,
          PlaybackPauseLayer.surfaceHidden,
        });

        binding
          ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
          ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        expect(layers(dependencies), isEmpty);
      },
    );

    test('the low power switch drives its layer: nothing in the example '
        'detects battery saving', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);
      expect(dependencies.lowPower.value, isFalse);

      dependencies.lowPower.value = true;
      expect(layers(dependencies), {PlaybackPauseLayer.lowPower});

      dependencies.lowPower.value = false;
      expect(layers(dependencies), isEmpty);
    });

    test('the system reduced-motion setting is reported on its layer but '
        'does not stop playback', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);
      addTearDown(
        binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );

      binding.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures.allOn;
      expect(layers(dependencies), {PlaybackPauseLayer.reducedMotion});
      expect(dependencies.assets.clock.isPaused, isFalse);

      binding.platformDispatcher.clearAccessibilityFeaturesTestValue();
      expect(layers(dependencies), isEmpty);
    });

    test('disposing the dependencies gives the clock back running', () async {
      final dependencies = await createTestDependencies();
      final clock = dependencies.assets.clock;
      binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      dependencies.lowPower.value = true;
      dependencies.activity.holdOverlay();
      expect(clock.pausedLayers, hasLength(4));

      dependencies.dispose();

      expect(clock.pausedLayers, isEmpty);
    });
  });

  group('what a screen reader says', () {
    test('every emoji the grid shows carries a spoken name in the app '
        'language', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);
      // The first section after the recents.
      final first = dependencies.panel.emoji.emoji.collections.value[1].id;
      await dependencies.panel.emoji.emoji.load(first);

      final loaded =
          dependencies.panel.emoji.emoji.collections.value
                  .firstWhere((c) => c.id == first)
                  .contents
              as CollectionContents$Loaded;
      final spoken = [
        for (final item in loaded.items) item.descriptor?.spokenName,
      ];
      expect(
        spoken.first,
        'широко улыбается',
        reason: 'ru is the first language',
      );
      expect(spoken, everyElement(isNotNull));
    });
  });

  group('the atlas plan', () {
    Future<(Dependencies, List<Collection>)> loaded() async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);
      for (final collection
          in dependencies.panel.emoji.emoji.collections.value) {
        await dependencies.panel.emoji.emoji.load(collection.id);
      }
      // Loaded is published a microtask after the ask.
      await Future<void>.delayed(Duration.zero);
      return (dependencies, dependencies.panel.emoji.emoji.collections.value);
    }

    test('lists every catalogue entry once, in palette order', () async {
      final (dependencies, collections) = await loaded();

      final plan = EmojiPanelPage.planGlyphs(
        collections,
        catalog: dependencies.panel.emoji.catalog,
        emojiSource: dependencies.panel.emoji.emoji,
      );

      expect(plan, isNotNull);
      expect(plan!.glyphs, [
        for (final entry in dependencies.panel.emoji.catalog.entries)
          entry.base.sequence,
      ]);
    });

    test('plans a chosen skin tone in the place of its emoji', () async {
      final (dependencies, _) = await loaded();
      final entry = dependencies.panel.emoji.catalog.entries.firstWhere(
        (entry) => entry.hasToneVariants,
      );
      final place = dependencies.panel.emoji.catalog.entries.indexOf(entry);

      await dependencies.panel.emoji.emoji.chooseVariant(
        entry,
        entry.variants.first.key,
      );
      final plan = EmojiPanelPage.planGlyphs(
        dependencies.panel.emoji.emoji.collections.value,
        catalog: dependencies.panel.emoji.catalog,
        emojiSource: dependencies.panel.emoji.emoji,
      );

      expect(plan!.glyphs[place], entry.variants.first.key.sequence);
      expect(plan.glyphs, isNot(contains(entry.base.sequence)));
      expect(
        plan.glyphs.length,
        dependencies.panel.emoji.catalog.entries.length,
      );
    });

    test('there is none while a collection is still loading', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);

      expect(
        EmojiPanelPage.planGlyphs(
          dependencies.panel.emoji.emoji.collections.value,
          catalog: dependencies.panel.emoji.catalog,
          emojiSource: dependencies.panel.emoji.emoji,
        ),
        isNull,
      );
    });
  });

  group('the disk caches', () {
    late Directory dir;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('disk_caches');
      addTearDown(() => dir.deleteSync(recursive: true));
    });

    // Services with Giphy over a client that answers every file with one
    // byte, every disk tier given a folder under [dir].
    Future<Dependencies> create({required bool diskCache}) async {
      final dependencies = await $initializeDependencies(
        environment: testEnvironment(
          storage: FakeKeyValueStore(),
          loader: rootBundle.loadString,
          clipboard: FakeRichClipboard(),
          startLottie:
              ({
                required clock,
                required memoryPressure,
                textures,
                cacheDirectory,
                bytesStore,
              }) async => null,
          startVideo:
              ({required clock, required memoryPressure, textures}) async =>
                  null,
          glyphCache: GlyphCacheStore.forPlatform('${dir.path}/glyphs'),
          giphyHttpClient: MockClient(
            (_) async => http.Response.bytes([1], 200),
          ),
          cacheDirectory: (name) async => '${dir.path}/$name',
          databaseDirectory: () async => '${dir.path}/database',
          config: AppConfig(diskCache: diskCache, giphyApiKey: 'test-key'),
        ),
      );
      addTearDown(dependencies.dispose);
      return dependencies;
    }

    final clip = GiphyClip(
      id: 'a',
      title: 'a cat',
      url: Uri.parse('https://media.example/a.mp4'),
      width: 200,
      height: 100,
      thumbnailUrl: Uri.parse('https://media.example/a.still.gif'),
    );

    // Fetches the still and the file of [clip], as the pipeline would.
    Future<void> fetch(Dependencies dependencies) async {
      final giphy = dependencies.panel.media.giphy!..remember([clip]);
      await giphy.prepareStills([clip], within: const Duration(seconds: 1));
      await giphy
          .fetcher(otherwise: const _NoFetcher())
          .fetch(
            FetchRequest(
              descriptor: giphy.describe(clip).mediaDescriptor!,
              part: FetchPart.content,
              priority: AssetPriority.visible,
              cancellation: CancellationToken(),
            ),
          );
    }

    // The files under [dir] once the writes under way have landed.
    Future<List<String>> files() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return [
        for (final entry in dir.listSync(recursive: true))
          if (entry is File) entry.path.substring(dir.path.length),
      ];
    }

    // The start does not wait for the sweeps, so neither for a fixed time.
    Future<void> gone(String name) async {
      for (var i = 0; i < 250 && (await files()).contains(name); i++) {}
      expect(await files(), isNot(contains(name)));
    }

    test('keep what was fetched when on', () async {
      final dependencies = await create(diskCache: true);

      await fetch(dependencies);

      expect(dependencies.panel.emoji.glyphCache, isNotNull);
      // A fetch does not wait for its disk write, so wait for the files the
      // bytes store keeps under the clip's media key rather than a fixed
      // time: its still and its file.
      bool kept(List<String> names) =>
          names.any((name) => name.contains('/http_bytes/thumbnail-remote-')) &&
          names.any((name) => name.contains('/http_bytes/remote-'));
      for (var i = 0; i < 250 && !kept(await files()); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(kept(await files()), isTrue, reason: '${await files()}');
    });

    test(
      'are all off with the switch: no glyph pages, no Giphy files',
      () async {
        final dependencies = await create(diskCache: false);

        await fetch(dependencies);

        expect(dependencies.panel.emoji.glyphCache, isNull);
        expect(await files(), isEmpty);
      },
    );

    test('lose the prepared files a killed run left', () async {
      File('${dir.path}/attach/kept-1.mp4')
        ..createSync(recursive: true)
        ..writeAsStringSync('of an earlier run');
      await Future<void>.delayed(const Duration(milliseconds: 300));

      await create(diskCache: true);

      await gone('/attach/kept-1.mp4');
    });

    test('lose the excerpts a killed run left', () async {
      File('${dir.path}/excerpts/excerpt-1.mp4')
        ..createSync(recursive: true)
        ..writeAsStringSync('of an earlier run');
      // As old as another run's file is.
      await Future<void>.delayed(const Duration(milliseconds: 300));

      await create(diskCache: true);

      await gone('/excerpts/excerpt-1.mp4');
    });

    test('keep the message cache in a SQLite file of its folder', () async {
      final dependencies = await create(diskCache: true);
      final cache = dependencies.messageCache;
      const chat = CachedChatId('backend.1');

      await cache.write(chat, 0, 63, [
        CachedMessage(
          id: 1,
          sender: 's',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
          body: '{}',
        ),
      ]);

      expect((await cache.read(chat, 0, 63)).complete, isTrue);
      expect(await files(), contains('/database/app.sqlite'));
    });

    test('keep the app database\'s values across a launch: the second is no '
        'first launch', () async {
      final first = await create(diskCache: true);
      expect(
        first.database.getKey<int>(AppMigrator.versionMajorKey),
        AppMigrator.current.major,
      );
      first.dispose();
      await first.database.close();

      // The message cache file of the builds before the app database: the
      // second launch is no first launch, so it is not looked for again.
      final legacy = File('${dir.path}/message_cache/messages.sqlite')
        ..createSync(recursive: true);
      await create(diskCache: true);

      expect(legacy.existsSync(), isTrue);
    });

    test('delete the message cache file of the builds before the app '
        'database on the first launch', () async {
      final legacy = File('${dir.path}/message_cache/messages.sqlite')
        ..createSync(recursive: true)
        ..writeAsStringSync('an old cache');

      final dependencies = await create(diskCache: true);

      expect(legacy.existsSync(), isFalse);
      expect(Directory('${dir.path}/message_cache').existsSync(), isFalse);
      expect(
        dependencies.database.getKey<int>(AppMigrator.versionMajorKey),
        AppMigrator.current.major,
      );
    });
  });

  group('the stickers and GIF page sources', () {
    List<CollectionId> ids(CollectionSource source) => [
      for (final collection in source.collections.value) collection.id,
    ];

    test('list the favourite and the recent stickers, then the bundled '
        'demo packs, installed on the first run', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);

      expect(ids(dependencies.panel.media.stickers), [
        CollectionId.faved,
        CollectionId.recent,
        CollectionId.set(LottieStickerPack.packId.value),
        CollectionId.set(StaticStickerPack.packId.value),
        CollectionId.set(VideoStickerPack.packId.value),
      ]);
    });

    test('a removed demo pack stays removed on the next run', () async {
      final storage = FakeKeyValueStore();
      final first = await createTestDependencies(storage: storage);
      first.panel.packs.library.apply(
        const LibraryEdit.removePack(
          LottieStickerPack.packId,
          PackKind.stickers,
        ),
      );
      first.dispose();

      final second = await createTestDependencies(storage: storage);
      addTearDown(second.dispose);

      expect(
        second.panel.packs.library.installStateOf(LottieStickerPack.packId),
        PackInstallState.notInstalled,
      );
    });

    test('the emoji page lists the shipped emoji pack as installed, and '
        'loses it when it is removed', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);
      const pack = CollectionId.set('noto_animated_emoji');

      expect(ids(dependencies.panel.emoji.collections), contains(pack));
      expect(
        dependencies.panel.packs.library.installStateOf(
          const PackId('noto_animated_emoji'),
        ),
        PackInstallState.installed,
      );

      dependencies.panel.packs.library.apply(
        const LibraryEdit.removePack(
          PackId('noto_animated_emoji'),
          PackKind.emoji,
        ),
      );

      expect(ids(dependencies.panel.emoji.collections), isNot(contains(pack)));
    });

    test(
      'the shipped packs are installed once: one removed stays removed',
      () async {
        final storage = FakeKeyValueStore();
        final first = await createTestDependencies(storage: storage);
        first.panel.packs.library.apply(
          const LibraryEdit.removePack(
            PackId('noto_animated_emoji'),
            PackKind.emoji,
          ),
        );
        first.dispose();
        // The removal's write queues behind the seed's: a next run starts
        // after it lands.
        await pumpEventQueue();

        final second = await createTestDependencies(storage: storage);
        addTearDown(second.dispose);

        expect(
          second.panel.packs.library.installStateOf(
            const PackId('noto_animated_emoji'),
          ),
          PackInstallState.notInstalled,
        );
      },
    );

    test('list a local corpus after the favourites and the recents, a pack '
        'each', () async {
      final dir = Directory.systemTemp.createTempSync('corpus_services');
      addTearDown(() => dir.deleteSync(recursive: true));
      Directory('${dir.path}/fox').createSync();
      File('${dir.path}/fox/0.json').writeAsStringSync('{}');
      final corpus = await CorpusStickerPack.load(
        bundle: rootBundle,
        directory: dir.path,
      );
      final dependencies = await createTestDependencies(corpus: corpus);
      addTearDown(dependencies.dispose);

      // Pick the on-disk pack by folder: a developer may have linked corpus
      // files into the (gitignored) bundled assets folder, which add packs.
      final fox = corpus.packs.singleWhere((pack) => pack.folder == 'fox');
      expect(ids(dependencies.panel.media.stickers), [
        CollectionId.faved,
        CollectionId.recent,
        for (final pack in corpus.packs) pack.id,
        for (final id in const ['demo_lottie', 'demo_still', 'demo_video'])
          CollectionId.set(id),
      ]);
      expect(ids(dependencies.panel.media.stickers), contains(fox.id));
      expect(dependencies.panel.describe(fox.stickers.single.key), isNotNull);
    });

    test('list Giphy\'s trending after the recents when there is a key, and '
        'no bundled clips', () async {
      final dependencies = await createTestDependencies(
        config: const AppConfig(giphyApiKey: 'test-key'),
        giphyHttpClient: MockClient((_) async => http.Response('', 503)),
      );
      addTearDown(dependencies.dispose);

      expect(ids(dependencies.panel.media.gifs), [
        CollectionId.recent,
        GiphyGifSource.id,
      ]);
      expect(dependencies.panel.media.gifSearch, isNotNull);
      expect(dependencies.panel.media.giphy, isNotNull);
    });

    test('suggest Giphy\'s trending alone to a search with no text', () async {
      final dependencies = await createTestDependencies(
        config: const AppConfig(giphyApiKey: 'test-key'),
        giphyHttpClient: MockClient((_) async => http.Response('', 503)),
      );
      addTearDown(dependencies.dispose);

      expect(ids(dependencies.panel.media.gifSuggestions!), [
        GiphyGifSource.id,
      ]);
    });

    test('list the recent GIFs alone without a key: no search, no bundled '
        'clips', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);

      expect(ids(dependencies.panel.media.gifs), [CollectionId.recent]);
      expect(dependencies.panel.media.gifSearch, isNull);
      expect(dependencies.panel.media.gifSuggestions, isNull);
      expect(dependencies.panel.media.giphy, isNull);
    });

    List<ContentKey> keysOf(CollectionSource source, CollectionId id) =>
        switch (source.collections.value
            .singleWhere((collection) => collection.id == id)
            .contents) {
          CollectionContents$Loaded(:final items) => [
            for (final item in items) item.key,
          ],
          _ => const [],
        };

    test('show a sent sticker as a recent once the host commits, not '
        'before', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);
      final sticker = LottieStickerPack.stickers.first;

      dependencies.panel.packs.library.apply(
        LibraryEdit.addRecentSticker(sticker.key),
      );
      expect(
        keysOf(dependencies.panel.media.stickers, CollectionId.recent),
        isEmpty,
      );

      dependencies
        ..panel.recentsShown.commit()
        ..panel.packs.libraryShown.commit();
      expect(keysOf(dependencies.panel.media.stickers, CollectionId.recent), [
        sticker.key,
      ]);
    });

    test(
      'list the favourite stickers, and not again among the recents',
      () async {
        final dependencies = await createTestDependencies();
        addTearDown(dependencies.dispose);
        final star = LottieStickerPack.stickers.first.key;
        final sun = StaticStickerPack.stickers.first.key;

        dependencies.panel.packs.library
          ..apply(LibraryEdit.addRecentSticker(star))
          ..apply(LibraryEdit.addRecentSticker(sun))
          ..apply(LibraryEdit.favouriteSticker(star));
        dependencies
          ..panel.recentsShown.commit()
          ..panel.packs.libraryShown.commit();

        expect(keysOf(dependencies.panel.media.stickers, CollectionId.faved), [
          star,
        ]);
        expect(keysOf(dependencies.panel.media.stickers, CollectionId.recent), [
          sun,
        ]);
      },
    );

    test('list the saved GIFs as the GIF page\'s recents, apart from the '
        'stickers', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);
      final clip = VideoStickerPack.clips.first;

      dependencies.panel.packs.library.apply(LibraryEdit.saveGif(clip.key));
      dependencies
        ..panel.recentsShown.commit()
        ..panel.packs.libraryShown.commit();
      // A clip of no pack: the server says what it is.
      await pumpEventQueue();

      expect(keysOf(dependencies.panel.media.gifs, CollectionId.recent), [
        clip.key,
      ]);
      expect(
        keysOf(dependencies.panel.media.stickers, CollectionId.recent),
        isEmpty,
      );
    });
  });

  group('the emoji page source', () {
    test('lists the animated emoji pack after the catalogue\'s categories, '
        'and no sticker pack', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);

      final ids = [
        for (final collection
            in dependencies.panel.emoji.collections.collections.value)
          collection.id,
      ];
      expect(ids.first, CollectionId.recent);
      expect(ids.last, AnimatedEmojiPack.id);
      expect(ids.whereType<CollectionId$Category>(), isNotEmpty);
      for (final pack in [
        LottieStickerPack.id,
        StaticStickerPack.id,
        VideoStickerPack.id,
      ]) {
        expect(ids, isNot(contains(pack)));
      }
    });

    test('lists an animated emoji in the recents, described, beside the '
        'unicode ones', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);
      final rocket = AnimatedEmojiPack.emoji.last;
      await dependencies.panel.recents.record(
        const ContentKey.unicode('😀'),
        kind: SemanticKind.unicodeEmoji,
      );
      await dependencies.panel.recents.record(
        rocket.key,
        kind: SemanticKind.unicodeEmoji,
      );
      dependencies.panel.recentsShown.commit();

      await dependencies.panel.emoji.collections.load(CollectionId.recent);
      await Future<void>.delayed(Duration.zero);

      final recents =
          dependencies.panel.emoji.collections.collections.value.first;
      final items = (recents.contents as CollectionContents$Loaded).items;
      expect(items.map((item) => item.key), [
        rocket.key,
        const ContentKey.unicode('😀'),
      ]);
      expect(items.first.descriptor, rocket.descriptor);
    });
  });

  group('loading stages', () {
    test('an SVG document\'s preview never downloads: the scope shows only '
        'what is already here', () async {
      final dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);
      const document = MediaDescriptor(
        key: MediaKey.remote('doc'),
        kind: MediaKind.vectorImage,
        byteSize: 2048,
      );

      expect(dependencies.assets.autoDownload, same(dependencies.autoDownload));
      expect(
        dependencies.autoDownload.decide(
          document,
          SvgDocumentPreview.downloadContext,
        ),
        AutoDownload.manual,
      );
      expect(
        dependencies.autoDownload.decide(document, AutoDownloadContext.groups),
        AutoDownload.now,
      );
    });

    test('the media scope downloads by the platform\'s rules over the '
        'device\'s network class', () async {
      final signals = FakeDeviceSignals(network: NetworkClass.metered);
      addTearDown(signals.dispose);
      final dependencies = await $initializeDependencies(
        environment: testEnvironment(
          storage: FakeKeyValueStore(),
          loader: rootBundle.loadString,
          clipboard: FakeRichClipboard(),
          deviceSignals: signals,
        ),
      );
      addTearDown(dependencies.dispose);

      expect(dependencies.assets.autoDownload, same(dependencies.autoDownload));
      // A 12 MB clip on a metered network: over the metered limit, a
      // playable head only (it would download whole on an unmetered one).
      expect(
        dependencies.autoDownload.decide(
          const MediaDescriptor(
            key: MediaKey.remote('clip'),
            kind: MediaKind.video,
            byteSize: 12 * 1024 * 1024,
          ),
          AutoDownloadContext.groups,
        ),
        AutoDownload.prefix,
      );
      // A clip of unknown size waits for the user, a sticker never does.
      expect(
        dependencies.autoDownload.decide(
          const MediaDescriptor(
            key: MediaKey.remote('clip'),
            kind: MediaKind.video,
          ),
          AutoDownloadContext.groups,
        ),
        AutoDownload.manual,
      );
      expect(
        dependencies.autoDownload.decide(
          const MediaDescriptor(
            key: MediaKey.remote('sticker'),
            kind: MediaKind.vectorAnimation,
          ),
          AutoDownloadContext.groups,
        ),
        AutoDownload.now,
      );
    });

    test('the panel\'s catalogue previews always download, whatever their '
        'size or the network', () async {
      final signals = FakeDeviceSignals(network: NetworkClass.roaming);
      addTearDown(signals.dispose);
      final dependencies = await $initializeDependencies(
        environment: testEnvironment(
          storage: FakeKeyValueStore(),
          loader: rootBundle.loadString,
          clipboard: FakeRichClipboard(),
          deviceSignals: signals,
        ),
      );
      addTearDown(dependencies.dispose);

      for (final descriptor in const [
        MediaDescriptor(
          key: MediaKey.remote('gif'),
          kind: MediaKind.animatedImage,
        ),
        MediaDescriptor(
          key: MediaKey.remote('clip'),
          kind: MediaKind.video,
          byteSize: 80 * 1024 * 1024,
        ),
        MediaDescriptor(key: MediaKey.remote('still'), kind: MediaKind.still),
      ]) {
        expect(
          dependencies.autoDownload.decide(
            descriptor,
            PanelCatalogViewport.catalogDownloadContext,
          ),
          AutoDownload.now,
          reason: '${descriptor.kind}',
        );
      }
      // The same GIF sent in a chat on a roaming network waits for the user.
      expect(
        dependencies.autoDownload.decide(
          const MediaDescriptor(
            key: MediaKey.remote('gif'),
            kind: MediaKind.animatedImage,
          ),
          AutoDownloadContext.groups,
        ),
        AutoDownload.manual,
      );
    });

    test('leave the signals they were given to their owner', () async {
      final signals = FakeDeviceSignals();
      addTearDown(signals.dispose);
      final dependencies = await $initializeDependencies(
        environment: testEnvironment(
          storage: FakeKeyValueStore(),
          loader: rootBundle.loadString,
          clipboard: FakeRichClipboard(),
          deviceSignals: signals,
        ),
      );
      dependencies.dispose();

      signals.network.value = NetworkClass.roaming;
      expect(signals.network.value, NetworkClass.roaming);
    });
  });

  group('the media saver', () {
    test('is made once by the starter, without tracked transfers when no '
        'engine is composed, and reported as wired at boot', () async {
      final diagnostics = RecordingDiagnostics.install();
      final made = <FakeMediaSaver>[];
      final transfersGiven = <TrackedTransfers?>[];
      final dependencies = await createTestDependencies(
        startSaver: ({transfers}) {
          transfersGiven.add(transfers);
          final saver = FakeMediaSaver(transfers: transfers);
          made.add(saver);
          return saver;
        },
      );
      addTearDown(dependencies.dispose);
      await pumpEventQueue();

      expect(made, hasLength(1));
      expect(dependencies.files.saver, same(made.single));
      expect(transfersGiven, [null], reason: 'a fake outbox opens no engine');
      final wired = diagnostics.events.singleWhere(
        (event) => event.op == ChatSaveOp.saverWired,
      );
      expect(wired.fields['transfers'], isFalse);
      expect(wired.fields['subfolder'], isTrue);
    });

    test("is the one the save debug panel's actions save through", () async {
      RecordingDiagnostics.install();
      final saver = FakeMediaSaver();
      final dependencies = await createTestDependencies(
        startSaver: ({transfers}) => saver,
      );
      addTearDown(dependencies.dispose);

      final job = await (dependencies.lab.debugTools! as DebugTools$Lab)
          .saveActions
          .saveDemoTo(ChatSaveWiring.downloads);
      await job!.results;

      expect(saver.batches.single.destination, ChatSaveWiring.downloads);
    });
  });

  group('disposal', () {
    test('it frees what it made and is idempotent', () async {
      final dependencies = await createTestDependencies();
      var notified = 0;
      dependencies.panel.recents.changes.addListener(() => notified++);

      dependencies
        ..dispose()
        ..dispose();

      expect(dependencies.isDisposed, isTrue);
      expect(
        () => dependencies.assets.attach(
          const ContentKey.document('1'),
          const AssetSpec(pixelWidth: 8, pixelHeight: 8),
          const AssetProfile(),
        ),
        throwsStateError,
        reason: 'the asset cache is closed',
      );
      await dependencies.panel.recents.record(
        const ContentKey.unicode('\u{1F44D}'),
        kind: SemanticKind.unicodeEmoji,
      );
      expect(notified, 0, reason: 'the stores are closed');
    });

    test('what a host hands in is left alone', () async {
      final storage = FakeKeyValueStore();
      final dependencies = await createTestDependencies(storage: storage);
      await dependencies.panel.emoji.preferences.setSelectedPageId('emoji');

      dependencies.dispose();

      expect(storage.entries, isNotEmpty);
      expect(
        await storage.read(AppStores.preferencesNamespace, 'preferences'),
        isNotNull,
      );
    });
  });

  test('the reactions there are: none on a first launch without a network, '
      "the server's once it is back, and at once at the next launch, without "
      'one too', () async {
    final storage = FakeKeyValueStore();
    FakeDeviceSignals offline() {
      final signals = FakeDeviceSignals(network: NetworkClass.none);
      addTearDown(signals.dispose);
      return signals;
    }

    final signals = offline();
    final first = await createTestDependencies(
      storage: storage,
      deviceSignals: signals,
    );
    addTearDown(first.dispose);
    final reactions = first.chat.reactions;
    await first.startedWork['the available reactions'];
    expect(reactions.order, isEmpty);

    final answered = Completer<void>();
    reactions.available.addListener(answered.complete);
    signals.network.value = NetworkClass.unmetered;
    await answered.future;
    expect(reactions.order.first, const Reaction.emoji('👍'));

    final second = await createTestDependencies(
      storage: storage,
      deviceSignals: offline(),
    );
    addTearDown(second.dispose);
    expect(second.chat.reactions.order, reactions.order);
  });

  test(
    'a configured emoji art version stands for the glyph probe\'s',
    () async {
      final dependencies = await createTestDependencies(
        config: const AppConfig(emojiArtVersion: 'os-2'),
      );
      addTearDown(dependencies.dispose);
      final probed = await createTestDependencies();
      addTearDown(probed.dispose);

      expect(await dependencies.panel.emoji.glyphArtVersion.read(), 'os-2');
      expect(
        probed.panel.emoji.glyphArtVersion,
        isNot(isA<FixedGlyphArtVersion>()),
      );
    },
  );
}

/// A fetcher for content nothing in the test asks it for.
final class _NoFetcher implements ContentFetcher {
  const _NoFetcher();

  @override
  Future<FetchedContent> fetch(FetchRequest request) =>
      Future.error(StateError('not asked for: ${request.descriptor.key}'));

  @override
  bool needsDownload(MediaKey key) => false;
}
