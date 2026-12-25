import 'package:attach_model/attach_model.dart';
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/mpx_library.dart'
    show IntakeKind, LibraryAssetId, LibraryKeys;
import 'package:mpx_transfer/mpx_transfer.dart';

/// What the outbox knows of a planned send's items before it has them: the
/// key minted for each, by the picked item, and what each one is.
@immutable
final class StagedAttachments {
  const StagedAttachments._(this.keys, this.items);

  /// The key each item goes out under.
  final Map<AttachItemId, MediaKey> keys;

  /// The items, as the message's payload keeps them.
  final List<OutgoingMediaItem> items;
}

/// Turns the items the user picked into what the outbox sends and the row
/// shows: a key of the device's own for each, its picture's source told to
/// the [OutgoingMedia] registry.
final class OutgoingAttachments {
  /// Items whose keys and pictures are [_media]'s.
  const OutgoingAttachments(this._media);

  /// The longest a message of a pick waits for its previews: past it the
  /// row goes in with what was read, its cells fetching the rest. A guard
  /// for a thumbnail the platform fetches on demand (an asset held in the
  /// cloud), which would hold this message and every one after it; not
  /// the gap between the rows, which is the reads themselves.
  static const Duration previewWait = Duration(seconds: 1);

  final OutgoingMedia _media;

  /// [send]'s items with a key minted for each and its source told to the
  /// registry, ready to be read or sent.
  StagedAttachments stage(
    PlannedSend send,
    Map<AttachItemId, PreparedMedia> prepared,
  ) {
    final (attachItems, form) = switch (send) {
      PlannedSend$Single(:final item, :final form) => ([item], form),
      PlannedSend$Group(:final items, :final form) => (items, form),
      PlannedSend$Text() => (const <AttachItem>[], SendForm.media),
    };
    final keys = {for (final item in attachItems) item.id: _media.mint()};
    final items = [
      for (final item in attachItems)
        _factsOf(item, form, keys[item.id]!, prepared[item.id]),
    ];
    for (final (index, item) in items.indexed) {
      if (item.source case final source?) {
        _media.know(
          item.mediaKey,
          source,
          thumbnail: prepared[attachItems[index].id]?.thumbnail,
          descriptor: item.mediaDescriptor,
        );
      }
    }
    return StagedAttachments._(keys, items);
  }

  /// Reads the previews of [staged]'s items, so its row appears with its
  /// pictures.
  Future<void> readPreviews(StagedAttachments staged) => Future.wait([
    for (final item in staged.items)
      if (item.mediaDescriptor case final descriptor?)
        _media.readPreview(descriptor),
  ]);

  /// [item], sent in [form], as the outbox sends it: uploaded from its
  /// [prepared] file, or prepared in its publish job from its source
  /// ([sources]), under the key [keys] names, else a new one. One the host
  /// could not prepare (no work folder, as on the web) has no file the
  /// engine can read: it is sent by its key alone, as content the server
  /// holds.
  OutgoingSendItem sendItemOf(
    AttachItem item,
    SendForm form, {
    Map<AttachItemId, PreparedMedia> prepared = const {},
    Map<AttachItemId, PublishSource> sources = const {},
    Map<AttachItemId, MediaKey> keys = const {},
  }) {
    final mediaKey = keys[item.id] ?? _media.mint();
    final source = switch (prepared[item.id]) {
      final prepared? => PublishSource.prepared(prepared),
      null => sources[item.id] ?? const PublishSource.remote(),
    };
    return OutgoingSendItem(
      localKey: OutgoingMediaItem.localKeyOf(mediaKey),
      mediaKey: mediaKey,
      source: source,
      fingerprint: switch (source) {
        PublishSource$Prepare() => _fingerprintOf(item),
        PublishSource$Prepared() || PublishSource$Remote() => null,
      },
      fileName: item.facts.name,
    );
  }

  /// [items], each without a small preview given the one the registry made
  /// from its thumbnail since, if any: the message keeps it from here on, in
  /// its journaled payload and in the server's copy.
  List<OutgoingMediaItem> withKeptPreviews(List<OutgoingMediaItem> items) => [
    for (final item in items)
      switch ((item.preview, _media.keptPreviewOf(item.mediaKey))) {
        (null, final kept?) => item.withPreview(kept),
        _ => item,
      },
  ];

  // What the reuse table knows a library item's upload by: the library's
  // asset id and the asset's modification date. Without it the engine keys
  // the item by its file's path, size and time, and a library original is
  // read through a fresh copy on every lease (and a library key names no
  // file at all), so a second send of the same item never found the first
  // upload. Both values hold across picks and restarts; an edit in the
  // library moves the date, so changed content uploads again.
  //
  // Only for an item its publish job prepares: the engine adds the
  // preparation intent to the key, so a photo sent in high quality is not
  // taken for one sent compressed. A file prepared before the send carries
  // no intent, and keeps the file's own key.
  //
  // None for an item with a timer (it must not be found by a later send)
  // or an edited one (its output is not the asset), nor for an asset
  // whose date the library does not tell: nothing would see its content
  // change. The value names an asset id, never user content, and no event
  // carries it.
  static String? _fingerprintOf(AttachItem item) => switch (item) {
    AttachItem(timer: _?) || AttachItem(isEdited: true) => null,
    AttachItem(
      source: AttachSource$Library(:final assetId),
      facts: AttachFacts(modified: final modified?),
    ) =>
      'library:${modified.toUtc().microsecondsSinceEpoch}:$assetId',
    _ => null,
  };

  // What [item] is, for its row: sent as a file it is one, its picture
  // still described as the picture it is; its size the prepared file's,
  // else the picker's.
  static OutgoingMediaItem _factsOf(
    AttachItem item,
    SendForm form,
    MediaKey mediaKey,
    PreparedMedia? prepared,
  ) {
    final facts = item.facts;
    return OutgoingMediaItem(
      mediaKey: mediaKey,
      kind: switch ((form, item.kind)) {
        (SendForm.file, _) => MediaItemKind.file,
        (_, AttachKind.photo) => MediaItemKind.photo,
        (_, AttachKind.video) => MediaItemKind.video,
        (_, AttachKind.animation) => MediaItemKind.animation,
        (_, AttachKind.audio || AttachKind.file) => MediaItemKind.file,
      },
      width: prepared?.dimensions?.width ?? facts.dimensions?.width,
      height: prepared?.dimensions?.height ?? facts.dimensions?.height,
      byteSize: prepared?.byteSize ?? facts.byteSize,
      duration: facts.duration,
      fileName: facts.name,
      // A picture sent as a file is still that picture: its row's square
      // draws it, which needs its form. A document from the file system is
      // one when its type says so (an image or a video), however it was
      // picked: its square draws it from the file itself, as the item has
      // no thumbnail of its own.
      form: switch ((form, item.kind)) {
        (SendForm.file, AttachKind.photo) => MediaForm.still,
        (SendForm.file, AttachKind.video) => MediaForm.video,
        (SendForm.file, AttachKind.animation) => MediaForm.animatedImage,
        (_, AttachKind.file) => _pictureFormOf(facts),
        _ => null,
      },
      source: switch (item.source) {
        AttachSource$Library(:final assetId) => OutgoingSource.key(
          LibraryKeys.keyOf(LibraryAssetId(assetId)),
        ),
        AttachSource$Captured(:final localKey) ||
        AttachSource$Pasted(
          :final localKey,
        ) => OutgoingSource.key(MediaKey.parse(localKey)),
        AttachSource$File(:final path) => OutgoingSource.file(path),
        AttachSource$Blob() => null,
      },
    );
  }

  // The picture form of a document of [facts]' type (its MIME type, else its
  // name's extension); null for one that is no picture.
  static MediaForm? _pictureFormOf(AttachFacts facts) =>
      switch (IntakeKind.classify(mimeType: facts.mimeType, name: facts.name)) {
        IntakeKind.photo => MediaForm.still,
        IntakeKind.video => MediaForm.video,
        IntakeKind.animation => MediaForm.animatedImage,
        IntakeKind.audio || IntakeKind.file => null,
      };
}
