import 'dart:async';

import 'package:attach_sheet/attach_sheet.dart' show AttachSentEdits;
import 'package:chat_outbox/chat_outbox.dart' show OutboxTransfers;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/lottie_playback.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/video_playback.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/demo_outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/demo_transfers.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_files.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/shipped_packs_seed.dart';
import 'package:content_model/content_model.dart'
    as chat
    show ChatDiagnostics, ChatEventCategory, ChatEventLevel, DiagnosticOp;
import 'package:emoji_catalog_pack/emoji_catalog_pack.dart'
    show EmojiCatalogStructure;
import 'package:emoji_data/emoji_data.dart' show EmojiCatalogLoader;
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:l/l.dart';
import 'package:mpx/mpx.dart' show IDeviceSignals;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart' show EditFiles;
import 'package:mpx_transfer/mpx_transfer.dart' show TransferEnvelope;

/// Transient objects used only while composing `Dependencies`.
///
/// What a later step needs from an earlier one but the running app does not
/// read: they stay here and never become fields of the container. The
/// [teardowns] are the exception that outlives the run: on success they
/// become what `Dependencies.dispose` frees, on a failure the run unwinds
/// them before it rethrows.
final class InitializationContext {
  /// An empty scratch pad over [environment]; [beforeStarted] runs before
  /// each work [start] begins (a test delays or fails it there).
  InitializationContext(this.environment, {this.beforeStarted});

  /// What the run takes from outside the app.
  final InitializationEnvironment environment;

  /// Everything the steps made, in the order they made it.
  final TeardownStack teardowns = TeardownStack();

  /// Awaited before each started work runs, with its name; null outside a
  /// test.
  final Future<void> Function(String work)? beforeStarted;

  /// The work [start] began, by name, each settled when it ended (never
  /// with an error): its readiness.
  final Map<String, Future<void>> started = {};

  // --- Work behind the first frame ------------------------------------------

  /// Starts [work], named [what], without the run waiting for it: the first
  /// frame does not need it.
  ///
  /// The work still owns its failure: it is logged and reported to the
  /// diagnostics journal (`startedWorkFailed`, category `startup`) and the
  /// app runs on. The returned future (also in [started]) settles when the
  /// work ended and never fails; a step that needs the work's result is
  /// handed that, not the work awaited in place.
  ///
  /// [afterFirstFrame] waits for the first frame before the work begins:
  /// work that runs on this isolate (parsing, building) or queues ahead of
  /// the first screen's reads would otherwise run in the run's own awaits
  /// and still delay the frame. It does not begin when the run failed or the
  /// app was disposed meanwhile.
  ///
  /// [closeWaits] holds the closes registered before it (the app database's
  /// among them) until the work settled, for work that writes into them;
  /// other work is let go on close, as a timer would be.
  Future<void> start(
    String what,
    Future<void> Function() work, {
    bool afterFirstFrame = false,
    bool closeWaits = false,
  }) {
    final settled =
        Future.sync(() async {
          if (afterFirstFrame) {
            if (environment.firstFrame case final firstFrame?) {
              await firstFrame();
            }
            if (teardowns.isClosed) return;
          }
          if (beforeStarted case final hook?) await hook(what);
          await work();
        }).then<void>(
          (_) {},
          onError: (Object error, StackTrace stackTrace) {
            l.w('The started work "$what" failed: $error', stackTrace);
            chat.ChatDiagnostics.current.emit(
              chat.ChatEventLevel.warning,
              chat.ChatEventCategory.startup,
              InitializationOp.startedWorkFailed,
              fields: () => {'work': what},
              error: error,
              stackTrace: stackTrace,
            );
          },
        );
    started[what] = settled;
    if (closeWaits) teardowns.addAsync(what, () => settled);
    return settled;
  }

  /// The bytes store of fetched media; the pipeline, the engine, the
  /// captures and the wallpaper's downloaded artwork read it.
  late final IBytesStore bytes;

  /// The demo server's chats and which shipped packs were installed, loaded
  /// with the stores and read by the outbox and the packs.
  late final DemoChatServer chatServer;

  /// See [chatServer].
  late final ShippedPacksSeed packSeed;

  /// The playback clock, the host's rather than the scope's: the Lottie
  /// frame scheduler follows it, and it must exist before the decoder does,
  /// which is before the scope.
  late final PlaybackClock clock;

  /// The pool of platform textures the decoders write into, or null where
  /// there is none (or the switch is off).
  late final FrameTexturePool? textures;

  /// The decoders by kind, for the pipeline.
  late final DecoderRegistry decoders;

  /// The Lottie and the video playback, when the platform could start them.
  late final LottiePlayback? lottiePlayback;

  /// See [lottiePlayback].
  late final VideoPlayback? videoPlayback;

  /// The bytes store's HTTP client when Giphy made one; the captures read
  /// through it.
  late final HttpBytesClient? bytesClient;

  /// The device's network, power and memory signals.
  late final IDeviceSignals signals;

  /// The app's visibility, which the pause policies and the engine read.
  late final WidgetsPlaybackLifecycleSource lifecycle;

  /// The user's outgoing media and the asset pipeline over every source.
  late final DemoOutgoingMedia outgoingMedia;

  /// See [outgoingMedia].
  late final AssetPipeline pipeline;

  /// Where the edits of picked photos are kept, and whether it outlives the
  /// app.
  late final EditFiles editFiles;

  /// See [editFiles].
  late final bool keepsEdits;

  /// When this run began to write the files of its sends and edits: older ones
  /// are an earlier run's.
  late final DateTime workStartedAt;

  /// The edits of what was sent, which the outbox's jobs may ask for before
  /// the step that makes them has run.
  final Completer<AttachSentEdits> sentEdits = Completer();

  /// The jobs of the outbox, made with it.
  late final OutboxTransfers outboxTransfers;

  /// The debug panel's network cut, made with the outbox: the engine's
  /// network feed and the dev server's client read it.
  late final DemoNetworkCut networkCut;

  /// The file each of the user's own items went out as, made with the
  /// outbox: the saver reads it before the item's source.
  late final DemoSentFiles sentFiles;

  /// The engine's transfers as the media cells show them; null without an
  /// engine.
  late final TrackedTransfers? trackedTransfers;

  /// The platform's transfer envelope, made with the outbox; on Android its
  /// notification permission is the message notices' too.
  late final TransferEnvelope? envelope;

  /// Whether the fonts that draw emoji as text are there; set once the
  /// glyph probe's wait ends.
  late final ValueNotifier<bool> glyphFontsReady;

  /// Reads the emoji catalogue's structure, keywords and shortcodes.
  late final EmojiCatalogLoader emojiLoader;

  /// The catalogue's structure, read since the run's start; the catalogue
  /// step awaits it.
  late final Future<EmojiCatalogStructure> emojiStructure;

  /// The debug panel's switch for a demo server that answers nothing while
  /// the device keeps its network; the connection reads it, the lab tools
  /// flip it.
  late final ValueNotifier<bool> serverSilent;
}

/// What the start reports of the work it did not wait for.
enum InitializationOp implements chat.DiagnosticOp {
  /// Work started behind the first frame failed; the app runs on without
  /// it. `work` names it.
  startedWorkFailed,
}
