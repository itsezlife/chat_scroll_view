import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

/// The app's transfer engine: one `Transfers` for the app, its entries in
/// the bytes store keyed as the media stack keys them, the platform's
/// system envelope worded in the app's language, and the uploads going to the
/// transports it is given.
abstract final class AppTransfers {
  /// Opens the engine over [store], with its journal in [directory] (in
  /// memory without one), told of the app's visibility by [lifecycle];
  /// [online] is the device's connectivity now, which [followNetwork]
  /// keeps feeding. A tracked download (a media cell's, a save's, a file
  /// opened) goes through [downloads]; without them there is none. An item sent unprepared is prepared through
  /// [preparation] in its publish job. [envelope] is the OS envelope
  /// `system` jobs run in ([platformEnvelope] unless given; none runs them
  /// in process); [l10n] words its notification.
  static Future<Transfers> open({
    required PlaybackLifecycleSource lifecycle,
    required List<UploadTransport> transports,
    required bool online,
    required AppLocalizations Function() l10n,
    IBytesStore? store,
    String? directory,
    TransferDownloads? downloads,
    HttpBytesClient? client,
    MediaPreparation? preparation,
    TransferEnvelope? envelope,
  }) => Transfers.open(
    cache: TransferBytesCache(keyOf: MpxStack.cacheKeyOf, store: store),
    lifecycle: lifecycle,
    directory: directory,
    downloads: downloads,
    envelope: switch (envelope ?? platformEnvelope()) {
      final envelope? => TransferEnvelopeSetup(
        envelope,
        config: envelopeConfigOf(l10n),
      ),
      null => null,
    },
    transports: transports,
    client: client,
    online: online,
    preparation: preparation,
  );

  /// The id of the transport to the development upload server (the transfer
  /// package's `tool/upload_server.dart`, run on a computer on the same
  /// network).
  static const String devServerTransportId = 'devServer';

  /// The engine's upload transports: [backend] alone, or, with a [devServer],
  /// tus to that server first (a job naming no transport takes the first)
  /// over [client], with [backend] after it.
  static List<UploadTransport> transportsFor({
    required UploadTransport backend,
    Uri? devServer,
    HttpBytesClient? client,
  }) => [
    if ((devServer, client) case (final server?, final client?))
      TusUploadTransport(
        id: devServerTransportId,
        endpoint: server.resolve('/tus/'),
        client: client,
        // The server names its file in a header of its own.
        remoteRef: (upload, headers) =>
            RemoteRef(headers['x-file-id'] ?? upload.pathSegments.last),
      ),
    backend,
  ];

  /// The envelope's notification. Its title, which also names the channel,
  /// is in the language the engine opened with; the progress line reads
  /// [l10n] each time.
  static TransferEnvelopeConfig envelopeConfigOf(
    AppLocalizations Function() l10n,
  ) => TransferEnvelopeConfig(
    title: l10n().transferTitle,
    text: l10n().transferText,
    cancelAllLabel: l10n().transferCancelAll,
    progressText: (progress) =>
        l10n().transferUploadsLeft(progress.jobs.length),
  );

  /// The platform's system envelope: Android and iOS have one; desktop and
  /// the web run every job in the process.
  static TransferEnvelope? platformEnvelope() {
    if (kIsWeb) return null;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => AndroidTransferEnvelope(),
      TargetPlatform.iOS => IosTransferEnvelope(),
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.fuchsia => null,
    };
  }

  /// Feeds [network] into [transfers] as its connectivity from now on; the
  /// returned function stops it.
  static VoidCallback followNetwork(
    Transfers transfers,
    ValueListenable<NetworkClass> network,
  ) {
    bool onlineNow() => network.value != NetworkClass.none;
    var online = onlineNow();
    void feed() {
      final now = onlineNow();
      if (now == online) return;
      online = now;
      transfers.connectivityChanged(online: now);
    }

    network.addListener(feed);
    return () => network.removeListener(feed);
  }
}
