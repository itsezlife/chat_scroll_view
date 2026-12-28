import 'package:attach_sheet/attach_sheet.dart'
    show AttachEditRemake, AttachSentEdits;
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/lost_source.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/platform/local_file.dart';
import 'package:content_model/content_model.dart' show ContentKey, MediaItemId;
import 'package:mpx_core/mpx_core.dart' show PreparationFailed, RecipeAssetId;
import 'package:mpx_transfer/mpx_transfer.dart';

/// Where a failed message's items come from again, for its retry, when what
/// they went out from is gone.
///
/// | The item | Its source again |
/// | --- | --- |
/// | did not fail | not asked for |
/// | an edited photo | made again from its edit and its original; only when that cannot be is another photo asked for, the user told that the edit is lost ([LostSource.edit]) |
/// | a video with an edit (or a photo made into one) | none: its job makes it from its original, and where that is gone the message stays failed ([isEditLost]). What it was picked as shows what the edit was made to hide |
/// | any other | the file the user picks again |
final class LostSources {
  /// The sources of the jobs of [transfers]; [edits] answers what makes an
  /// edited photo's file again, null where nothing keeps the edits.
  const LostSources({
    required OutboxTransfers transfers,
    required AttachSentEdits? Function() edits,
  }) : _transfers = transfers,
       _edits = edits;

  final OutboxTransfers _transfers;
  final AttachSentEdits? Function() _edits;

  /// The bytes of each failed item of [message], [ask]ed from the user where
  /// they have to pick; null when the user gave none, which retries nothing.
  Future<Map<MediaItemId, SourceBytes>?> find(
    OutgoingMessage message,
    AskForLostSource ask,
  ) async {
    final sources = <MediaItemId, SourceBytes>{};
    final failed = await _failedItemsOf(message);
    final made = _madeItemsOf(message);
    final edited = _editedPhotosOf(message);
    for (final item in message.items) {
      if (made.contains(item.id)) continue;
      if (failed.isNotEmpty && !failed.contains('${item.id}')) continue;
      if (edited[item.id] case (final edits, final file)?) {
        final (remade, source) = await _editedSource(item.id, edits, file, ask);
        if (remade == AttachEditRemake.lost) return null;
        if (source != null) sources[item.id] = source;
        continue;
      }
      final bytes = await ask(item.id, LostSource.file);
      if (bytes == null) return null;
      sources[item.id] = bytes;
    }
    return sources;
  }

  /// Whether [message] failed for an edit that another try cannot apply
  /// either.
  Future<bool> isEditLost(OutgoingMessage message) async {
    final Set<MediaItemId> made;
    try {
      made = _madeItemsOf(message);
    } on FormatException {
      return false;
    }
    if (made.isEmpty) return false;
    final ids = {for (final id in made) '$id'};
    final jobs = await _jobs();
    return jobs
        .expand((job) => job.items)
        .any(
          (item) => switch (item.state) {
            PublishItemState$Failed(
              stage: PublishStage.prepare,
              :final reason,
            ) =>
              ids.contains(item.itemId) && _lostEditCodes.contains(reason.code),
            _ => false,
          },
        );
  }

  Future<List<PublishJobSnapshot>> _jobs() => _transfers
      .watchJobs(const PublishJobFilter(publisher: ChatOutbox.publisherId))
      .first;

  // The ids of the items of [message] that failed; none when its job does not
  // say.
  Future<Set<String>> _failedItemsOf(OutgoingMessage message) async {
    final ids = {for (final item in message.items) '${item.id}'};
    final jobs = await _jobs();
    return {
      for (final job in jobs)
        for (final item in job.items)
          if (item.state is PublishItemState$Failed &&
              ids.contains(item.itemId))
            item.itemId,
    };
  }

  static Map<ContentKey, OutgoingMediaItem> _factsOf(OutgoingMessage message) =>
      {
        for (final item
            in const OutgoingPayloadCodec$Json().decode(message.payload).items)
          OutgoingMediaItem.localKeyOf(item.mediaKey): item,
      };

  // The items of [message] whose job makes their file with an edit.
  static Set<MediaItemId> _madeItemsOf(OutgoingMessage message) {
    final facts = _factsOf(message);
    return {
      for (final item in message.items)
        if (facts[item.localKey] case OutgoingMediaItem(
          :final isMade,
          :final source,
        ) when isMade || source is OutgoingSource$Edited)
          item.id,
    };
  }

  // The preparation's codes for an edit that another try cannot apply either:
  // its original, a file of it or the edit itself is gone.
  static const Set<String> _lostEditCodes = {
    'sourceLost',
    'unavailable',
    'unreadable',
    PreparationFailed.unsupportedEdits,
    PreparationFailed.missingFile,
    PreparationFailed.damagedFile,
  };

  // The rendered file of each edited photo of [message], with what keeps it.
  Map<MediaItemId, (AttachSentEdits, RecipeAssetId)> _editedPhotosOf(
    OutgoingMessage message,
  ) {
    final edits = _edits();
    if (edits == null) return const {};
    final facts = _factsOf(message);
    return {
      for (final item in message.items)
        if (facts[item.localKey]?.source case OutgoingSource$Key(
          :final editedFile?,
        ))
          item.id: (edits, editedFile),
    };
  }

  // What an edited photo goes out from: its file, made again when it is gone.
  // One that is lost is a photo the user picked knowing that, in the file's
  // place; it stays lost when they picked none. Without a source it could not
  // be made this time, and its job tries again.
  static Future<(AttachEditRemake, SourceBytes?)> _editedSource(
    MediaItemId item,
    AttachSentEdits edits,
    RecipeAssetId file,
    AskForLostSource ask,
  ) async {
    var remade = await edits.make(file);
    var lost = LostSource.edit;
    while (remade == AttachEditRemake.lost) {
      final picked = await ask(item, lost);
      if (picked == null) return (AttachEditRemake.lost, null);
      if (await edits.replace(file, await picked.read())) {
        remade = AttachEditRemake.made;
      }
      lost = LostSource.notAPhoto;
    }
    final path = edits.pathOf(file);
    if (remade != AttachEditRemake.made || path == null) return (remade, null);
    return (remade, SourceBytes.file(path, size: await $localFileSize(path)));
  }
}
