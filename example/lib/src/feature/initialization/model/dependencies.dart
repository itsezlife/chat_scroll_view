import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/l10n/app_language.dart';
import 'package:chat_scroll_view_example/src/common/storage/database.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_chrome_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_lab.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_audio.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_recording.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_transcription.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_stores.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_stores.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_context.dart'
    show InitializationContext;
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_metrics.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/app_pictures.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/device_files.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notifications_group.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:chat_scroll_view_example/src/feature/speech/controller/app_speech.dart';
import 'package:content_assets/content_assets.dart' show ContentAssetScope;
import 'package:content_model/content_model.dart'
    show KeyValueStore, MessageCache, RichClipboard;
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart'
    show AutoDownloadPolicy, PlaybackActivity;
import 'package:vector_graphics/vector_graphics.dart' show BytesLoader;

/// The app-lifetime objects the running app reads: the process's own, and one
/// group for each part of the app that owns the rest.
///
/// Filled step by step by `$initializeDependencies`, in the order of its
/// steps; the fields are read only after it returns. Transient objects used
/// only during composition live on [InitializationContext], not here.
///
/// Nothing here is a service locator. The app widget alone reads it
/// ([Dependencies.of]) and hands each screen its group; no feature takes the
/// whole. The per-chat controllers are the chat's, and a disposed chat leaves
/// all of this usable.
class Dependencies {
  /// A container over [config] that the steps fill.
  Dependencies({required this.config});

  /// The dependencies from the closest [InheritedDependencies].
  factory Dependencies.of(BuildContext context) =>
      InheritedDependencies.of(context);

  /// Puts the dependencies above [child].
  Widget inject(Widget child) =>
      InheritedDependencies(dependencies: this, child: child);

  /// Step timings of the initialization run that filled this container.
  late final InitializationMetrics initializationMetrics;

  /// The work the run started behind the first frame, by name, each
  /// settled once it ended (a failure is journaled, never thrown here):
  /// what a surface or a check waits on when it needs that work done.
  late final Map<String, Future<void>> startedWork;

  /// What the build was configured with.
  final AppConfig config;

  // --- Lifetime ---

  /// What the steps made, freed by [dispose]; set by the run that filled
  /// this container.
  late final TeardownStack teardowns;

  /// Whether [dispose] has run.
  bool get isDisposed => teardowns.isClosed;

  /// Frees what the steps made, in the reverse of the order they made it;
  /// an asynchronous close is started, not awaited (see [TeardownStack]).
  /// Idempotent. What the environment handed in is left as it is.
  void dispose() => teardowns.dispose();

  // --- Diagnostics ---

  /// Every diagnostics event of the process (the Logs screen's records): on
  /// disk at the app's start, in memory in a test.
  late final DiagnosticsJournal journal;

  // --- Storage ---

  /// The app database: the app's key-value values and the message cache's
  /// tables; a file on native platforms, the browser's storage on the web,
  /// in memory in a test or with the disk tiers off.
  late final Database database;

  /// The device's copy of the chats' messages, which a chat already read
  /// opens from without a connection and after a restart: tables of the
  /// [database] (for this launch only where that is in memory).
  late final MessageCache messageCache;

  /// The adapter every store writes through.
  late final KeyValueStore keyValueStore;

  /// The language the user reads the app in.
  late final StoredSetting<AppLanguage> language;

  /// The clipboard every copy and paste goes through: plain text for other
  /// apps, and the text with its entities for this one (ADR 032). Not
  /// disposed: it holds nothing.
  late final RichClipboard clipboard;

  // --- Media ---

  /// The app's sound: who may sound or record, and the short sounds and
  /// haptics.
  late final AppAudio audio;

  /// The one player of the chats' voices, music and round videos, and what
  /// stands over it: the bar, the full player, the floating round video.
  late final AppPlayback playback;

  /// The words of the chats' voices and round videos, asked for one by one.
  late final AppTranscription transcription;

  /// Speech turned into text, as the user set it: this device's engine and its
  /// models, and where a recording is heard.
  late final AppSpeech speech;

  /// The app's one recorder of voices and round videos.
  late final AppRecording recording;

  /// The asset cache the panel pages and the composer's inline content draw
  /// through. Glyphs are baked sprites where an atlas is registered with it
  /// and text where none is.
  late final ContentAssetScope assets;

  /// What the media editor takes, the pictures the user made for the app
  /// itself among it.
  late final EditorDependencies editor;

  /// How the user makes the app's own pictures, in the media editor.
  late final AppPictures pictures;

  /// What decides whether missing media downloads by itself: the platform's
  /// limits per conversation class over the device's network class, weighed
  /// per surface by the kind of chat it shows
  /// (`ChatDeliveryKind.downloadContext`); the panel's catalogue previews
  /// always download
  /// (`PanelCatalogViewport.catalogDownloadContext`); an SVG document's
  /// preview never does (`SvgDocumentPreview.downloadContext`).
  late final AutoDownloadPolicy autoDownload;

  /// Whether the device is saving power; the clock pauses while it is true.
  ///
  /// A stub switch: the example detects nothing. A host sets it from the
  /// battery saver (macOS and Windows: Low Power Mode and Battery Saver; see
  /// docs/host-integration.md) and may combine several signals.
  late final ValueNotifier<bool> lowPower;

  /// Turns the app's focus and visibility, [lowPower], the system's
  /// reduced-motion setting and the overlays over the chat into pause layers
  /// of [assets]'s clock. `holdOverlay` is what the navigator observer calls.
  late final PlaybackActivity activity;

  /// The wallpaper patterns' artwork; a downloaded one is kept compiled in
  /// the bytes store.
  late final Map<String, BytesLoader> wallpaperArtwork;

  // --- What each part of the app owns ---

  /// The signed-in account: its server, sync, connection, outbox and chats.
  late final Account account;

  /// The notifications of the [account]'s messages.
  late final NotificationsGroup notifications;

  /// What the device keeps of the chats beside their messages.
  late final ChatStores chatStores;

  /// What the chat list keeps on the device.
  late final ChatListStores chatListStores;

  /// What the emoji, sticker and GIF panel lists.
  late final PanelContent panel;

  /// How content leaves the app for the device.
  late final DeviceFiles files;

  /// The lab's part of the app's seams; [AppLab.none] in a build without the
  /// lab, or with every tool of it off.
  AppLab lab = AppLab.none;

  // --- What each screen takes ---

  /// What an open chat takes, its composer and its attach sheet among it.
  late final ChatDependencies chat;

  /// What the app-level scopes provide.
  AppChromeDependencies get chrome => AppChromeDependencies(
    assets: assets,
    tuning: lab.tuning,
    glassLite: config.glassLite,
  );
}

/// {@template inherited_dependencies}
/// Hands the app's [Dependencies] to the subtree.
/// {@endtemplate}
class InheritedDependencies extends InheritedWidget {
  /// {@macro inherited_dependencies}
  const InheritedDependencies({
    required this.dependencies,
    required super.child,
    super.key,
  });

  /// The container the subtree reads.
  final Dependencies dependencies;

  /// The dependencies from the closest instance of this class that encloses
  /// [context], if any.
  static Dependencies? maybeOf(BuildContext context) =>
      (context
                  .getElementForInheritedWidgetOfExactType<
                    InheritedDependencies
                  >()
                  ?.widget
              as InheritedDependencies?)
          ?.dependencies;

  static Never _notFoundInheritedWidgetOfExactType() => throw ArgumentError(
    'Out of scope, not found inherited widget '
        'a InheritedDependencies of the exact type',
    'out_of_scope',
  );

  /// The dependencies from the closest instance of this class that encloses
  /// [context].
  static Dependencies of(BuildContext context) =>
      maybeOf(context) ?? _notFoundInheritedWidgetOfExactType();

  // The container is fixed for the process: nothing below ever rebuilds
  // because of it.
  @override
  bool updateShouldNotify(InheritedDependencies oldWidget) => false;
}
