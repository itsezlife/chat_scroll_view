import 'dart:async';

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_transcription.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/chat_playback.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/sound_refusals.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_files.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_rights.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_track_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_media_saves.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart'
    show DeviceLibrary;
import 'package:chat_scroll_view_example/src/feature/media_viewer/data/chat_media_entries.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_time.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ListenableBridge;
import 'package:content_model/content_model.dart'
    show
        LinkPreview,
        LinkPreviewResolver,
        MediaItem,
        TranscribedLanguage,
        TranscriptionFailure,
        TranscriptionState$Done,
        TranscriptionState$Partial;
import 'package:flutter/foundation.dart' show ValueChanged, ValueGetter, kIsWeb;
import 'package:flutter/widgets.dart' show BuildContext, Rect;
import 'package:message_media/message_media.dart';
import 'package:mpx_ui/mpx_ui.dart' show ViewerActionRequest;

/// Opens the options of the item a part names in a message, over the item's
/// global rect: the options' semantics action.
typedef ChatItemMenuOpener =
    void Function(
      BuildContext context,
      int messageId,
      MediaHitPart part,
      Rect rect,
    );

/// The way the viewer edits an item of the message [messageId]; null where it
/// may not be edited there.
typedef ChatViewerEditOf =
    ChatViewerItemEdit? Function(int messageId, MediaItem item);

/// Edits [item] over the open viewer, whose [request] closes it.
typedef ChatViewerItemEdit =
    FutureOr<void> Function(MediaItem item, ViewerActionRequest request);

/// The open chat's media: what its cells remember, the lookups of its link
/// previews, and the viewer over its lists.
final class ChatSession$Media implements MessageMediaTaps {
  /// The media of [chat], a chat of [kind], its clips played by
  /// [library]'s players. An item just sent flies in from [sendOrigin]; with
  /// [resolveHistoryLinkPreviews] a message that came without a page has its
  /// links looked up. A viewer's action is one of [actions], its outcome
  /// heard by [onOutcome]; [openItemMenu] opens an item's options, and
  /// [viewerEditOf] its editor over the viewer.
  ChatSession$Media(
    TeardownStack teardowns, {
    required OpenedChat chat,
    required ChatDeliveryKind kind,
    required this.linkPreviews,
    required MessageMediaPolicy policy,
    required String title,
    required DeviceLibrary library,
    required AppPlayback playback,
    required AppTranscription transcription,
    required MediaItemRect sendOrigin,
    required bool resolveHistoryLinkPreviews,
    required ChatSession$Feedback feedback,
    required ChatSession$Rights rights,
    required ChatSession$Files files,
    required ChatActions actions,
    required ValueChanged<ChatActionOutcome> onOutcome,
    required ChatSurfaces surfaces,
    required ChatItemMenuOpener openItemMenu,
    required ChatViewerEditOf viewerEditOf,
  }) : _chat = chat,
       _kind = kind,
       _library = library,
       _feedback = feedback,
       _rights = rights,
       _files = files,
       _actions = actions,
       _onOutcome = onOutcome,
       _surfaces = surfaces,
       _openItemMenu = openItemMenu,
       _viewerEditOf = viewerEditOf {
    state = teardowns.own(
      MessageMediaState(sendOrigin: sendOrigin),
      (state) => state.dispose(),
    );
    teardowns.add(() => _$history?.dispose());
    sounds =
        teardowns.own(
            playback.open(chat.chatId, chat.source),
            (sounds) => sounds.close(),
          )
          ..onRefused = ((refusal) =>
              feedback.showNotice(refusal.text(feedback.l10n)))
          ..onOnceRefused = ((request, refusal) =>
              feedback.showNotice(refusal.text(feedback.l10n, request)))
          ..peer = (name: title, kind: kind)
          ..actions = ChatTrackActions$Session(
            changes: ListenableBridge(
              rights.host.capabilities.select((c) => c.protection),
            ),
            actions: actions,
            saves: files.saves,
            onOutcome: onOutcome,
          );
    host = teardowns.own(
      MessageMediaBinding(
        chatId: chat.chatId,
        resolver: linkPreviews,
        downloadContext: kind.downloadContext,
        resolveHistoryLinkPreviews: resolveHistoryLinkPreviews,
        taps: this,
        sounds: sounds,
        policy: policy,
      ),
      (host) => host.dispose(),
    );
    _transcription = transcription;
    teardowns.add(
      transcription.open(
        chat.chatId,
        (message, id) =>
            switch (_itemsOf(message).where((item) => item.id == id)) {
              Iterable(firstOrNull: final item?) => (
                item: item,
                caption: switch (chat.source.getMessage(message)) {
                  ChatMessage$User(:final content) => content,
                  _ => '',
                },
              ),
              _ => null,
            },
        title: title,
        // No chat of this app is a secret one.
        isSecret: false,
      ),
    );
    transcripts = teardowns.own(
      MediaTranscripts(
        chat: chat.chatId,
        transcription: transcription.transcripts,
        state: state,
        rows: host.policy.rows,
        onModelMissing: (_, language) =>
            unawaited(_openSpeechSettings(language)),
        onRefused: (_, reason) => feedback.showNotice(
          reason == TranscriptionFailure.tooLong
              ? feedback.l10n.mediaTranscriptTooLong
              : feedback.l10n.mediaTranscriptFailed,
        ),
      ),
      (transcripts) => transcripts.dispose(),
    );
  }

  late final AppTranscription _transcription;

  bool _$isSpeechOpen = false;

  // Asked of two voices in a row, or twice of one, the settings open once.
  Future<void> _openSpeechSettings(TranscribedLanguage? language) async {
    if (_$isSpeechOpen) return;
    _$isSpeechOpen = true;
    try {
      await _surfaces.openSpeechSettings(language);
    } finally {
      _$isSpeechOpen = false;
    }
  }

  /// The buttons that ask for the words of the chat's voices and round
  /// videos; an item nothing hears has none.
  late final MediaTranscripts transcripts;

  /// What Copy takes of the words open in the message [messageId]; null for
  /// none.
  String? copiedWordsOf(int messageId) {
    for (final item in _itemsOf(messageId)) {
      if (!state.isTranscriptOpen(item.id)) continue;
      final heard = switch (_transcription.transcripts.stateOf((
        chat: _chat.chatId,
        message: messageId,
        item: item.id,
      )).value) {
        TranscriptionState$Done(:final text) ||
        TranscriptionState$Partial(:final text) => text,
        _ => '',
      };
      return host.policy.rows.transcript.copyOf(
        transcript: MediaTranscript(text: MediaTranscriptText.heard(heard)),
      );
    }
    return null;
  }

  List<MediaItem> _itemsOf(int messageId) =>
      _chat.source.getMessage(messageId)?.media ?? const [];

  final OpenedChat _chat;
  final ChatDeliveryKind _kind;
  final DeviceLibrary _library;
  final ChatSession$Feedback _feedback;
  final ChatSession$Rights _rights;
  final ChatSession$Files _files;
  final ChatActions _actions;
  final ValueChanged<ChatActionOutcome> _onOutcome;
  final ChatSurfaces _surfaces;
  final ChatItemMenuOpener _openItemMenu;
  final ChatViewerEditOf _viewerEditOf;

  /// Looks up link previews, for a received
  /// message that came without a page: the page's Open Graph tags, fetched
  /// from here. A browser's page may not fetch another site's, so the web
  /// shows the address alone.
  final LinkPreviewResolver linkPreviews;

  /// What the chat's media items remember while it is open (a revealed
  /// spoiler, where each item is on screen): one per chat, above the list,
  /// so leaving the chat and coming back hides the spoilers again.
  /// Its outgoing items fly in from the picker's thumbnails: each origin
  /// is the outbox's, taken once.
  late final MessageMediaState state;

  /// The chat's media seams: the platform's media policy, the link preview
  /// lookups, the viewer, the item menu and the card's taps.
  late final MessageMediaBinding host;

  /// What the chat's voices, round videos and music play through; what plays
  /// goes on when the chat closes.
  late final ChatPlayback sounds;

  // The chat's media lists the viewer pages through; made on the first open.
  ScanningChatMediaHistory? _$history;

  // Opens the viewer on a tapped picture, over the chat's whole list of its
  // kind; a file alone has no page in it and opens with the system
  // ([ChatFileActions.open]; on the web a tap downloads it).
  @override
  void openViewer(
    BuildContext cell,
    MediaViewerRequest request,
    List<MediaItem> items, {
    ValueGetter<ViewOncePictureRow?>? cellOf,
  }) {
    if (_feedback.isClosed) return;
    if (items.where((item) => item.id == request.item).firstOrNull
        case final item? when item.isVeiled) {
      return _openOnce(cell, request, item, cellOf);
    }
    if (!ChatMediaViewer.shows(request, items)) {
      // A file the viewer does not page through opens with the system; a
      // browser opens no local file, so there a tap downloads it.
      if (items.where((item) => item.id == request.item).firstOrNull
          case final item?) {
        if (kIsWeb) {
          _onOutcome(
            _actions.save(
              request.messageId,
              [item],
              _files.saves.entries.entryOf(item.kind),
              source: ChatSaveSource.tap,
            ),
          );
        } else {
          unawaited(_files.actions.open(request.messageId, item));
        }
      }
      return;
    }
    // One set of viewer saves per message for the whole open, so the save
    // entry each reports changes only when it changes.
    final saves = <int, ChatViewerSaves>{};
    final source = _chat.source;
    // An edit applied while the viewer is up takes no picture from under it.
    final letFilesGo = _chat.outbox.holdFiles();
    final viewed = _surfaces.openViewer(
      cell,
      request,
      items,
      chat: (stage) => ChatMediaViewerContext.forSource(
        source,
        chatId: _chat.chatId,
        entriesOf: ChatMediaEntries.of,
        history: _$history ??= ScanningChatMediaHistory(
          source: source,
          entriesOf: ChatMediaEntries.of,
        ),
        state: state,
        players: _library.players,
        downloadContext: _kind.downloadContext,
        dateOf: MessageTime.clock,
        // Save, Share and Forward leave the open viewer when protection
        // turns on.
        changes: ListenableBridge(
          _rights.host.capabilities.select((c) => c.protection),
        ),
        visibleBand: stage?.visibleBand,
        flightLink: stage?.flightLink,
        actionsOf: (entry) {
          final viewerSaves = saves[entry.messageId] ??= _files.saves.forViewer(
            entry.messageId,
          );
          return ChatViewerChrome.actionsFor(
            entry.item,
            allowed: _actions.itemActionsOf(entry.messageId, entry.item),
            saveLabel: viewerSaves
                .entryOf(entry.item)
                ?.label
                .text(_feedback.l10n),
            canForward: !_actions
                .protectionOf([entry.messageId])
                .contains(ProtectionFlags.forward),
            canDelete: true,
            canShowInChat: true,
            canReply: true,
            editLabel: _feedback.l10n.actionEdit,
            onEdit: _viewerEditOf(entry.messageId, entry.item),
            onAction: (item, action) =>
                _onViewerAction(viewerSaves, item, action),
          );
        },
      ),
    );
    unawaited(viewed.whenComplete(letFilesGo));
  }

  // A photo or a video opened once has a viewer of its own, that offers nothing
  // to do with it.
  void _openOnce(
    BuildContext cell,
    MediaViewerRequest request,
    MediaItem item,
    ValueGetter<ViewOncePictureRow?>? cellOf,
  ) {
    final asked = sounds.onceOf(item.id);
    if (asked == null) return;
    void refused(ViewOnceRefusal refusal) => sounds.onceRefused(asked, refusal);
    final once = sounds.once;
    if (once == null) return refused(ViewOnceRefusal.unplayable);
    unawaited(
      _surfaces.openOnce(
        cell,
        request,
        asked,
        once: once,
        style: ViewOnceStyle.of(sounds.platform),
        row: cellOf,
        onRefused: refused,
        chat: (stage) => ChatMediaViewerContext.forSource(
          _chat.source,
          chatId: _chat.chatId,
          entriesOf: ChatMediaEntries.of,
          state: state,
          // A photo needs none, and making them reaches for the platform.
          players: asked.kind == ViewOnceKind.video ? _library.players : null,
          downloadContext: _kind.downloadContext,
          visibleBand: stage?.visibleBand,
          flightLink: stage?.flightLink,
        ),
      ),
    );
  }

  // A viewer action on [item] of the viewer's message ([saves]'). What it
  // comes to shows on the viewer while it is up; show in chat and reply have
  // closed it, and land the chat at the message.
  void _onViewerAction(
    ChatViewerSaves saves,
    MediaItem item,
    ChatViewerAction action,
  ) {
    final messageId = saves.messageId;
    _onOutcome(switch (action) {
      ChatViewerAction.save => _actions.saveViewed(saves, item),
      ChatViewerAction.share => _actions.actOn(
        messageId,
        item,
        MediaItemAction.share,
      ),
      ChatViewerAction.forward => _actions.forward([messageId]),
      ChatViewerAction.delete => _actions.deleteViewed(messageId, item),
      ChatViewerAction.showInChat => _actions.showMessage(messageId),
      ChatViewerAction.reply => _replyTo(messageId),
    });
  }

  // Replies from the viewer, with the chat at the message.
  ChatActionOutcome _replyTo(int messageId) {
    _actions.showMessage(messageId);
    return _actions.reply(messageId);
  }

  @override
  void openItemMenu(
    BuildContext cell,
    int messageId,
    MediaHitPart part,
    Rect rect,
  ) => _openItemMenu(cell, messageId, part, rect);

  @override
  void openLinkPreview(
    int messageId,
    LinkPreviewHitPart part,
    LinkPreview page,
  ) => _onOutcome(_actions.openLinkPreview(part.zone, page));
}
