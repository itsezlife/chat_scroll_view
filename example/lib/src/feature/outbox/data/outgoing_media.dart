import 'dart:async';
import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_content_source.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/platform/local_file.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_ui/mpx_ui.dart' show EditedKeys;
import 'package:uuid/uuid.dart';

/// The media of the user's outgoing messages before the server has it.
///
/// A media cell reads an item's upload by the media key its content key
/// maps to (`content_assets`' mapping), which is one-to-one only for a
/// `document` key and its `remote` media key; a picked asset's or a
/// capture's own key has no content key at all. So each outgoing item gets
/// a key minted here ([mint]), a `remote` one the chat can name, under
/// which the upload is tracked and the picture is cached; [route] fetches
/// that picture from the item's real source ([know]), and [players] tells a
/// player where its video is.
///
/// The item's whole content is its source's too ([localContentOf]): its
/// bytes never enter the transfer engine's cache, so a save or an open of
/// the user's own item reads them here.
///
/// An edited video has no content before its publish job made it: until then
/// it is its cover alone, and its content is the file it went out as
/// ([sentFileOf]), never the original it was made from.
final class OutgoingMedia implements LocalContentSource, OutgoingMediaRegistry {
  /// An empty registry; [know] tells the host's asset pipeline what each
  /// item is (its descriptor) as it becomes known here, and [warmPreview]
  /// hands it an item's descriptor with the preview [readPreview] read, to
  /// decode before the item's row goes in (`AssetPipeline.warmPreview`).
  ///
  /// Each item's thumbnail, once held, is also made into its small preview
  /// by [encodePreview] (`MiniThumbnail.encode` unless given), which the
  /// message keeps ([keptPreviewOf]).
  OutgoingMedia({
    void Function(MediaDescriptor descriptor)? know,
    Future<void> Function(MediaDescriptor descriptor)? warmPreview,
    Future<Uint8List> Function(Uint8List thumbnail)? encodePreview,
  }) : _describe = know,
       _warm = warmPreview,
       _encodePreview = encodePreview ?? MiniThumbnail.encode;

  final void Function(MediaDescriptor descriptor)? _describe;
  final Future<void> Function(MediaDescriptor descriptor)? _warm;
  final Future<Uint8List> Function(Uint8List thumbnail) _encodePreview;

  /// The file the item [key] went out as, once its job made it; null when it
  /// has none (the job ended without, the file is gone).
  Future<String?> Function(MediaKey key)? sentFileOf;

  final Map<MediaKey, OutgoingSource> _$sources = {};
  final Map<MediaKey, MediaDescriptor> _$descriptors = {};
  // The videos with nothing but a chosen quality: they look as picked.
  final Set<MediaKey> _$made = {};
  final Map<MediaKey, Uint8List> _$thumbnails = {};
  final Map<MediaKey, MediaPreview> _$warmed = {};
  final Map<MediaKey, Uint8List> _$kept = {};
  final Map<MediaKey, Future<void>> _$keeping = {};

  // The route [route] made last: where [readPreview] reads a source's
  // thumbnail, as the cell's own fetch would.
  _OutgoingRoute? _$route;

  /// Whether [key] is one [mint] gives.
  static bool isOutgoing(MediaKey key) =>
      key is MediaKey$Remote &&
      key.id.startsWith(OutgoingMediaItem.localPrefix);

  /// A new outgoing item's key.
  MediaKey mint() =>
      MediaKey.remote('${OutgoingMediaItem.localPrefix}${_$uuid.v4()}');

  /// The item under [key] shows [source]'s picture, and [thumbnail] (the
  /// encoded image the preparation made, a video's poster) first when
  /// given. The thumbnail is held in memory for the app's run: after a
  /// restart the source's own thumbnail stands in.
  ///
  /// [descriptor] is what the item is under [key]; it goes to the host's
  /// pipeline. Without it the pipeline has nothing to fetch by: no resolver
  /// describes an outgoing key, so the cell's attempt fails before the
  /// route is ever asked and the cell stays empty.
  ///
  /// [isMade] says that the item's publish job makes another file of it than
  /// it was picked as, for one whose [source] does not tell ([madeBytesOf]).
  @override
  void know(
    MediaKey key,
    OutgoingSource source, {
    Uint8List? thumbnail,
    MediaDescriptor? descriptor,
    bool isMade = false,
  }) {
    _$sources[key] = source;
    if (isMade) _$made.add(key);
    if (thumbnail != null) {
      _$thumbnails[key] = thumbnail;
      unawaited(_keep(key, thumbnail));
    }
    if (descriptor == null) return;
    _$descriptors[key] = descriptor;
    // A preview read before the item's row went in ([readPreview]) stays
    // the item's: a descriptor without it would replace the one the
    // pipeline decoded it for, and the cell's first frame would be empty.
    _describe?.call(switch ((descriptor.preview, _$warmed[key])) {
      (null, final preview?) => _withPreview(descriptor, preview),
      _ => descriptor,
    });
  }

  /// About how many bytes the publish job makes of the edited video under
  /// [key]; null for any other item, or when it is not known.
  int? madeBytesOf(MediaKey key) =>
      _$made.contains(key) || _$sources[key] is OutgoingSource$Edited
      ? _$descriptors[key]?.byteSize
      : null;

  /// Forgets the item under [key]: no message shows it any more. Its
  /// source and its pictures are not held here from now on.
  void forget(MediaKey key) {
    _$sources.remove(key);
    _$made.remove(key);
    _$descriptors.remove(key);
    _$thumbnails.remove(key);
    _$warmed.remove(key);
    _$kept.remove(key);
    _$keeping.remove(key);
  }

  /// Whether the item under [key] is known to this run.
  bool knows(MediaKey key) => _$sources.containsKey(key);

  /// The keys of every item known to this run.
  Iterable<MediaKey> get keys => _$sources.keys;

  /// The sources of every item known to this run.
  Iterable<OutgoingSource> get sources => _$sources.values;

  /// A fetcher that serves the outgoing items' pictures from their
  /// sources and hands every other request to [otherwise]. An outgoing key
  /// whose source is not known (an item restored from a journal the
  /// payload of which named none) fails for good: nothing else holds it.
  ContentFetcher route(ContentFetcher otherwise) => _$route = _OutgoingRoute(
    _$sources,
    _$thumbnails,
    (key) async => sentFileOf?.call(key),
    otherwise,
  );

  /// Reads the preview of the outgoing item [descriptor] describes (its
  /// source's thumbnail, the part its cell draws first) and holds it as
  /// [know]'s thumbnail, so the cell's fetch is answered from memory and
  /// the source is read once. The thumbnail then goes to the pipeline as
  /// the item's raster preview, decoded before this completes, so the
  /// cell's first frame draws it blurred: bytes read but not decoded still
  /// left the first frames a flat fill.
  ///
  /// The message's row goes in once its items' previews are read: a row
  /// added before draws flat placeholders, and that read is the work each
  /// row of a pick waits for, one after another. A thumbnail the item holds
  /// already is decoded as it is. Done at once for an item whose source has
  /// none (a file) or cannot give it now (the cell's own fetch then tries and
  /// reports), and before [route] is made.
  Future<void> readPreview(MediaDescriptor descriptor) async {
    final key = descriptor.key;
    final route = _$route;
    if (route == null || _$warmed.containsKey(key)) return;
    if (_$thumbnails[key] case final held?) {
      return _warmWith(descriptor, held);
    }
    final source = _$sources[key];
    if (source
        case OutgoingSource$File() ||
            OutgoingSource$Edited(cover: null) ||
            null) {
      return;
    }
    try {
      final fetched = await route.fetch(
        FetchRequest(
          descriptor: descriptor,
          part: FetchPart.thumbnail,
          priority: AssetPriority.placeholder,
          cancellation: CancellationToken(),
        ),
      );
      final Uint8List? preview;
      try {
        switch (fetched) {
          case FetchedBytes(:final bytes):
            final thumbnail = _$thumbnails.putIfAbsent(key, () => bytes);
            unawaited(_keep(key, thumbnail));
            preview = thumbnail;
          // An edited item has no smaller picture than its file: only its
          // small preview is held, never the file's bytes.
          case FetchedFile(:final path) when source.editedFile != null:
            await _keep(key, await $readLocalFile(path));
            preview = _$kept[key];
          case FetchedFile() || FetchedRanged():
            preview = null;
        }
      } finally {
        fetched.release();
      }
      if (preview case final bytes?) await _warmWith(descriptor, bytes);
    } on FetchFailure {
      // The source has no thumbnail now (gone, refused): the row does not
      // wait on it, and the cell's own fetch fails and reports it.
    } on Object {
      // The file went between the fetch and the read: as above.
    }
  }

  // Has [preview] decoded for the first frame of the item's row.
  Future<void> _warmWith(MediaDescriptor descriptor, Uint8List preview) {
    final key = descriptor.key;
    return Future.wait([
      ?_$keeping[key],
      ?_warm?.call(
        _withPreview(descriptor, _$warmed[key] = MediaPreview.raster(preview)),
      ),
    ]);
  }

  /// The small preview made from the thumbnail of the outgoing item [key]
  /// (`MiniThumbnail.encode`'s form), for its message to keep: null until
  /// the thumbnail was held ([know], [readPreview]) and made into one, and
  /// for an item whose thumbnail does not decode.
  Uint8List? keptPreviewOf(MediaKey key) => _$kept[key];

  // Makes [thumbnail] into [key]'s small preview, once.
  Future<void> _keep(MediaKey key, Uint8List thumbnail) =>
      _$keeping[key] ??= () async {
        try {
          _$kept[key] = await _encodePreview(thumbnail);
        } on Object {
          // A thumbnail that does not decode leaves the item without a
          // kept preview: after a restart its cell derives one again.
        }
      }();

  /// The whole content of the outgoing item [key], from its source: the
  /// file it was picked as, in place, or its source key's content through
  /// [route]'s fetcher (a library asset's original, a capture), released by
  /// the caller. Null for a key [mint] did not give, a source not known or
  /// gone, or before [route] is made.
  @override
  Future<FetchedContent?> localContentOf(MediaKey key) async {
    if (!isOutgoing(key)) return null;
    switch (_$sources[key]) {
      case OutgoingSource$File(:final path):
        return await $isLocalFile(path) ? FetchedContent.file(path) : null;
      case OutgoingSource$Key(key: final source):
        final route = _$route;
        if (route == null) return null;
        final known = _$descriptors[key] ?? MediaDescriptor(key: key);
        try {
          return await route._otherwise.fetch(
            _OutgoingRoute._withKey(
              FetchRequest(
                descriptor: known,
                part: FetchPart.content,
                priority: AssetPriority.visible,
                cancellation: CancellationToken(),
                whole: true,
              ),
              source,
            ),
          );
        } on FetchFailure {
          // The source is gone (an asset deleted from the library, a
          // capture evicted): no local content.
          return null;
        }
      // What it went out as is known elsewhere ([SentFiles]).
      case OutgoingSource$Edited() || null:
        return null;
    }
  }

  /// Where the file the outgoing item [key] was picked as is on the device;
  /// null for an item picked as anything else (a library asset, a capture),
  /// for a source not known, and for a file that is gone. Unlike
  /// [localContentOf] it copies nothing out of the library.
  Future<String?> pathOf(MediaKey key) async => switch (_$sources[key]) {
    OutgoingSource$File(:final path) when await $isLocalFile(path) => path,
    _ => null,
  };

  /// Where a player reads each key's video: an outgoing item plays from its
  /// source, a key one as [otherwise] plays that key (a library asset in
  /// place, a capture from its cache), a file in place, and an edited video
  /// from the file it went out as, waited for; an outgoing key whose source is
  /// not known has none. Every other key goes to
  /// [otherwise].
  PlayerSourcesOf players(PlayerSourcesOf otherwise) =>
      (key) => switch (OutgoingMedia.isOutgoing(key) ? _$sources[key] : null) {
        OutgoingSource$Key(key: final source) => otherwise(source),
        OutgoingSource$File(:final path) => [
          PlayerSource.local(Uri.file(path)),
        ],
        OutgoingSource$Edited() => _sentSourcesOf(key),
        null when OutgoingMedia.isOutgoing(key) => const [],
        null => otherwise(key),
      };

  Future<List<PlayerSource>> _sentSourcesOf(MediaKey key) async => [
    if (await sentFileOf?.call(key) case final path?)
      PlayerSource.local(Uri.file(path)),
  ];

  // [descriptor] carrying [preview].
  static MediaDescriptor _withPreview(
    MediaDescriptor descriptor,
    MediaPreview preview,
  ) => MediaDescriptor(
    key: descriptor.key,
    kind: descriptor.kind,
    animated: descriptor.animated,
    dimensions: descriptor.dimensions,
    byteSize: descriptor.byteSize,
    duration: descriptor.duration,
    thumbnail: descriptor.thumbnail,
    preview: preview,
    streamable: descriptor.streamable,
    silentLoop: descriptor.silentLoop,
  );

  static const Uuid _$uuid = Uuid();
}

final class _OutgoingRoute implements ContentFetcher {
  _OutgoingRoute(
    this._sources,
    this._thumbnails,
    this._sentFileOf,
    this._otherwise,
  );

  final Map<MediaKey, OutgoingSource> _sources;
  final Map<MediaKey, Uint8List> _thumbnails;
  final Future<String?> Function(MediaKey key) _sentFileOf;
  final ContentFetcher _otherwise;

  @override
  Future<FetchedContent> fetch(FetchRequest request) async {
    final key = request.descriptor.key;
    if (!OutgoingMedia.isOutgoing(key)) return _otherwise.fetch(request);
    if ((request.part, _thumbnails[key]) case (
      FetchPart.thumbnail,
      final bytes?,
    )) {
      return FetchedContent.bytes(bytes);
    }
    return switch ((_sources[key], request.part)) {
      (OutgoingSource$Key(key: final source), _) => _otherwise.fetch(
        _withKey(request, source),
      ),
      (OutgoingSource$File(:final path), FetchPart.content) =>
        FetchedContent.file(path),
      (OutgoingSource$File(), FetchPart.thumbnail) =>
        throw const FetchFailure.permanent('a file item has no thumbnail'),
      (OutgoingSource$Edited(:final cover?), FetchPart.thumbnail) =>
        _otherwise.fetch(_withKey(request, EditedKeys.keyOf(cover))),
      (OutgoingSource$Edited(), FetchPart.thumbnail) =>
        throw const FetchFailure.permanent('the edit has no picture'),
      (OutgoingSource$Edited(), FetchPart.content) => switch (await _sentFileOf(
        key,
      )) {
        final path? => FetchedContent.file(path),
        null => throw const FetchFailure.permanent('no sent file'),
      },
      (null, _) => throw const FetchFailure.permanent(
        'outgoing item not known',
      ),
    };
  }

  // The request as [key]'s. The outgoing thumbnail reference is the app's
  // own: the source's fetcher reads its thumbnail at its default size.
  static FetchRequest _withKey(FetchRequest request, MediaKey key) {
    final d = request.descriptor;
    return FetchRequest(
      descriptor: MediaDescriptor(
        key: key,
        kind: d.kind,
        animated: d.animated,
        dimensions: d.dimensions,
        byteSize: d.byteSize,
        duration: d.duration,
        preview: d.preview,
        streamable: d.streamable,
        silentLoop: d.silentLoop,
      ),
      part: request.part,
      priority: request.priority,
      cancellation: request.cancellation,
      onProgress: request.onProgress,
      prefix: request.prefix,
      whole: request.whole,
    );
  }

  // The user's own media is here already: never a download.
  @override
  bool needsDownload(MediaKey key) =>
      !OutgoingMedia.isOutgoing(key) && _otherwise.needsDownload(key);
}
