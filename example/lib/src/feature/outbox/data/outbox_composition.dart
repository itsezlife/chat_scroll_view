import 'dart:async';

import 'package:attach_sheet/attach_sheet.dart'
    show AttachMediaPreparation, AttachSentEdits;
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/app_transfers.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/send_progress.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_files.dart';
import 'package:content_model/content_model.dart' show KeyValueStore;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx/mpx.dart' show NetworkClass;
import 'package:mpx_capture/mpx_capture.dart' show CaptureCache;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart' show EditFiles;
import 'package:mpx_transfer/mpx_transfer.dart';

/// What [OutboxComposition.open] makes: the outbox, the engine the debug panel
/// reads, the envelope whose notification permission is the message notices'
/// too, and the transfers as the cells show them.
typedef OutboxParts = ({
  AppOutbox outbox,
  OutboxTransfers outboxTransfers,
  Transfers? transfers,
  TransferEnvelope? envelope,
  SentFiles sentFiles,
  TrackedTransfers? tracked,
});

/// Every chat's outgoing messages: the transfer engine their publish jobs
/// run in, uploading to the backend, and the outbox over it, its sender
/// registered at once, so a job of an earlier run publishes once its chat is
/// opened again, by its screen or for its unsent messages alone
/// (`UnsentChats`).
///
/// Where the device numbers the rows, its ids live in the key-value store, so
/// after a restart a sent message is still sent, where it was.
abstract final class OutboxComposition {
  /// Opens the engine (unless [transfers] stands in for it, as a test's fake
  /// does) and the outbox over it, and registers both on [teardowns]: the
  /// outbox closes first, the engine once it has, its jobs journaled.
  ///
  /// What a cell, a save or an opened file downloads goes through
  /// [downloads].
  ///
  /// Every message goes out as [session]'s user, through [messages].
  ///
  /// The engine journals in [directory] whatever the disk switch says: the
  /// journal is the outbox's only store, not a cache. [network] is the
  /// device's connectivity, fed to the engine as it changes. Uploads go to
  /// [uploadServer], the dev upload server, before the backend's [uploads],
  /// when the build names one, each request through [uploadMiddleware] first
  /// where one is given. An edited photo is prepared from its file in
  /// [edits], made again by [sentEdits] when it is gone, an edited video with
  /// its own there. [onSent] hears of each message the server confirmed.
  static Future<OutboxParts> open({
    required TeardownStack teardowns,
    required KeyValueStore storage,
    required AccountSession session,
    required AccountMessages messages,
    required AccountReactions reactions,
    required UploadTransport uploads,
    required IBytesStore bytes,
    required TransferDownloads downloads,
    required DeviceLibrary deviceLibrary,
    required OutgoingMedia outgoingMedia,
    required DescribeContent describe,
    required PlaybackLifecycleSource lifecycle,
    required ValueListenable<NetworkClass> network,
    required OutboxTransfers? transfers,
    required String? directory,
    required EditFiles edits,
    required Future<AttachSentEdits> sentEdits,
    required AppLocalizations Function() l10n,
    required Uri? uploadServer,
    HttpBytesMiddleware? uploadMiddleware,
    void Function(ChatId chat)? onSent,
  }) async {
    final devServer = transfers == null ? uploadServer : null;
    final devServerClient = switch (devServer) {
      null => null,
      _ => teardowns.ownAsync(
        HttpBytesClient(
          middlewares: [
            ?uploadMiddleware,
            const HttpBytesTimeoutMiddleware().call,
          ],
        ),
        (client) => client.close(),
        what: 'the dev upload server\'s client',
        afterDependents: true,
      ),
    };
    // An item sent before it was prepared (the attach host sends at once) is
    // prepared in its publish job, as the host would have: read from the
    // library, a capture or its file only then.
    final sendPreparation = AttachMediaPreparation(
      () async => ChatAttach.preparationIn(
        await ChatAttach.workDirectory(),
        library: deviceLibrary.library,
        captures: CaptureCache(store: bytes),
        edits: edits,
        remakeEdited: (file) async => (await sentEdits).make(file),
        thumbnailFile: true,
      ),
    );
    // The OS envelope, kept to ask for its notification.
    final envelope = transfers == null ? AppTransfers.platformEnvelope() : null;
    final engine = switch (transfers) {
      null => teardowns.ownAsync(
        await AppTransfers.open(
          lifecycle: lifecycle,
          transports: AppTransfers.transportsFor(
            backend: uploads,
            devServer: devServer,
            client: devServerClient,
          ),
          online: network.value != NetworkClass.none,
          store: bytes,
          downloads: downloads,
          preparation: sendPreparation,
          envelope: envelope,
          l10n: l10n,
          directory: directory,
        ),
        (engine) => engine.dispose(),
        what: 'the transfer engine',
        // Its jobs run on until the outbox has let go of them.
        afterDependents: true,
      ),
      _ => null,
    };
    if (engine != null) {
      teardowns.add(AppTransfers.followNetwork(engine, network));
    }
    final outboxTransfers = transfers ?? OutboxTransfers.of(engine!);
    // The file each item goes out as, learnt from its job and kept past
    // it: what a save of one's own item reads, not the original it was
    // picked as.
    final sentFiles = SentFiles(
      storage,
      workDirectory: ChatAttach.workDirectory,
    );
    outgoingMedia.sentFileOf = sentFiles.whenSent;
    final following = sentFiles.follow(
      outboxTransfers.watchJobs(const PublishJobFilter()),
    );
    teardowns.addAsync('the sent files', following.cancel);
    final tracked = switch (engine?.tracked) {
      final engine? => SendProgress(
        engine,
        madeBytesOf: outgoingMedia.madeBytesOf,
      ),
      null => null,
    };
    if (tracked != null) {
      final watching = tracked.follow(
        outboxTransfers.watchJobs(const PublishJobFilter()),
      );
      teardowns.addAsync('the send progress', watching.cancel);
    }
    final outbox = AppOutbox(
      transfers: outboxTransfers,
      session: session,
      messages: messages,
      reactions: reactions,
      media: outgoingMedia,
      describe: describe,
      positions: OutgoingPositionStore(storage),
      onMediaLetGo: (keys) => unawaited(sentFiles.letGo(keys)),
      onSent: onSent,
    );
    // It stops watching the jobs and frees the chats' message sources.
    teardowns.addAsync('the outbox', outbox.dispose);
    return (
      outbox: outbox,
      outboxTransfers: outboxTransfers,
      transfers: engine,
      envelope: envelope,
      sentFiles: sentFiles,
      tracked: tracked,
    );
  }
}
