import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/content/app_reaction_set.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_chat_facts.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_chat_rights.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_lab.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_audio.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_recording.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_transcription.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_center_band_store.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_history.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_opening.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_stores.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/local_file_pictures.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/sent_document_history.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/attach_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/app_pictures.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/device_files.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart'
    show DeviceLibrary;
import 'package:chat_scroll_view_example/src/feature/notifications/model/notifications_group.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_files.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:chat_scroll_view_example/src/feature/speech/controller/app_speech.dart';
import 'package:content_assets/content_assets.dart' show ContentAssetScope;
import 'package:content_model/content_model.dart'
    show KeyValueStore, MessageCache, MessageCatchUp, RichClipboard, SyncEngine;
import 'package:mpx_capture/mpx_capture.dart' show CaptureCache;
import 'package:mpx_core/mpx_core.dart' show MediaKey;

/// What an open chat is made of over the account's server.
abstract final class ChatComposition {
  /// The chats of [backend], each history from [cache] first and kept current
  /// by [sync] where account sync runs. [outliveLaunch] is whether they are the
  /// same conversations at the next launch.
  static ChatRepository repository({
    required AccountBackend backend,
    required MessageCache cache,
    required AppOutbox outbox,
    required ChatCenterBandStore centerBands,
    required DraftStore drafts,
    required AccountChatFacts facts,
    required AccountChatRights rights,
    required AccountSync? sync,
    required bool outliveLaunch,
  }) => ChatRepository$Account(
    opening: opening(
      session: backend.session,
      outbox: outbox,
      centerBands: centerBands,
      drafts: drafts,
      facts: facts,
      rights: rights,
      sync: sync,
    ),
    history: (chatId) => history(
      chatId,
      backend: backend,
      cache: cache,
      sync: sync?.engine,
      catchUp: sync?.chatBoxes,
    ),
    outlivesLaunch: outliveLaunch,
  );

  /// Opens the history of [chatId] on [backend], from [cache] first, kept
  /// current by [sync] and [catchUp].
  ///
  /// The user is signed in first (on the first launch the server is asked):
  /// which messages are their own shows with the first row.
  static Future<ChatHistory> history(
    ChatId chatId, {
    required AccountBackend backend,
    required MessageCache cache,
    SyncEngine? sync,
    MessageCatchUp? catchUp,
  }) async {
    await backend.session.signIn();
    return ChatHistory.open(
      backend.history,
      chat: chatId,
      numbering: backend.messages.numbering,
      cache: cache,
      sync: sync,
      catchUp: catchUp,
    );
  }

  /// What an open chat takes from the app, with its composer's and its attach
  /// sheet's parts, of what [config] and [lab] say.
  static ChatDependencies dependencies({
    required Account account,
    required NotificationsGroup notifications,
    required AppAudio audio,
    required AppPlayback playback,
    required AppTranscription transcription,
    required AppSpeech speech,
    required AppRecording recording,
    required ChatStores stores,
    required AppReactionSet reactions,
    required PanelContent panel,
    required EditorDependencies editor,
    required AppPictures pictures,
    required DeviceFiles files,
    required ContentAssetScope assets,
    required Future<int> Function(Iterable<MediaKey> keys) warmPreviews,
    required DeviceLibrary deviceLibrary,
    required CaptureCache captures,
    required MessageCache messageCache,
    required SentFiles sentFiles,
    required OutgoingMedia outgoingMedia,
    required RichClipboard clipboard,
    required KeyValueStore storage,
    required DiagnosticsJournal journal,
    required AppConfig config,
    required AppLab lab,
  }) => ChatDependencies(
    account: account,
    notifications: notifications,
    audio: audio,
    playback: playback,
    transcription: transcription,
    speech: speech,
    recording: recording,
    stores: stores,
    reactions: reactions,
    composer: ComposerDependencies(
      panel: panel,
      mentions: account.backend.mentions,
      clipboard: clipboard,
      reachable: account.backend.reachable,
    ),
    attach: AttachDependencies(
      library: deviceLibrary,
      captures: captures,
      saver: files.saver,
      options: storage,
      samplesGlass: lab.tuning.sheetSamplesGlass,
      emoji: panel.emoji,
      recents: panel.recents,
      keyboardHeights: panel.keyboardHeights,
      editor: editor,
      filePictures: LocalFilePictures(outgoingMedia),
      openSentHistory: ({required monthOf}) => SentDocumentHistory(
        cache: messageCache,
        user: () => account.backend.session.user,
        rowOf: account.backend.history.rowOf,
        // What an item went out as before what it was picked as.
        pathOf: (key) async =>
            await sentFiles.pathOf(key) ?? await outgoingMedia.pathOf(key),
        monthOf: monthOf,
      ),
    ),
    pictures: pictures,
    files: files,
    assets: assets,
    warmPreviews: warmPreviews,
    journal: journal,
    messageLengthMax: config.messageLengthMax,
    resolveHistoryLinkPreviews: config.resolveHistoryLinkPreviews,
    lab: lab,
  );

  /// The steps every repository of the app's chats opens one with.
  static ChatOpening opening({
    required AccountSession session,
    required AppOutbox outbox,
    required ChatCenterBandStore centerBands,
    required DraftStore drafts,
    required AccountChatFacts facts,
    required AccountChatRights rights,
    required AccountSync? sync,
  }) => ChatOpening(
    outbox: outbox,
    session: session,
    centerBands: centerBands,
    drafts: drafts,
    facts: facts,
    rights: rights,
    accountReadMark: sync?.readMarkOf,
  );
}
