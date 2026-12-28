import 'dart:typed_data';

import 'package:attach_model/attach_model.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/mpx_library.dart';

/// Reads the bytes behind a browser blob's handle
/// (`IntakeSource$Blob.handle`).
typedef IntakeBlobReader = Future<Uint8List> Function(Object handle);

/// Maps the file intake's files to attach items, and keeps each item's
/// intake file so the host can read it back at send.
///
/// A browser blob has no stable value of its own; its attach source names
/// it by the file's dedup facts, and [fileOf] returns the blob's file.
///
/// The confirm box draws a picked picture through the host's asset pipeline:
/// put [route] into its fetcher chain, over the one instance the boxes use.
/// Without it a box shows an icon.
final class IntakeItems {
  final Map<AttachItemId, IntakeFile> _$files = {};
  final Map<MediaKey, IntakeSource> _$pictures = {};
  final Map<(IntakeSource, IntakeDedupKey?), MediaKey> _$keys = {};
  IntakeBlobReader? _readBlob;
  bool _isRouted = false;

  // Apart from every other run's: the pipeline keeps previews by the key.
  static final int _run = DateTime.now().microsecondsSinceEpoch;
  static int _count = 0;

  /// The attach item of [file]: as a file (or audio) when [asMedia] is
  /// false, else by its classified kind.
  AttachItem itemOf(IntakeFile file, {required bool asMedia}) {
    final kind = switch (IntakeKind.classify(
      mimeType: file.mimeType,
      name: file.name,
    )) {
      IntakeKind.audio => AttachKind.audio,
      IntakeKind.photo when asMedia => AttachKind.photo,
      IntakeKind.video when asMedia => AttachKind.video,
      IntakeKind.animation when asMedia => AttachKind.animation,
      _ => AttachKind.file,
    };
    final (id, source) = switch (file.source) {
      IntakeSource$Path(:final path) => (
        AttachItemId('file:$path'),
        AttachSource.file(path),
      ),
      IntakeSource$Blob() => (
        AttachItemId('blob:${_factsOf(file)}'),
        AttachSource.blob(_factsOf(file)),
      ),
    };
    _$files[id] = file;
    return AttachItem(
      id: id,
      source: source,
      kind: kind,
      facts: AttachFacts(
        byteSize: file.size,
        mimeType: file.mimeType,
        name: file.name,
        modified: file.modified,
      ),
    );
  }

  /// The intake file behind [id], when it came from here.
  IntakeFile? fileOf(AttachItemId id) => _$files[id];

  /// The picture of [item] as it was picked, for an `AssetView`: a photo, a
  /// GIF or a video, whatever it is sent as. Null for a file with no picture,
  /// an item picked from elsewhere (the library), a video that is a browser
  /// blob (it would be read whole), and before [route].
  MediaDescriptor? pictureOf(AttachItem item) {
    if (!_isRouted) return null;
    final file = _$files[item.id];
    final source = switch (item.source) {
      AttachSource$File(:final path) => IntakeSource.path(path),
      AttachSource$Blob() => file?.source,
      _ => null,
    };
    if (source == null) return null;
    final MediaKind kind;
    switch (IntakeKind.classify(
      mimeType: item.facts.mimeType,
      name: item.facts.name,
    )) {
      case IntakeKind.photo:
        kind = MediaKind.still;
      case IntakeKind.animation:
        kind = MediaKind.animatedImage;
      case IntakeKind.video when source is IntakeSource$Path:
        kind = MediaKind.video;
      case IntakeKind.video || IntakeKind.audio || IntakeKind.file:
        return null;
    }
    // A file written again at the same path is another picture.
    final key = _$keys[(source, file?.dedupKey)] ??= MediaKey.external(
      'intake:$_run-${_count++}',
    );
    _$pictures[key] = source;
    return MediaDescriptor(
      key: key,
      kind: kind,
      animated: kind == MediaKind.animatedImage,
      byteSize: item.facts.byteSize,
      dimensions: switch (item.facts.dimensions) {
        final d? => MediaDimensions(d.width, d.height),
        null => null,
      },
      duration: item.facts.duration,
    );
  }

  /// A fetcher that reads the pictures of [pictureOf] where they were picked,
  /// a browser blob through [readBlob], and hands every other key to
  /// [otherwise].
  ContentFetcher route(ContentFetcher otherwise, {IntakeBlobReader? readBlob}) {
    _isRouted = true;
    _readBlob = readBlob;
    return _PickedRoute(this, otherwise);
  }

  static String _factsOf(IntakeFile file) =>
      '${file.name}:${file.size}:${file.modified?.microsecondsSinceEpoch ?? ''}';
}

final class _PickedRoute implements ContentFetcher {
  _PickedRoute(this._items, this._otherwise);

  final IntakeItems _items;
  final ContentFetcher _otherwise;

  @override
  Future<FetchedContent> fetch(FetchRequest request) async {
    final source = _items._$pictures[request.descriptor.key];
    if (source == null) return _otherwise.fetch(request);
    if (request.part == FetchPart.thumbnail) {
      throw const FetchFailure.permanent('a picked file has no thumbnail');
    }
    return switch ((source, _items._readBlob)) {
      (IntakeSource$Path(:final path), _) => FetchedContent.file(path),
      (IntakeSource$Blob(:final handle), final read?) => FetchedContent.bytes(
        await read(handle),
      ),
      (IntakeSource$Blob(), null) => throw const FetchFailure.permanent(
        'no reader for a picked blob',
      ),
    };
  }

  // What was picked is on this device: never a download.
  @override
  bool needsDownload(MediaKey key) =>
      !_items._$pictures.containsKey(key) && _otherwise.needsDownload(key);
}
