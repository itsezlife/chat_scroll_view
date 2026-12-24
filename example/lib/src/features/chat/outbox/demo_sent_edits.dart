import 'dart:typed_data';

import 'package:attach_model/attach_model.dart' show EditFile;
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/history_changes.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_message_edit.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_media.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_payload.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

/// The files of the edited photos and videos that were sent and are still
/// read.
///
/// A sent photo is read from its file for as long as its message is there:
/// by its publish job (a failed one is retried from it), then by the
/// message's own cell, as the demo's server hands no picture back. A video's
/// job reads all its files, its message only the cover. So the files are
/// those that the payloads of the publish jobs not done yet name, the
/// server's messages, and the items this run drew (one being sent is in
/// neither for a moment). A job that is done names nothing more: the
/// server's message does, and an edit may have replaced its media since.
///
/// An edit on its way names the files it brings; the ones it goes back to
/// are named by the server's message until the server applies it.
final class DemoSentEdits {
  /// The files named by the jobs of [transfers], the messages of [server]
  /// and the items of [media].
  const DemoSentEdits({
    required OutboxTransfers transfers,
    required DemoChatServer server,
    required DemoOutgoingMedia media,
  }) : _transfers = transfers,
       _server = server,
       _media = media;

  final OutboxTransfers _transfers;
  final DemoChatServer _server;
  final DemoOutgoingMedia _media;

  /// Every file named now. Fails with a [FormatException] when a job or a
  /// message cannot be read: what it names is not known, so nothing may be
  /// deleted.
  Future<Set<EditFile>> files() async {
    final sends = await _payloadsOf(ChatOutbox.publisherId);
    final edits = await _payloadsOf(ChatEdits.publisherId);
    return {
      for (final payload in sends)
        for (final item
            in const DemoOutgoingPayloadCodec().decode(payload).items)
          ..._readBy(item.source),
      for (final payload in edits)
        for (final item
            in const DemoMessageEditCodec()
                .decode(
                  const PendingActionRecordCodec().decode(payload).payload,
                )
                .uploads)
          ..._readBy(item.outgoing?.source),
      for (final chatId in _server.chatIds) ...[
        for (final message in _server.history(chatId))
          for (final item in message.media.values)
            ?_shownOf(const DemoOutgoingItemCodec().decode(item).source),
        for (final change in _server.historyChanges(chatId).all.values)
          if (change case HistoryChange$Revised(:final media))
            for (final item in media.values)
              ?_shownOf(const DemoOutgoingItemCodec().decode(item).source),
      ],
      for (final source in _media.sources) ..._readBy(source),
    };
  }

  Future<List<Uint8List>> _payloadsOf(String publisher) async => [
    for (final job
        in await _transfers
            .watchJobs(PublishJobFilter(publisher: publisher))
            .first)
      if (job.state is! PublishJobState$Completed)
        ?_transfers.payloadOf(job.id),
  ];

  // The files the job of an item reads.
  static Iterable<EditFile> _readBy(DemoOutgoingSource? source) => [
    if (source != null)
      for (final file in source.editFiles) EditFile(file.value),
  ];

  // The one its message shows.
  static EditFile? _shownOf(DemoOutgoingSource? source) =>
      switch (source?.editedFile) {
        final file? => EditFile(file.value),
        null => null,
      };
}
