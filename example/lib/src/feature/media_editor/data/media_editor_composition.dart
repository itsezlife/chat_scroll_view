import 'dart:async';

import 'package:attach_sheet/attach_sheet.dart'
    show AttachPreparation, AttachSentEdits, AttachWorkFiles;
import 'package:chat_outbox/chat_outbox.dart' show OutboxTransfers;
import 'package:chat_scroll_view_example/src/backend/backend.dart'
    show AccountMessages;
import 'package:chat_scroll_view_example/src/common/util/start_work.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/attach_edits.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/kept_edits.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_edits.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_files.dart';
import 'package:content_model/content_model.dart' show KeyValueStore;
import 'package:mpx_capture/mpx_capture.dart'
    show CaptureCache, PlatformPixelEncoder;
import 'package:mpx_core/mpx_core.dart' show HostContentKey;
import 'package:mpx_editor/mpx_editor.dart' show EditFiles, HostPicture;
import 'package:mpx_library/mpx_library.dart' show MediaLibrary;

/// What the start makes of the media editor's edits: the drafts, the edits of
/// what was sent, and the sweeps of the files nothing names any more.
abstract final class MediaEditorComposition {
  /// Where the edits are kept: beside the app database in [folder], whose
  /// folder the platform keeps (the disk caches' may be purged under a
  /// draft). Without one, as without the database that names the files,
  /// nothing is edited.
  static EditFiles filesIn(String? folder) => switch (folder) {
    final folder? => EditFiles.directory('$folder/attach_edits'),
    null => EditFiles.memory(),
  };

  /// Opens the edits of picked photos over [files], with [sent] answering the
  /// ones the app itself still names, and the edits of what [outbox] sent,
  /// which follow its jobs until [teardowns] ends them.
  ///
  /// What was sent names its files too, and so do the pictures the app keeps
  /// for itself. The sweeps of the files nothing names are started after the
  /// first frame, as nothing waits for them: one lists a folder and, only
  /// when that holds something, reads the drafts and the journal. A file of
  /// the cache's [workFolder] older than [startedAt] is an earlier run's.
  static ({AttachEdits edits, AttachSentEdits sent}) open({
    required TeardownStack teardowns,
    required StartWork start,
    required KeyValueStore storage,
    required EditFiles files,
    required bool keepsEdits,
    required KeptEdits kept,
    required AppOutbox outbox,
    required OutboxTransfers transfers,
    required AccountMessages messages,
    required SentFiles sentFiles,
    required CaptureCache captures,
    required MediaLibrary? Function() library,
    required Future<HostPicture?> Function(HostContentKey key, int maxSide)
    entityPicture,
    required Future<String?> Function(String name) workFolder,
    required DateTime startedAt,
  }) {
    late final SentEdits sent;
    final edits = AttachEdits(
      storage: storage,
      directory: files,
      isAvailable: keepsEdits,
      sent: () async => {...await sent.files(), ...await kept.files()},
    );
    final sentEdits = outbox.sentEdits = AttachSentEdits(
      storage: storage,
      files: edits.files,
      encoder: const PlatformPixelEncoder(),
      library: library,
      capturedFile: AttachPreparation.capturedIn(captures),
      entityPicture: entityPicture,
    );
    sent = SentEdits(
      transfers: transfers,
      messages: messages,
      media: outbox.media,
      kept: sentEdits,
    );
    teardowns.addAsync('the sent edits', sent.follow().cancel);
    outbox.onEditFilesLetGo = (files) => unawaited(edits.files.letGo(files));
    unawaited(
      start(
        "the edits' sweep",
        afterFirstFrame: true,
        closeWaits: true,
        edits.sweep,
      ),
    );
    // The same for the cache's work folders: the prepared files of what was
    // sent, and the excerpts of a chosen quality, which nothing names.
    Future<AttachWorkFiles> work(String name) async =>
        AttachWorkFiles(await workFolder(name) ?? '', startedAt: startedAt);
    unawaited(
      start(
        "the prepared files' sweep",
        afterFirstFrame: true,
        closeWaits: true,
        () async => (await work('attach')).sweep(
          // The drafts first: one that is sent meanwhile is in a job before
          // it is gone.
          () async => {
            ...await edits.draftedPaths(),
            ...await sent.workFiles(sentFiles),
          },
        ),
      ),
    );
    unawaited(
      start(
        "the excerpts' sweep",
        afterFirstFrame: true,
        () async => (await work('excerpts')).sweep(),
      ),
    );
    return (edits: edits, sent: sentEdits);
  }
}
