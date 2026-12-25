import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/lab_media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/lottie_playback.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/video_playback.dart';
import 'package:flutter/foundation.dart';
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_svg/mpx_svg.dart';
import 'package:panel_catalog/panel_catalog.dart' show PanelCatalogViewport;

/// The process's media stack below the pipeline: the bytes store, the
/// decoders, and the rules for what downloads by itself.
abstract final class MediaStackSetup {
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

  /// The decoders by kind.
  ///
  /// The emoji pack is animated WebP and the static stickers are PNG: both
  /// are the engine's image codecs' work, whether or not Lottie runs here.
  /// SVG is one more kind: drawn under the standard limits for content from
  /// anywhere, also when it arrives described as a plain image (the image
  /// codecs report it unsupported and the still's fallback draws it). The
  /// [lottie] and [video] decoders are registered when the platform could
  /// start them.
  static DecoderRegistry decoders({
    required LottiePlayback? lottie,
    required VideoPlayback? video,
  }) {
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
    if (lottie != null) {
      decoders.register(
        MediaKind.vectorAnimation,
        traced(lottie.decoder, MediaKind.vectorAnimation),
      );
    }
    if (video != null) {
      decoders.register(
        MediaKind.video,
        traced(video.decoder, MediaKind.video),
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
