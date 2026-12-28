import 'dart:async';

import 'package:chat_scroll_view_example/src/common/util/start_work.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/controller/scrolling_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/emoji_glyph_probe.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/lottie_playback.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/video_playback.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/playback_tuning.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart' show KeyValueStore;
import 'package:emoji_data/emoji_data.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart' show PaintingBinding;
import 'package:glyph_atlas/glyph_atlas.dart';
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_svg/mpx_svg.dart';
import 'package:panel_catalog/panel_catalog.dart' show PanelCatalogViewport;

/// What [MediaStackComposition.startDecoders] makes: the decoders and what
/// they share with the scope and the glyph atlas. [textures] is null where
/// the platform has no texture host, or its switch is off.
typedef MediaDecoders = ({
  SystemMemoryPressure memoryPressure,
  PlaybackClock clock,
  ScrollingSurfaces scrolling,
  FrameTexturePool? textures,
  DecoderRegistry decoders,
});

/// What [MediaStackComposition.probeGlyphs] makes: the probe, its observer of
/// the bake, and where the baked pages are kept and under which art version.
typedef GlyphSupportParts = ({
  MissingGlyphProbe probe,
  GlyphBakeObserver bakeObserver,
  GlyphArtVersionSource artVersion,
  GlyphCacheStore? cache,
});

/// The process's media stack around the pipeline: the bytes store and the
/// decoders under it, the asset cache and the glyph probe over it, and the
/// rules for what downloads by itself.
abstract final class MediaStackComposition {
  /// The bytes store of fetched media (`http_bytes_cache`): Giphy's stills
  /// and clips, kept by last use under its own quotas, and the one budget the
  /// Lottie frame folder counts against (its `lottie_frames` quota). In
  /// memory without a [directory] (a test, the web, or the disk switched
  /// off).
  ///
  /// [routed] says whether the process routed the media side's diagnostics
  /// into its journal: opening installs the store's policy as the process's,
  /// so it is then the bridge into the media side's, and otherwise silent.
  static Future<IBytesStore> openBytes({
    required String? directory,
    required bool routed,
  }) async => switch (directory) {
    null => MemoryBytesCache(),
    final directory => await BytesCache.open(
      directory: directory,
      diagnostics: routed
          ? CacheDiagnosticsBridge.policy
          : const BytesDiagnostics.silent(),
    ),
  };

  /// Starts the decoders and what they are made over: the memory pressure,
  /// the clock and the texture pool, each registered on [teardowns] before
  /// the decoder that takes it.
  ///
  /// The texture host (ADR 043) is behind its switch [frameTextures]: off, or
  /// where the platform has none, there is no pool and every playing asset
  /// keeps its page slot. The decoders write into its textures, so it exists
  /// before them, and it outlives the scope, giving its idle textures back on
  /// memory pressure through it.
  ///
  /// [startLottie] and [startVideo] stand in for the platform's own, Lottie's
  /// on [lottieWorkers]. Each is probed by starting its engine; none (no
  /// library here) leaves its content at its placeholder. They close after
  /// the scope and the pipeline: dropping their entries frees what the
  /// decoder made. [cacheDirectory] answers the media's cache folder, or null
  /// to keep the Lottie frames in memory; they count against [bytes].
  static Future<MediaDecoders> startDecoders({
    required TeardownStack teardowns,
    required PlaybackTuning tuning,
    required MediaTrace trace,
    required IBytesStore bytes,
    required Future<String?> Function() cacheDirectory,
    required bool frameTextures,
    required int lottieWorkers,
    LottiePlaybackStarter? startLottie,
    VideoPlaybackStarter? startVideo,
  }) async {
    final memoryPressure = teardowns.own(
      SystemMemoryPressure(),
      (pressure) => pressure.dispose(),
    );
    final clock = teardowns.own(PlaybackClock(), (clock) => clock.dispose());
    final scrolling = teardowns.own(
      ScrollingSurfaces(),
      (scrolling) => scrolling.dispose(),
    );
    final platformTextureHost = frameTextures
        ? PlatformFrameTextureHost.forPlatform()
        : null;
    final textures = switch (platformTextureHost) {
      final host? => teardowns.own<FrameTexturePool>(
        FrameTexturePool(
          host: trace.textureHost(host, scrolling),
          scrolling: scrolling,
        ),
        (pool) => pool.dispose(),
      ),
      null => null,
    };
    trace.texturePool(textures);
    final lottieStarter =
        startLottie ??
        LottiePlayback.starter(
          workers: lottieWorkers,
          tuning: tuning,
          trace: trace,
        );
    final lottie = await lottieStarter(
      clock: clock,
      memoryPressure: memoryPressure,
      textures: textures,
      cacheDirectory: switch (await cacheDirectory()) {
        final root? => '$root/lottie_frames',
        null => null,
      },
      bytesStore: bytes,
    );
    if (lottie != null) {
      teardowns.ownAsync(
        lottie,
        (playback) => playback.close(),
        what: 'the Lottie playback',
      );
    }
    final videoStarter =
        startVideo ?? VideoPlayback.starter(tuning: tuning, trace: trace);
    final video = await videoStarter(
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
    return (
      memoryPressure: memoryPressure,
      clock: clock,
      scrolling: scrolling,
      textures: textures,
      decoders: _decoders(lottie: lottie, video: video, trace: trace),
    );
  }

  /// The asset cache over [pipeline] and the decoders' [stack].
  ///
  /// Its budgets follow the memory the platform grants the app (the chat's
  /// preset: a quarter of a phone's memory class for stills), read through
  /// [start] once the scope exists; the web and a platform that tells nothing
  /// keep fixed ones. `fontsReady` says whether the fonts that draw emoji as
  /// text are there: on the web the emoji font downloads, and the grid shows
  /// placeholders, not missing-glyph boxes, until it is ([probeGlyphs] sets
  /// it once its wait ends).
  static ({ContentAssetScope assets, ValueNotifier<bool> fontsReady})
  openAssets({
    required TeardownStack teardowns,
    required StartWork start,
    required AssetPipeline pipeline,
    required MediaDecoders stack,
    required AutoDownloadPolicy autoDownload,
    required TrackedTransfers? tracked,
  }) {
    final fontsReady = teardowns.own(
      ValueNotifier<bool>(!kIsWeb),
      (ready) => ready.dispose(),
    );
    final assets = teardowns.own(
      ContentAssetScope.withMedia(
        producer: pipeline,
        budgets: ContentAssetPresets.unreadChatBudgets,
        clock: stack.clock,
        memoryPressure: stack.memoryPressure,
        systemFonts: PaintingBinding.instance.systemFonts,
        textGlyphsReady: fontsReady,
        textures: stack.textures,
        autoDownload: autoDownload,
        tracked: tracked,
      ),
      // It leaves its texture pool to its owner.
      (scope) => scope.dispose(),
    );
    // The device's memory arrives over a channel; started, start-up does
    // not wait for it, and nothing is decoded yet when it lands.
    unawaited(
      start('the device memory read', () async {
        final memory = await DeviceMemory.read();
        if (teardowns.isClosed) return;
        assets.media.budgets = ContentAssetPresets.chatBudgets(
          appMemoryBytes: memory.appBytes,
          lowMemory: memory.lowRam,
        );
      }),
    );
    return (assets: assets, fontsReady: fontsReady);
  }

  /// The probe of which of [glyphs] the system cannot draw, and the atlas's
  /// cache under its art version: [artVersion] unless empty, but the one
  /// [cache] gives before either. [diskCache] off bakes in memory.
  ///
  /// The verdicts are kept in [storage]. [fontsReady] is set once the emoji
  /// font came or the wait for it gave up; on the web the probe then draws
  /// its own cells, resting while the surface is hidden on [clock].
  static GlyphSupportParts probeGlyphs({
    required TeardownStack teardowns,
    required StartWork start,
    required Iterable<String> glyphs,
    required KeyValueStore storage,
    required PlaybackClock clock,
    required ValueNotifier<bool> fontsReady,
    required ({GlyphCacheStore? cache, GlyphArtVersionSource? artVersion})
    Function()
    cache,
    required String artVersion,
    required bool diskCache,
  }) {
    final wiring = EmojiGlyphProbe.wireSystem(glyphs: glyphs, store: storage);
    final probe = teardowns.own(wiring.probe, (probe) => probe.dispose());
    final kept = cache();
    final webPass = kIsWeb
        ? teardowns.own(
            _webProbePass(
              probe,
              isPaused: () =>
                  clock.pausedLayers.contains(PlaybackPauseLayer.surfaceHidden),
            ),
            (pass) => pass.cancel(),
          )
        : null;
    // Started, the emoji font downloads while the app starts. Glyphs
    // drawn as text show once it came, or once the wait gave up (text
    // then, not placeholders for good): [fontsReady] is the grid's
    // readiness. The web probe pass runs only over the font: without it
    // there is nothing to judge the glyphs by.
    unawaited(
      start('the emoji font wait', () async {
        final arrived = await wiring.fontsSettled();
        if (teardowns.isClosed) return;
        fontsReady.value = true;
        if (arrived && webPass != null) {
          unawaited(start('the web glyph probe pass', webPass.run));
        }
      }),
    );
    return (
      probe: probe,
      bakeObserver: wiring.bakeObserver,
      artVersion:
          kept.artVersion ??
          switch (artVersion) {
            '' => wiring.artVersion,
            final fixed => FixedGlyphArtVersion(fixed),
          },
      cache: diskCache ? kept.cache : null,
    );
  }

  // The web bakes nothing, so the probe has no bake to share: it draws its
  // own cells, a few a frame, once the engine has the fonts that draw them
  // (the probe also distrusts a pass in which every cell is flagged).
  static PacedGlyphProbePass _webProbePass(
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

  // The decoders by kind.
  //
  // The emoji pack is animated WebP and the static stickers are PNG: both
  // are the engine's image codecs' work, whether or not Lottie runs here.
  // SVG is one more kind: drawn under the standard limits for content from
  // anywhere, also when it arrives described as a plain image (the image
  // codecs report it unsupported and the still's fallback draws it). The
  // [lottie] and [video] decoders are registered when the platform could
  // start them, each watched by [trace].
  static DecoderRegistry _decoders({
    required LottiePlayback? lottie,
    required VideoPlayback? video,
    required MediaTrace trace,
  }) {
    final svg = SvgDecoder();
    final decoders = DecoderRegistry()
      ..register(MediaKind.still, const ImageCodecDecoder())
      ..register(MediaKind.animatedImage, const ImageCodecDecoder())
      ..register(MediaKind.vectorImage, svg)
      ..registerFallback(MediaKind.still, svg);
    if (lottie != null) {
      decoders.register(
        MediaKind.vectorAnimation,
        trace.decoder(lottie.decoder, MediaKind.vectorAnimation),
      );
    }
    if (video != null) {
      decoders.register(
        MediaKind.video,
        trace.decoder(video.decoder, MediaKind.video),
      );
      if (video.fallback case final fallback?) {
        decoders.registerFallback(MediaKind.video, fallback);
      }
    }
    return decoders;
  }

  /// Loading stages, as the media stack composes them by default: this
  /// platform's auto-download limits per conversation class over the
  /// device's network class (stills whatever their size; a clip or an
  /// animation up to a size that shrinks on a metered or roaming network, a
  /// head only or a tap beyond it).
  ///
  /// The panel's catalogue previews are content to pick, not content
  /// someone sent: they download whatever their size and the network, so
  /// every cell can show its content.
  static NetworkAutoDownloadPolicy autoDownload(IDeviceSignals signals) =>
      NetworkAutoDownloadPolicy(
        signals,
        presets: AutoDownloadPresets.forPlatform(
          defaultTargetPlatform,
        ).withContext(PanelCatalogViewport.catalogDownloadContext, _always),
      );

  // The limits of content that downloads whatever its size and network.
  static const AutoDownloadNetworkLimits _always =
      AutoDownloadNetworkLimits.all(
        AutoDownloadLimits(
          still: AutoDownloadLimit.any(),
          video: AutoDownloadLimit.any(),
          animatedImage: AutoDownloadLimit.any(),
        ),
      );
}
