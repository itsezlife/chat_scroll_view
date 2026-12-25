import 'dart:async';
import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/feature/outbox/data/local_content_source.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/platform/local_file.dart';
import 'package:meta/meta.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_ui/mpx_ui.dart' show EditedKeys;
import 'package:uuid/uuid.dart';

/// Where an outgoing item's picture comes from until the server has it:
/// the media it was picked as (a library asset, a capture) or a file.
@immutable
sealed class DemoOutgoingSource {
  const DemoOutgoingSource._();

  /// The item is the media under [key].
  const factory DemoOutgoingSource.key(MediaKey key) = DemoOutgoingSource$Key;

  /// The item is the file at [path].
  const factory DemoOutgoingSource.file(String path) = DemoOutgoingSource$File;

  /// The item is a video with an edit that its publish job applies: its
  /// picture is [cover] and [files] are what the job reads, by their names
  /// among the edits' files. What it was picked as is nowhere in it.
  const factory DemoOutgoingSource.edited({
    required RecipeAssetId? cover,
    required List<RecipeAssetId> files,
  }) = DemoOutgoingSource$Edited;

  /// The source of [encoded], the form [encoded] writes: `key:<media key>`,
  /// `file:<path>` or `edited:<cover>:<file>,<file>`. Throws a [FormatException] for anything else.
  factory DemoOutgoingSource.parse(String encoded) {
    final colon = encoded.indexOf(':');
    final rest = colon < 0 ? '' : encoded.substring(colon + 1);
    return switch (colon < 0 ? encoded : encoded.substring(0, colon)) {
      _keyTag when rest.isNotEmpty => DemoOutgoingSource.key(
        MediaKey.parse(rest),
      ),
      _fileTag when rest.isNotEmpty => DemoOutgoingSource.file(rest),
      _editedTag => switch (rest.split(':')) {
        [final cover, final files] => DemoOutgoingSource.edited(
          cover: cover.isEmpty ? null : RecipeAssetId(cover),
          files: [
            if (files.isNotEmpty)
              for (final name in files.split(',')) RecipeAssetId(name),
          ],
        ),
        _ => throw FormatException('Not an outgoing item source', encoded),
      },
      _ => throw FormatException('Not an outgoing item source', encoded),
    };
  }

  static const String _keyTag = 'key';
  static const String _fileTag = 'file';
  static const String _editedTag = 'edited';

  /// The stable form a payload keeps it in.
  String get encoded;

  /// The picture of an edited item, by its name among the edits' files: the
  /// rendered photo or a video's cover; null for anything else.
  RecipeAssetId? get editedFile => null;

  /// Every file of an edit the item is made from, [editedFile] among them.
  Set<RecipeAssetId> get editFiles => {?editedFile};
}

/// [DemoOutgoingSource.key].
final class DemoOutgoingSource$Key extends DemoOutgoingSource {
  /// The media under [key].
  const DemoOutgoingSource$Key(this.key) : super._();

  /// The key the picture is fetched under.
  final MediaKey key;

  @override
  RecipeAssetId? get editedFile => EditedKeys.read(key);

  @override
  String get encoded => '${DemoOutgoingSource._keyTag}:${key.encoded}';

  @override
  bool operator ==(Object other) =>
      other is DemoOutgoingSource$Key && other.key == key;

  @override
  int get hashCode => Object.hash(DemoOutgoingSource$Key, key);
}

/// [DemoOutgoingSource.file].
final class DemoOutgoingSource$File extends DemoOutgoingSource {
  /// The file at [path].
  const DemoOutgoingSource$File(this.path) : super._();

  /// The file's path. User content: never logged.
  final String path;

  @override
  String get encoded => '${DemoOutgoingSource._fileTag}:$path';

  @override
  bool operator ==(Object other) =>
      other is DemoOutgoingSource$File && other.path == path;

  @override
  int get hashCode => Object.hash(DemoOutgoingSource$File, path);

  // The path is the user's: it stays out of logs.
  @override
  String toString() => 'DemoOutgoingSource\$File(${path.length} chars)';
}

/// [DemoOutgoingSource.edited].
final class DemoOutgoingSource$Edited extends DemoOutgoingSource {
  /// The video shown by [cover], made from [files].
  const DemoOutgoingSource$Edited({required this.cover, required this.files})
    : super._();

  /// The picture; null when the edit made none.
  final RecipeAssetId? cover;

  /// What the publish job reads.
  final List<RecipeAssetId> files;

  @override
  RecipeAssetId? get editedFile => cover;

  @override
  Set<RecipeAssetId> get editFiles => {?cover, ...files};

  @override
  String get encoded =>
      '${DemoOutgoingSource._editedTag}:${cover?.value ?? ''}:'
      '${[for (final file in files) file.value].join(',')}';

  @override
  bool operator ==(Object other) =>
      other is DemoOutgoingSource$Edited && other.encoded == encoded;

  @override
  int get hashCode => Object.hash(DemoOutgoingSource$Edited, encoded);
}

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
final class DemoOutgoingMedia implements LocalContentSource {
  /// An empty registry; [know] tells the host's asset pipeline what each
  /// item is (its descriptor) as it becomes known here, and [warmPreview]
  /// hands it an item's descriptor with the preview [readPreview] read, to
  /// decode before the item's row goes in (`AssetPipeline.warmPreview`).
  ///
  /// Each item's thumbnail, once held, is also made into its small preview
  /// by [encodePreview] (`MiniThumbnail.encode` unless given), which the
  /// message keeps ([keptPreviewOf]).
  DemoOutgoingMedia({
    void Function(MediaDescriptor descriptor)? know,
    Future<void> Function(MediaDescriptor descriptor)? warmPreview,
    Future<Uint8List> Function(Uint8List thumbnail)? encodePreview,
  }) : _describe = know,
       _warm = warmPreview,
       _encodePreview = encodePreview ?? MiniThumbnail.encode;

  final void Function(MediaDescriptor descriptor)? _describe;
  final Future<void> Function(MediaDescriptor descriptor)? _warm;
  final Future<Uint8List> Function(Uint8List thumbnail) _encodePreview;

  static const String _prefix = 'local:';

  /// The file the item [key] went out as, once its job made it; null when it
  /// has none (the job ended without, the file is gone).
  Future<String?> Function(MediaKey key)? sentFileOf;

  /// The thumbnail reference an outgoing item's descriptor carries: the
  /// cell asks the thumbnail part only of a descriptor that names one, and
  /// a video's cell has no other picture until its content plays.
  static const String thumbnailRef = 'outgoing';

  final Map<MediaKey, DemoOutgoingSource> _$sources = {};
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
      key is MediaKey$Remote && key.id.startsWith(_prefix);

  /// A new outgoing item's key.
  MediaKey mint() => MediaKey.remote('$_prefix${_$uuid.v4()}');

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
  void know(
    MediaKey key,
    DemoOutgoingSource source, {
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
      _$made.contains(key) || _$sources[key] is DemoOutgoingSource$Edited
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

  /// The keys of every item known to this run.
  Iterable<MediaKey> get keys => _$sources.keys;

  /// The sources of every item known to this run.
  Iterable<DemoOutgoingSource> get sources => _$sources.values;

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
  /// row of a pick waits for, one after another. Done at once for an item
  /// that holds a thumbnail already, for one whose source has none (a
  /// file) or cannot give it now (the cell's own fetch then tries and
  /// reports), and before [route] is made.
  Future<void> readPreview(MediaDescriptor descriptor) async {
    final key = descriptor.key;
    final route = _$route;
    if (route == null ||
        _$thumbnails.containsKey(key) ||
        _$warmed.containsKey(key)) {
      return;
    }
    final source = _$sources[key];
    if (source
        case DemoOutgoingSource$File() ||
            DemoOutgoingSource$Edited(cover: null) ||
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
      if (preview case final bytes?) {
        await Future.wait([
          ?_$keeping[key],
          ?_warm?.call(
            _withPreview(
              descriptor,
              _$warmed[key] = MediaPreview.raster(bytes),
            ),
          ),
        ]);
      }
    } on FetchFailure {
      // The source has no thumbnail now (gone, refused): the row does not
      // wait on it, and the cell's own fetch fails and reports it.
    } on Object {
      // The file went between the fetch and the read: as above.
    }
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
      case DemoOutgoingSource$File(:final path):
        return await $isLocalFile(path) ? FetchedContent.file(path) : null;
      case DemoOutgoingSource$Key(key: final source):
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
      // What it went out as is known elsewhere ([DemoSentFiles]).
      case DemoOutgoingSource$Edited() || null:
        return null;
    }
  }

  /// Where a player reads each key's video: an outgoing item plays from its
  /// source, a key one as [otherwise] plays that key (a library asset in
  /// place, a capture from its cache), a file in place, and an edited video
  /// from the file it went out as, waited for; an outgoing key whose source is
  /// not known has none. Every other key goes to
  /// [otherwise].
  PlayerSourcesOf players(PlayerSourcesOf otherwise) =>
      (key) =>
          switch (DemoOutgoingMedia.isOutgoing(key) ? _$sources[key] : null) {
            DemoOutgoingSource$Key(key: final source) => otherwise(source),
            DemoOutgoingSource$File(:final path) => [
              PlayerSource.local(Uri.file(path)),
            ],
            DemoOutgoingSource$Edited() => _sentSourcesOf(key),
            null when DemoOutgoingMedia.isOutgoing(key) => const [],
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

  final Map<MediaKey, DemoOutgoingSource> _sources;
  final Map<MediaKey, Uint8List> _thumbnails;
  final Future<String?> Function(MediaKey key) _sentFileOf;
  final ContentFetcher _otherwise;

  @override
  Future<FetchedContent> fetch(FetchRequest request) async {
    final key = request.descriptor.key;
    if (!DemoOutgoingMedia.isOutgoing(key)) return _otherwise.fetch(request);
    if ((request.part, _thumbnails[key]) case (
      FetchPart.thumbnail,
      final bytes?,
    )) {
      return FetchedContent.bytes(bytes);
    }
    return switch ((_sources[key], request.part)) {
      (DemoOutgoingSource$Key(key: final source), _) => _otherwise.fetch(
        _withKey(request, source),
      ),
      (DemoOutgoingSource$File(:final path), FetchPart.content) =>
        FetchedContent.file(path),
      (DemoOutgoingSource$File(), FetchPart.thumbnail) =>
        throw const FetchFailure.permanent('a file item has no thumbnail'),
      (DemoOutgoingSource$Edited(:final cover?), FetchPart.thumbnail) =>
        _otherwise.fetch(_withKey(request, EditedKeys.keyOf(cover))),
      (DemoOutgoingSource$Edited(), FetchPart.thumbnail) =>
        throw const FetchFailure.permanent('the edit has no picture'),
      (DemoOutgoingSource$Edited(), FetchPart.content) =>
        switch (await _sentFileOf(key)) {
          final path? => FetchedContent.file(path),
          null => throw const FetchFailure.permanent('no sent file'),
        },
      (null, _) => throw const FetchFailure.permanent(
        'outgoing item not known',
      ),
    };
  }

  // The request as [key]'s. The outgoing thumbnail reference is the demo's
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
      !DemoOutgoingMedia.isOutgoing(key) && _otherwise.needsDownload(key);
}
