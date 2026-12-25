import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_connection.dart';
import 'package:chat_scroll_view_example/src/feature/app/data/app_stores.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart'
    show DeviceLibrary;
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_stack_composition.dart'
    show GlyphSupportParts, MediaDecoders;
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/app_transfers.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_files.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/packs_composition.dart'
    show EmojiParts;
import 'package:content_model/content_model.dart'
    show
        ChatDiagnostics,
        ChatEventCategory,
        ChatEventLevel,
        DiagnosticOp,
        KeywordSource;
import 'package:emoji_catalog_pack/emoji_catalog_pack.dart'
    show EmojiCatalogStructure;
import 'package:emoji_data/emoji_data.dart'
    show EmojiCatalog, EmojiCatalogLoader;
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:l/l.dart';
import 'package:mpx/mpx.dart' show IDeviceSignals;
import 'package:mpx_core/mpx_core.dart' hide DiagnosticOp;
import 'package:mpx_transfer/mpx_transfer.dart'
    show TransferEnvelope, Transfers;

/// Transient objects used only while composing `Dependencies`.
///
/// What a later step needs from an earlier one before it has its place in the
/// container's groups, or the running app does not read at all. The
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
            ChatDiagnostics.current.emit(
              ChatEventLevel.warning,
              ChatEventCategory.startup,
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

  /// The app's stores, loaded; the steps group them by owner.
  late final LoadedStores stores;

  /// The demo server's chats, loaded with the stores and read by the outbox.
  late final ChatServer$Fake chatServer;

  /// The local corpus of Lottie stickers; [CorpusStickerPack.none] when the
  /// build has none.
  late final CorpusStickerPack corpus;

  /// The Giphy clips this session lists and plays, or null without a key.
  late final GiphyContent? giphy;

  /// The decoders by kind, for the pipeline, and what they share with the
  /// asset cache. The clock among it is the host's rather than the scope's:
  /// the Lottie frame scheduler follows it, and it must exist before the
  /// decoder does, which is before the scope.
  late final MediaDecoders media;

  /// The bytes store's HTTP client when Giphy made one; the captures read
  /// through it.
  late final HttpBytesClient? bytesClient;

  /// The device's network, power and memory signals.
  late final IDeviceSignals signals;

  /// The app's visibility, which the pause policies and the engine read.
  late final WidgetsPlaybackLifecycleSource lifecycle;

  /// The device photo library and the players its videos, the camera's
  /// captures and the chat's clips play on; made on the first read.
  late final DeviceLibrary deviceLibrary;

  /// The connection status, which the backend, the outbox and the account's
  /// sync are made over.
  late final AccountConnection connection;

  /// The server the account is on.
  late final AccountBackend backend;

  /// The outgoing messages, made before the account they are of.
  late final AppOutbox outbox;

  /// The transfer engine the outbox's jobs run in; null when the environment
  /// gave the outbox a fake.
  late final Transfers? transfers;

  /// The user's outgoing media and the asset pipeline over every source.
  late final OutgoingMedia outgoingMedia;

  /// See [outgoingMedia].
  late final AssetPipeline pipeline;

  /// The debug panel's network cut: the connection, the in-process server,
  /// the engine's network feed and the dev server's client read it.
  late final NetworkCut networkCut;

  /// The file each of the user's own items went out as, made with the
  /// outbox: the saver reads it before the item's source.
  late final SentFiles sentFiles;

  /// The platform's transfer envelope, made with the outbox; on Android its
  /// notification permission is the message notices' too.
  late final TransferEnvelope? envelope;

  /// Whether the fonts that draw emoji as text are there; set once the
  /// glyph probe's wait ends.
  late final ValueNotifier<bool> glyphFontsReady;

  /// The glyph probe, its observer of the bake and where baked pages are
  /// kept.
  late final GlyphSupportParts glyphs;

  /// The emoji structure and the shipped keyword packs.
  late final EmojiCatalog catalog;

  /// See [catalog].
  late final KeywordSource keywords;

  /// The emoji collections, their search and the recents as the panel shows
  /// them.
  late final EmojiParts emoji;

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
enum InitializationOp implements DiagnosticOp {
  /// Work started behind the first frame failed; the app runs on without
  /// it. `work` names it.
  startedWorkFailed,
}
