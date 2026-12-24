import 'dart:async';

import 'package:attach_sheet/attach_sheet.dart'
    show AttachMediaPreparation, AttachSentEdits;
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_setup.dart';
import 'package:chat_scroll_view_example/src/features/chat/input/chat_attach.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_local_id_store.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_media.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_send_progress.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_sent_files.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_transfers.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_upload_transport.dart';
import 'package:content_model/content_model.dart' show KeyValueStore;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx/mpx.dart' show NetworkClass;
import 'package:mpx_capture/mpx_capture.dart' show CaptureCache;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart' show EditFiles;
import 'package:mpx_transfer/mpx_transfer.dart';

/// What [OutboxSetup.open] makes: the outbox, and the engine and switches
/// around it that the debug panel and the notification ask read (the
/// envelope's notification permission is the message notices' too), and the
/// transfers as the cells show them.
typedef OutboxParts = ({
  DemoOutbox outbox,
  OutboxTransfers outboxTransfers,
  Transfers? transfers,
  DemoUploadTransport? uploadTransport,
  DemoNetworkCut networkCut,
  TransferEnvelope? envelope,
  DemoSentFiles sentFiles,
  TrackedTransfers? tracked,
});

/// Every chat's outgoing messages: the transfer engine their publish jobs
/// run in, uploading to the demo's in-process remote end, and the outbox over
/// it, its sender registered at once, so a job of an earlier run publishes
/// once its chat is opened again.
///
/// The demo server and the local ids it is shown at live in the key-value
/// store, as a real server's history and a client's own ids outlive the
/// app: after a restart a sent message is still sent, where it was.
abstract final class OutboxSetup {
  /// Opens the engine (unless [transfers] stands in for it, as a test's fake
  /// does) and the outbox over it, and registers both on [teardowns]: the
  /// outbox closes first, the engine once it has, its jobs journaled.
  ///
  /// The engine journals in [directory] whatever the disk switch says: the
  /// journal is the outbox's only store, not a cache. [network] is the
  /// device's connectivity, fed to the engine as it changes; the debug
  /// panel's network cut, made here, is fed beside it and gates every
  /// request to the dev upload server. An edited photo is prepared from its
  /// file in [edits], made again by [sentEdits] when it is gone, an edited
  /// video with its own there.
  static Future<OutboxParts> open({
    required TeardownStack teardowns,
    required KeyValueStore storage,
    required DemoChatServer server,
    required IBytesStore bytes,
    required DeviceLibrary deviceLibrary,
    required DemoOutgoingMedia outgoingMedia,
    required PlaybackLifecycleSource lifecycle,
    required ValueListenable<NetworkClass> network,
    required OutboxTransfers? transfers,
    required String? directory,
    required EditFiles edits,
    required Future<AttachSentEdits> sentEdits,
  }) async {
    final networkCut = teardowns.own(DemoNetworkCut(), (cut) => cut.dispose());
    final uploadTransport = DemoUploadTransport();
    final devServer = transfers == null ? DemoTransfers.devServer : null;
    final devServerClient = switch (devServer) {
      null => null,
      _ => teardowns.ownAsync(
        HttpBytesClient(
          middlewares: [
            networkCut.middleware,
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
    final envelope = transfers == null
        ? DemoTransfers.platformEnvelope()
        : null;
    final engine = switch (transfers) {
      null => teardowns.ownAsync(
        await DemoTransfers.open(
          lifecycle: lifecycle,
          transports: DemoTransfers.transportsFor(
            demo: uploadTransport,
            devServer: devServer,
            client: devServerClient,
          ),
          online: network.value != NetworkClass.none,
          store: bytes,
          preparation: sendPreparation,
          envelope: envelope,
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
      teardowns.add(
        DemoTransfers.followNetwork(engine, network, cut: networkCut),
      );
    }
    final outboxTransfers = transfers ?? OutboxTransfers.of(engine!);
    // The file each item goes out as, learnt from its job and kept past
    // it: what a save of one's own item reads, not the original it was
    // picked as.
    final sentFiles = DemoSentFiles(
      storage,
      workDirectory: ChatAttach.workDirectory,
    );
    outgoingMedia.sentFileOf = sentFiles.whenSent;
    final following = sentFiles.follow(
      outboxTransfers.watchJobs(const PublishJobFilter()),
    );
    teardowns.addAsync('the sent files', following.cancel);
    final tracked = switch (engine?.tracked) {
      final engine? => DemoSendProgress(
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
    final outbox = DemoOutbox(
      transfers: outboxTransfers,
      server: server,
      media: outgoingMedia,
      positions: OutgoingPositionStore(storage),
      localIds: DemoLocalIdStore(storage),
      network: network,
      networkCut: networkCut,
      onMediaLetGo: (keys) => unawaited(sentFiles.letGo(keys)),
      // A stand-in engine (a test's fake) answers edits at once; the app
      // takes its time, so an edit's clock shows.
      editLatency: transfers == null
          ? DemoOutbox.defaultEditLatency
          : Duration.zero,
    );
    // It stops watching the jobs and frees the chats' message sources.
    teardowns.addAsync('the outbox', outbox.dispose);
    return (
      outbox: outbox,
      outboxTransfers: outboxTransfers,
      transfers: engine,
      uploadTransport: engine == null ? null : uploadTransport,
      networkCut: networkCut,
      envelope: envelope,
      sentFiles: sentFiles,
      tracked: tracked,
    );
  }
}
