import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/media_stack/data/lottie_playback.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/playback_tuning.dart';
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
/// [workers] asks for (0 for `IsolateLottieEngine.defaultWorkers`), unless a
/// test passes an engine of its own. The probe means "the engine could not start, for any reason": on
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
/// animations into the pool's platform textures; [tuning] turns that off and
/// on at run time. The uploads and leases are reported to [trace].
Future<LottiePlayback?> $startLottiePlayback({
  required PlaybackClock clock,
  required Listenable memoryPressure,
  FrameTexturePool? textures,
  String? cacheDirectory,
  IBytesStore? bytesStore,
  int workers = 0,
  PlaybackTuning tuning = PlaybackTuning.standard,
  MediaTrace trace = MediaTrace.none,
  Future<LottieSlotEngine> Function()? spawn,
}) async {
  final LottieSlotEngine engine;
  try {
    engine = await (spawn?.call() ?? _spawnRenderPool(workers));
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
      uploadTrace: trace.uploads,
    ),
    clock: clock,
    textures: textures,
    textureWriter: textures == null ? null : renderer,
  )..texturesEnabled = tuning.textures.value;
  void applyTextures() => scheduler.texturesEnabled = tuning.textures.value;
  trace.scheduler('lottie', scheduler.leasePlaces);
  tuning.textures.addListener(applyTextures);
  // The atlas goes first: its last batch may still be rendering. The cache
  // goes before the engine: it finishes the writes under way, and a render
  // still in flight then finds it disposed and stores nothing. The engine is
  // closed before the memory, because its isolate writes into it and a freed
  // page under a running render would be a native fault. Not the reverse of
  // creation, on purpose.
  return LottiePlayback(
    decoder: LottieDecoder(engine: engine, scheduler: scheduler, cache: cache),
    shutdown: [
      () => tuning.textures.removeListener(applyTextures),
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

// [workers] is fixed for the pool's life: 0 is the device's default.
Future<LottieSlotEngine> _spawnRenderPool(int workers) =>
    IsolateLottieEngine.spawn(
      workers: workers == 0
          ? IsolateLottieEngine.defaultWorkers
          : workers.clamp(1, IsolateLottieEngine.maxWorkers),
    );
