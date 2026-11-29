import 'package:chat_scroll_view_example/src/app/lottie_playback.dart';
import 'package:chat_scroll_view_example/src/app/video_playback.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/shipped_packs_seed.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_media.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_sent_files.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_transfers.dart';
import 'package:emoji_data/emoji_data.dart' show EmojiCatalogLoader;
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx/mpx.dart' show IDeviceSignals;
import 'package:mpx_core/mpx_core.dart';

/// Transient objects used only while composing `Dependencies`.
///
/// What a later step needs from an earlier one but the running app does not
/// read: they stay here and never become fields of the container. The
/// [teardowns] are the exception that outlives the run: on success they
/// become what `Dependencies.dispose` frees, on a failure the run unwinds
/// them before it rethrows.
final class InitializationContext {
  /// An empty scratch pad over [environment].
  InitializationContext(this.environment);

  /// What the run takes from outside the app.
  final InitializationEnvironment environment;

  /// Everything the steps made, in the order they made it.
  final TeardownStack teardowns = TeardownStack();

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

  /// The debug panel's network cut, made with the outbox: the engine's
  /// network feed and the dev server's client read it.
  late final DemoNetworkCut networkCut;

  /// The file each of the user's own items went out as, made with the
  /// outbox: the saver reads it before the item's source.
  late final DemoSentFiles sentFiles;

  /// Whether the fonts that draw emoji as text are there; set once the
  /// glyph probe's wait ends.
  late final ValueNotifier<bool> glyphFontsReady;

  /// Reads the emoji catalogue's structure, keywords and shortcodes.
  late final EmojiCatalogLoader emojiLoader;
}
