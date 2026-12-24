import 'dart:async';

import 'package:attach_model/attach_model.dart' show EditFile;
import 'package:attach_sheet/attach_sheet.dart' show AttachSentEdits;
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/history_changes.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_message_edit.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_media.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_sent_files.dart';
import 'package:mpx_core/mpx_core.dart' show PreparedMedia;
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
  /// and the items of [media]; [kept] holds what an edited photo is made
  /// again from while its job runs.
  const DemoSentEdits({
    required OutboxTransfers transfers,
    required DemoChatServer server,
    required DemoOutgoingMedia media,
    AttachSentEdits? kept,
  }) : _kept = kept,
       _transfers = transfers,
       _server = server,
       _media = media;

  final AttachSentEdits? _kept;
  final OutboxTransfers _transfers;
  final DemoChatServer _server;
  final DemoOutgoingMedia _media;

  /// Every file named now. Fails with a [FormatException] when a job or a
  /// message cannot be read: what it names is not known, so nothing may be
  /// deleted.
  Future<Set<EditFile>> files() async {
    final read = {
      for (final job in await _unfinished()) ..._readByJob(job),
      for (final source in _media.sources) ..._readBy(source),
    };
    return {
      ...read,
      // What a missing one of them would be made again from.
      ...?await _kept?.filesOf(read),
      for (final item in _ofMessages()) ?_shownOf(item.source),
    };
  }

  /// The path of every file in the attach work folder that is still read: what
  /// [sentFiles] knows the items of the jobs and the messages went out as, what
  /// a job is preparing or was given, and the originals of the edits it
  /// applies. Fails when one of them cannot be read, as [files] does.
  ///
  /// The jobs are asked before the messages: one that ends meanwhile left its
  /// message first.
  Future<Set<String>> workFiles(DemoSentFiles sentFiles) async {
    final paths = <String>{};
    void read(DemoOutgoingSource? source) {
      if (source case DemoOutgoingSource$File(:final path)) paths.add(path);
    }

    final keys = {..._media.keys};
    _media.sources.forEach(read);
    for (final job in await _unfinished()) {
      for (final item in job.items) {
        keys.add(item.key);
        final known = await sentFiles.pathsOf(item.key);
        if (item.sent case PreparedMedia(:final path, :final thumbnailPath)) {
          paths.addAll([path, ?thumbnailPath]);
        } else if (known.isEmpty) {
          if (item.state case PublishItemState$Failed(
            stage: PublishStage.upload,
          )) {
            throw const FormatException('A failed upload names no file');
          }
        }
      }
      for (final item in _itemsOf(job)) {
        read(item?.source);
        final edited = _readBy(item?.source);
        if (edited.isEmpty) continue;
        final originals = await _kept?.originalsOf(edited);
        // A photo is read from its rendered file, a video from its original.
        if (item?.source case DemoOutgoingSource$Edited()
            when originals == null) {
          throw const FormatException('An edited video names no original');
        }
        paths.addAll(originals ?? const {});
      }
      paths.addAll(_givenTo(job));
    }
    for (final item in _ofMessages()) {
      keys.add(item.mediaKey);
      read(item.source);
    }
    for (final key in keys) {
      paths.addAll(await sentFiles.pathsOf(key));
    }
    return paths;
  }

  // What the items an edit brings are uploaded from.
  Iterable<String> _givenTo(PublishJobSnapshot job) => [
    if (job.publisher == ChatEdits.publisherId)
      for (final item in _editOf(job)?.uploads ?? const <DemoEditItem>[])
        ...switch (item.upload!.source) {
          PublishSource$Prepare(:final input) => [input.path],
          PublishSource$Prepared(:final media) => [
            media.path,
            ?media.thumbnailPath,
          ],
          PublishSource$Remote() => const [],
        },
  ];

  /// Drops the edits kept for what was sent, each once its job is over:
  /// uploaded, or given up. Until the subscription is cancelled.
  StreamSubscription<List<PublishJobSnapshot>> follow() {
    final reading = <PublishJobId, Set<EditFile>>{};
    final over = <PublishJobId>{};
    return _transfers.watchJobs(const PublishJobFilter()).listen((jobs) {
      final gone = <EditFile>{};
      final running = <PublishJobId>{};
      for (final job in jobs) {
        if (job.publisher case ChatOutbox.publisherId || ChatEdits.publisherId
            when !over.contains(job.id)) {
          final files = reading[job.id] ??= _filesOf(job);
          switch (job.state) {
            case PublishJobState$Completed():
              over.add(job.id);
              gone.addAll(files);
            case _:
              running.add(job.id);
          }
        }
      }
      for (final id in [...reading.keys]) {
        if (!running.contains(id)) gone.addAll(reading.remove(id)!);
      }
      // An edit made after another can bring the same item again.
      gone.removeAll({for (final files in reading.values) ...files});
      if (gone.isNotEmpty) unawaited(_kept?.drop(gone));
    });
  }

  // The files of [job]; none of one that cannot be read, whose message can
  // only be deleted.
  Set<EditFile> _filesOf(PublishJobSnapshot job) {
    try {
      return _readByJob(job);
    } on FormatException {
      return const {};
    }
  }

  Future<List<PublishJobSnapshot>> _unfinished() async => [
    for (final publisher in [ChatOutbox.publisherId, ChatEdits.publisherId])
      for (final job
          in await _transfers
              .watchJobs(PublishJobFilter(publisher: publisher))
              .first)
        if (job.state is! PublishJobState$Completed) job,
  ];

  Set<EditFile> _readByJob(PublishJobSnapshot job) => {
    for (final item in _itemsOf(job)) ..._readBy(item?.source),
  };

  // The items [job] sends or brings.
  Iterable<DemoOutgoingItem?> _itemsOf(PublishJobSnapshot job) {
    if (job.publisher == ChatEdits.publisherId) {
      return _editOf(job)?.uploads.map((item) => item.outgoing) ?? const [];
    }
    final payload = _transfers.payloadOf(job.id);
    if (payload == null) return const [];
    return const DemoOutgoingPayloadCodec().decode(payload).items;
  }

  DemoMessageEdit? _editOf(PublishJobSnapshot job) =>
      switch (_transfers.payloadOf(job.id)) {
        final payload? => const DemoMessageEditCodec().decode(
          const PendingActionRecordCodec().decode(payload).payload,
        ),
        null => null,
      };

  // The items the messages show.
  Iterable<DemoOutgoingItem> _ofMessages() => [
    for (final chatId in _server.chatIds) ...[
      for (final message in _server.history(chatId))
        for (final item in message.media.values)
          const DemoOutgoingItemCodec().decode(item),
      for (final change in _server.historyChanges(chatId).all.values)
        if (change case HistoryChange$Revised(:final media))
          for (final item in media.values)
            const DemoOutgoingItemCodec().decode(item),
    ],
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
