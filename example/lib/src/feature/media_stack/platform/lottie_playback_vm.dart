import 'dart:async';

import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/lab_media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/lottie_playback.dart';
import 'package:flutter/foundation.dart';
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:l/l.dart';
import 'package:mpx_core/frame_pool.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_lottie/mpx_lottie.dart';

/// The VM hook behind [LottiePlayback.start]: starts the render isolate,
/// which is the probe: it throws a [LottieUnavailable] naming why when the
/// library is missing or speaks another version.
///
/// [spawn] starts a pool of render isolates, as many as
/// `IsolateLottieEngine.defaultWorkers` says or the `LOTTIE_WORKERS` define
/// (1 to 4) asks, unless a test passes an engine of its own. The probe means "the engine could not start, for any reason": on
/// any failure it logs once, with the error's type, and answers null, so
/// nothing is registered and vector animations keep their placeholder.
///
/// The rendered frames are kept in a `FrameCache`: on disk under
/// [cacheDirectory] when there is one, in memory only when it is null. The
/// folder counts against [bytesStore]'s `lottie_frames` quota
/// (`BytesQuota.lottieFrames`): the cache reports what it holds, and the
/// store asks it to free files when that share or the whole store runs over,
/// so the cache keeps no disk budget of its own and the host no sweep. The
/// playback owns the cache and the registration, and ends both on close.
///
/// With [textures] (ADR 043) the render isolates also write playing
/// animations into the pool's platform textures; the scroll lab's `textures`
/// switch turns that off and on at run time.
Future<LottiePlayback?> $startLottiePlayback({
  required PlaybackClock clock,
  required Listenable memoryPressure,
  FrameTexturePool? textures,
  String? cacheDirectory,
  IBytesStore? bytesStore,
  Future<LottieSlotEngine> Function() spawn = _spawnRenderPool,
}) async {
  final LottieSlotEngine engine;
  try {
    engine = await spawn();
  } on Object catch (reason, stackTrace) {
    // The probe's answer, not a bug to propagate: whatever stopped the
    // engine starting, the app boots without stickers.
    LottiePlayback.reportUnavailable(reason, stackTrace);
    return null;
  }
  // One memory for the renderer and the atlas, native so the render isolate
  // can write it.
  final memory = NativeFramePageMemory();
  final cache = FrameCache(
    directoryPath: cacheDirectory,
    diskBudgetBytes: null,
    // A cache that cannot touch its folder serves from memory; saying so once
    // is enough (the cache reports only the first failure).
    onError: (error, stackTrace) =>
        l.w('The Lottie frame cache is memory only: $error', stackTrace),
  );
  // The folder's share of the one disk budget: usage reported as it
  // changes, files of earlier runs counted after the scan.
  final quota = cacheDirectory == null
      ? null
      : bytesStore?.registerQuota(
          BytesQuota.lottieFrames,
          onEvict: cache.evict,
        );
  void reportUsage() => quota?.reportUsage(cache.diskBytes.value);
  if (quota != null) {
    cache.diskBytes.addListener(reportUsage);
    unawaited(cache.scan());
  }
  final renderer = LottieFrameRenderer(
    engine: engine,
    memory: memory,
    cache: cache,
    textureHost: textures?.host,
  );
  final scheduler = LottieFrameScheduler(
    atlas: FrameAtlas<Object>(
      renderer: renderer,
      memory: memory,
      memoryPressure: memoryPressure,
      uploadTrace: DemoConfig.scrollLab ? LabMediaTrace.traceUpload : null,
    ),
    clock: clock,
    textures: textures,
    textureWriter: textures == null ? null : renderer,
  )..texturesEnabled = ScrollLab.textures.value;
  void applyTextures() => scheduler.texturesEnabled = ScrollLab.textures.value;
  if (DemoConfig.scrollLab) {
    LabMediaTrace.schedulers['lottie'] = scheduler.leasePlaces;
  }
  ScrollLab.textures.addListener(applyTextures);
  // The atlas goes first: its last batch may still be rendering. The cache
  // goes before the engine: it finishes the writes under way, and a render
  // still in flight then finds it disposed and stores nothing. The engine is
  // closed before the memory, because its isolate writes into it and a freed
  // page under a running render would be a native fault. Not the reverse of
  // creation, on purpose.
  return LottiePlayback(
    decoder: LottieDecoder(engine: engine, scheduler: scheduler, cache: cache),
    shutdown: [
      () => ScrollLab.textures.removeListener(applyTextures),
      scheduler.dispose,
      () {
        cache.diskBytes.removeListener(reportUsage);
        quota?.unregister();
      },
      cache.dispose,
      engine.close,
      memory.dispose,
    ],
  );
}

/// The VM hook behind [LottiePlayback.startEngine]: one render isolate, as its
/// frames are asked for one after another.
Future<LottieEngine> $startLottieEngine() =>
    IsolateLottieEngine.spawn(workers: 1);

/// The `LOTTIE_WORKERS` define: the render isolates to start, 0 (unset) for
/// the device's default. A build switch for an A/B arm, as the pool is fixed
/// at start.
const int _workersDefine = int.fromEnvironment('LOTTIE_WORKERS');

Future<LottieSlotEngine> _spawnRenderPool() => IsolateLottieEngine.spawn(
  workers: _workersDefine == 0
      ? IsolateLottieEngine.defaultWorkers
      : _workersDefine.clamp(1, IsolateLottieEngine.maxWorkers),
);
