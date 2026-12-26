import 'dart:async';

import 'package:attach_sheet/attach_sheet.dart'
    show AttachVideoFiles, IntakeItems;
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/created_stickers.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/capture_media.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/platform/library_players.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/known_content.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart' show EditFiles;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_player/mpx_player.dart' show PlayerPool, PlayerSourcesOf;
import 'package:mpx_transfer/mpx_transfer.dart' show SourceBytes;
import 'package:mpx_ui/mpx_ui.dart' show EditedFetcher;

/// The asset pipeline of every picture the app draws, and the parts that
/// feed it: where each key's bytes come from, and what is known of the
/// content before anyone asks.
///
/// The fetcher is a chain, each link taking its own keys and handing the
/// rest on: the user's outgoing media, the edited photos, the device library,
/// the camera's captures, the files picked in the confirm box, the stickers
/// the user made, then Giphy, the corpus and the bundle.
abstract final class MediaPipelineComposition {
  /// Composes the pipeline over [decoders] and the stores, and registers
  /// what it makes on [teardowns].
  ///
  /// [bytesClient] is the bytes store's HTTP client when Giphy made one; the
  /// captures read through it, or through one made here. Everything [known]
  /// describes is told to the pipeline now, so it needs no content resolver
  /// for it, and fetched from where [known] says it is; what [known] learns
  /// later is fetched too, and told to the pipeline by whoever adds it
  /// ([know]). [edits] holds the edited photos.
  static ({
    AssetPipeline pipeline,
    ContentFetcher fetcher,
    OutgoingMedia outgoingMedia,
  })
  compose({
    required TeardownStack teardowns,
    required DeviceLibrary deviceLibrary,
    required IBytesStore bytes,
    required HttpBytesClient? bytesClient,
    required DecoderRegistry decoders,
    required GiphyContent? giphy,
    required KnownContent known,
    required EditFiles edits,
  }) {
    // The camera's captures are kept in the bytes store under local keys:
    // the pipeline reads their pictures from there.
    final captureClient =
        bytesClient ??
        teardowns.ownAsync<HttpBytesClient>(
          HttpBytesClient(),
          (client) => client.close(),
          what: 'the captures\' HTTP client',
        );
    late final AssetPipeline pipeline;
    // The user's outgoing media, before the server has it: its keys are the
    // outbox's items', and its pictures come from where each was picked (the
    // library, a capture, a file), through the routes below.
    final outgoingMedia = OutgoingMedia(
      know: (descriptor) => pipeline.know(descriptor),
      warmPreview: (descriptor) => pipeline.warmPreview(descriptor),
    );
    deviceLibrary
      ..captures = bytes
      ..outgoing = outgoingMedia;
    // Giphy first, then the corpus, then the bundle: each takes its own
    // keys and hands the rest on.
    final fetcher = outgoingMedia.route(
      _EditedRoute(
        EditedFetcher(edits),
        _LibraryRoute(
          deviceLibrary,
          CaptureMedia.fetcher(
            store: bytes,
            client: captureClient,
            otherwise: deviceLibrary.picked.route(
              CreatedStickers.fetcher(
                edits,
                otherwise: known.fetcher(rootBundle),
              ),
              readBlob: (handle) => SourceBytes.blob(handle).read(),
            ),
          ),
        ),
      ),
    );
    pipeline = teardowns.own(
      AssetPipeline(
        fetcher: fetcher,
        decoders: decoders,
        // A chat of a few hundred media messages: each content's blurred
        // preview stays decoded (about 6 KB each, 6 MB in all), so content
        // scrolled back to draws its preview at once, before its picture.
        limits: const AssetPipelineLimits(decodedPreviews: 1024),
        resolver: switch (giphy) {
          final giphy? => ContentMediaResolver(
            giphy.resolver(otherwise: BundledPacks.resolver()),
          ),
          null => null,
        },
        previews: BytesCachePreviewStore(bytes),
      ),
      (pipeline) => pipeline.dispose(),
    );
    know(pipeline, known.descriptors);
    return (pipeline: pipeline, fetcher: fetcher, outgoingMedia: outgoingMedia);
  }

  /// Tells [pipeline] of the media [descriptors] describe.
  static void know(
    AssetPipeline pipeline,
    Iterable<ContentDescriptor> descriptors,
  ) {
    for (final descriptor in descriptors) {
      if (descriptor.mediaDescriptor case final media?) pipeline.know(media);
    }
  }
}

/// The device photo library, made on its first use where an adapter exists
/// (Android, iOS), and the players its videos play on.
///
/// The attach sheet's Gallery, the pipeline's library keys and the viewers'
/// players all read the one library here; whichever reads first makes it.
final class DeviceLibrary {
  /// A library [make] makes, on the first read: the platform's where it has
  /// one, unless given.
  DeviceLibrary({MediaLibrary? Function()? make}) : _make = make ?? _platform;

  final MediaLibrary? Function() _make;
  MediaLibrary? _$library;
  bool _$made = false;

  static MediaLibrary? _platform() =>
      !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)
      ? PlatformMediaLibrary()
      : null;

  /// The device library, made on this read if nothing made it yet; null on
  /// a platform without an adapter.
  MediaLibrary? get library {
    if (!_$made) _$library = _make();
    _$made = true;
    return _$library;
  }

  /// The players the viewers play videos on: the [library]'s videos (each
  /// read in place), the camera's captures and the chat's clips; null
  /// without a library or a native player. Made with the first read.
  PlayerPool? get players => library == null ? null : editorPlayers;

  /// The same players for the media editor, which plays a picked file too
  /// ([pickedVideos]): there without a library as well (a desktop); null
  /// without a native player.
  PlayerPool? get editorPlayers => $libraryPlayers(
    library,
    captures: captures,
    arbiter: sound,
    route: playerSources,
  );

  /// Where a player reads each key's file: the user's picked and outgoing
  /// media where they are, the chats' own files ([files]), and the rest as
  /// [otherwise] says.
  PlayerSourcesOf playerSources(PlayerSourcesOf otherwise) {
    final sourcesOf = files?.call(otherwise) ?? otherwise;
    return pickedVideos.route(outgoing?.players(sourcesOf) ?? sourcesOf);
  }

  /// Where the players read the files of the chats' messages; set before the
  /// first of them plays.
  PlayerSourcesOf Function(PlayerSourcesOf otherwise)? files;

  /// Whether there are [editorPlayers], without making them.
  bool get canEditVideos => $hasLibraryPlayers;

  /// What was picked as files: the confirm box's items and their pictures.
  final IntakeItems picked = IntakeItems();

  /// The videos picked as files that are open in the editor.
  final AttachVideoFiles pickedVideos = AttachVideoFiles();

  /// The capture cache's store, where the players read captured videos.
  IBytesStore? captures;

  /// The user's outgoing media: an item's video plays from where it was
  /// picked until the server has it.
  OutgoingMedia? outgoing;

  /// The app's one sound arbiter, which the players file their claims with.
  /// A pool without it makes one of its own over the same platform.
  SoundArbiter? sound;

  /// Frees the players and the library, if they were made.
  void dispose() {
    $disposeLibraryPlayers();
    unawaited(_$library?.dispose());
  }
}

/// Sends the edited photos' keys to their files and every other key on.
final class _EditedRoute implements ContentFetcher {
  _EditedRoute(this._edited, this._otherwise);

  final EditedFetcher _edited;
  final ContentFetcher _otherwise;

  ContentFetcher _of(MediaKey key) =>
      EditedFetcher.handles(key) ? _edited : _otherwise;

  @override
  Future<FetchedContent> fetch(FetchRequest request) =>
      _of(request.descriptor.key).fetch(request);

  @override
  bool needsDownload(MediaKey key) => _of(key).needsDownload(key);
}

/// Sends the device library's keys to its fetcher and every other key on.
final class _LibraryRoute implements ContentFetcher {
  _LibraryRoute(this._device, this._otherwise);

  final DeviceLibrary _device;
  final ContentFetcher _otherwise;

  // A library key's picture is a use of the library: it is made here if
  // nothing made it yet. Waiting for the attach sheet or a player to make
  // it left every picked item of a message restored after a restart
  // without its picture (its preview alone) until one of them did.
  LibraryFetcher? _libraryFor(MediaKey key) =>
      switch (LibraryFetcher.handles(key) ? _device.library : null) {
        final library? => LibraryFetcher(library),
        null => null,
      };

  @override
  Future<FetchedContent> fetch(FetchRequest request) =>
      switch (_libraryFor(request.descriptor.key)) {
        final library? => library.fetch(request),
        null => _otherwise.fetch(request),
      };

  @override
  bool needsDownload(MediaKey key) => switch (_libraryFor(key)) {
    final library? => library.needsDownload(key),
    null => _otherwise.needsDownload(key),
  };
}
