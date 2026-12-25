import 'package:chat_scroll_view_example/src/feature/media_stack/data/lottie_playback.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/playback_tuning.dart';
import 'package:flutter/foundation.dart';
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_lottie/mpx_lottie.dart' show LottieEngine;
import 'package:mpx_lottie/web.dart';

/// The web hook behind [LottiePlayback.start]: starts the WebAssembly Lottie
/// worker, which is the probe: it throws a `LottieUnavailable` when the files
/// are not served beside the page (see `example/README.md`), and then nothing
/// is registered.
///
/// The files are resolved against the page's url. There is no cache folder:
/// the frames are kept in memory only, whatever [cacheDirectory] says, so
/// nothing counts against [bytesStore]. There is one worker whatever
/// [workers] says, and neither [tuning] nor [trace] reaches it.
Future<LottiePlayback?> $startLottiePlayback({
  required PlaybackClock clock,
  required Listenable memoryPressure,
  FrameTexturePool? textures,
  String? cacheDirectory,
  IBytesStore? bytesStore,
  int workers = 0,
  PlaybackTuning tuning = PlaybackTuning.standard,
  MediaTrace trace = MediaTrace.none,
}) => LottiePlayback.startPixel(
  clock: clock,
  memoryPressure: memoryPressure,
  engineFactory: $startLottieEngine,
);

/// The web hook behind [LottiePlayback.startEngine]: a worker of its own.
Future<LottieEngine> $startLottieEngine() => JsLottieWorker.spawnFromUrls(
  workerUrl: Uri.parse('lottie/chat_lottie_worker.js'),
  wasmUrl: Uri.parse('lottie/chat_lottie.wasm'),
  wasmNoSimdUrl: Uri.parse('lottie/chat_lottie.nosimd.wasm'),
);
