import 'package:attach_model/attach_model.dart' show EditFile;
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_media.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_payload.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

/// The files of the edited photos and videos that were sent and are still
/// read.
///
/// A sent photo is read from its file for as long as its message is there:
/// by its publish job (a failed one is retried from it), then by the
/// message's own cell, as the demo's server hands no picture back. A video's
/// job reads all its files, its message only the cover. So the files are those that the publish jobs' payloads name, the server's
/// messages, and the items this run drew (one being sent is in neither for a
/// moment).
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
    final jobs = await _transfers
        .watchJobs(const PublishJobFilter(publisher: ChatOutbox.publisherId))
        .first;
    return {
      for (final job in jobs)
        if (_transfers.payloadOf(job.id) case final payload?)
          for (final item
              in const DemoOutgoingPayloadCodec().decode(payload).items)
            ..._filesOf(item.source),
      for (final chatId in _server.chatIds)
        for (final message in _server.history(chatId))
          for (final item in message.media.values)
            if (const DemoOutgoingItemCodec().decode(item).source?.editedFile
                case final picture?)
              EditFile(picture.value),
      for (final source in _media.sources) ..._filesOf(source),
    };
  }

  static Iterable<EditFile> _filesOf(DemoOutgoingSource? source) => [
    if (source != null)
      for (final file in source.editFiles) EditFile(file.value),
  ];
}
