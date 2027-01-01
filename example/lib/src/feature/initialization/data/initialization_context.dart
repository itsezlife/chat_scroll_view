import 'dart:async';

import 'package:attach_sheet/attach_sheet.dart' show AttachSentEdits;
import 'package:chat_outbox/chat_outbox.dart' show OutboxTransfers;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/content/app_reaction_set.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_connection.dart';
import 'package:chat_scroll_view_example/src/feature/app/data/app_stores.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/message_sound_bytes.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/page_recordings.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/attach_edits.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart'
    show DeviceLibrary;
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_stack_composition.dart'
    show GlyphSupportParts, MediaDecoders;
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_files.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/platform/local_file.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/known_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/library_files.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/packs_composition.dart'
    show EmojiParts;
import 'package:chat_scroll_view_example/src/feature/speech/data/likely_languages.dart';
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
import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:l/l.dart';
import 'package:mpx/mpx.dart'
    show IDeviceSignals, NetworkAutoDownloadPolicy, NetworkClass;
import 'package:mpx_core/mpx_core.dart' hide DiagnosticOp;
import 'package:mpx_editor/mpx_editor.dart' show EditFiles;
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

  /// The local corpus of Lottie stickers; [CorpusStickerPack.none] when the
  /// build has none.
  late final CorpusStickerPack corpus;

  /// The Giphy clips this session lists and plays, or null without a key.
  late final GiphyContent? giphy;

  /// What the app knows of a piece of content by its key: the packs, the
  /// corpus, Giphy's clips and the files the lab and the backend's chats
  /// carry.
  late final KnownContent known;

  /// The files the server keeps, in the bytes store as they are asked for.
  late final LibraryFiles files;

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

  /// What of the media comes by itself, and on which networks.
  late final NetworkAutoDownloadPolicy downloads;

  /// The network the connection, the server and the transfer engine follow:
  /// the device's, through the lab's switch where there is one.
  late final ValueListenable<NetworkClass> network;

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

  /// The reactions there are, and what draws each.
  late final AppReactionSet reactions;

  /// The outgoing messages, made before the account they are of.
  late final AppOutbox outbox;

  /// The transfer engine the outbox's jobs run in; null when the environment
  /// gave the outbox a fake.
  late final Transfers? transfers;

  /// The user's outgoing media and the asset pipeline over every source.
  late final OutgoingMedia outgoingMedia;

  /// See [outgoingMedia].
  late final AssetPipeline pipeline;

  /// What the pipeline fetches with: any content's bytes.
  late final ContentFetcher fetcher;

  /// What the pipeline learns a key by.
  late final MediaResolver resolver;

  /// Where the edits of picked photos are kept, and whether it outlives the
  /// app.
  late final EditFiles editFiles;

  /// See [editFiles].
  late final bool keepsEdits;

  /// The folder of the app's own files, which the platform does not empty;
  /// null where nothing is kept in files.
  late final String? filesFolder;

  /// When this run began to write the files of its sends and edits: older ones
  /// are an earlier run's.
  late final DateTime workStartedAt;

  /// The edits of picked photos and the chats' attach drafts, opened with the
  /// outbox there.
  late final AttachEdits edits;

  /// The edits of what was sent, which the outbox's jobs may ask for before
  /// the step that makes them has run.
  final Completer<AttachSentEdits> sentEdits = Completer();

  /// The jobs of the outbox, made with it.
  late final OutboxTransfers outboxTransfers;

  /// The file each of the user's own items went out as, made with the
  /// outbox: the saver reads it before the item's source.
  late final SentFiles sentFiles;

  /// The engine's transfers as the media cells show them; null without an
  /// engine.
  late final TrackedTransfers? trackedTransfers;

  /// [trackedTransfers] with what the device holds outside the engine's cache
  /// before it: what the saver, the file opener and the player ask for a whole
  /// content; null with it.
  late final TrackedTransfers? localTransfers;

  /// The recordings a web page holds itself, among [localTransfers]; none
  /// elsewhere.
  late final PageRecordings recordings;

  /// The whole file of a voice, a round video or music, the user's own from
  /// this device.
  late final MessageSoundBytes soundBytes = MessageSoundBytes(
    local: [sentFiles, outgoingMedia, recordings],
    server: (key) async => (await known.file(key))?.bytes,
    readFile: $readLocalFile,
  );

  /// The platform's side of the sound, which the player and the recorder are
  /// made over too.
  late final SoundPorts sound;

  /// What the user likely speaks.
  late final LikelyLanguages likelyLanguages;

  /// The server that hears recordings; null in a build without one.
  late final ClipRecogniser? serverSpeech;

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
}

/// What the start reports of the work it did not wait for.
enum InitializationOp implements DiagnosticOp {
  /// Work started behind the first frame failed; the app runs on without
  /// it. `work` names it.
  startedWorkFailed,
}
