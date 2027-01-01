import 'dart:async';
import 'dart:developer' as dev;
import 'dart:ui' show FlutterView;

import 'package:attach_model/attach_model.dart';
import 'package:bulletins/bulletins.dart' show BulletinSurfaces;
import 'package:chat_capabilities/chat_capabilities.dart'
    show ChatCapabilities, ChatCapabilitiesListenable;
import 'package:chat_outbox/chat_outbox.dart' show OutboxSendPhase;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionController, IChatMessage;
import 'package:chat_scroll_view_example/src/common/model/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/theme/glass_header_metrics.dart';
import 'package:chat_scroll_view_example/src/common/util/mapped_value_listenable.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/chat_facts_state.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/chat_recording.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/closed_chat_rights.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/model/chat_denial_strings.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_open_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_outcomes.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_presence_feed.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_sends.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_bodies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_session_environment.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_commands.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_media.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/address_link_preview_resolver.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/http_open_graph_resolver.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/media_panel_pages.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_drop_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_outgoing_message.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_link_previews.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/chat_media_edit.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart'
    show DeliveryGlyph;
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outbox_notice.dart';
import 'package:chat_scroll_view_example/src/feature/packs/controller/library_actions.dart';
import 'package:content_model/content_model.dart'
    show LinkPreviewResolver, MediaItemId, MediaItemKind, PastedMedia, RichText;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show BuildContext, EdgeInsets, Rect;
import 'package:http/http.dart' as http;
import 'package:message_media/message_media.dart'
    show MediaAudioWords, MessageMediaPolicy, MessageMediaState;
import 'package:mpx_core/mpx_core.dart' show PreparedMedia;
import 'package:mpx_library/mpx_library.dart' show DropRefusal, IntakeFile;
import 'package:mpx_transfer/mpx_transfer.dart' show PublishSource;
import 'package:panel_presentation/panel_presentation.dart'
    show PanelPresentationPolicy;

/// What of an open chat is older than its messages: the composer and its
/// panel, what is attached and recorded, sending, and what tells the user of
/// any of it.
///
/// The page makes it as it is tapped, so the user types, records and sends
/// while the messages are read; the chat's session takes it over with
/// [join], and what was typed and opened goes on.
///
/// | Before the messages are there | |
/// | --- | --- |
/// | a send | is on its way ([OutboxChat.sendText]); its row is in [sent] until the chat has it |
/// | an edit restored from the draft | is saved once they are |
/// | the rights and slow mode | the account's, then the opened chat's |
final class ChatLead implements ComposerMedia {
  /// The lead of the chat [chatId], a chat of [kind] called [title]. What the
  /// user may do there is [rights]' and [facts]'.
  ///
  /// [keepsDraft]: whether the unsent text is kept on the device; it comes with
  /// [readDraft] or [join]. The rest is `ChatSession`'s.
  ChatLead(
    TeardownStack teardowns, {
    required ChatDependencies dependencies,
    required this.chatId,
    required ChatDeliveryKind kind,
    required String title,
    required OutboxChat outbox,
    required ValueListenable<ChatRights> rights,
    required ValueListenable<ChatFactsState> facts,
    required bool keepsDraft,
    required this.surfaces,
    required BulletinSurfaces bulletinSurfaces,
    required ChatSessionEnvironment environment,
    required FlutterView view,
    SoftKeyboardPort softKeyboard = const PlatformSoftKeyboard(),
    PanelPresentationPolicy? presentationPolicy,
    AttachPicker? attachPicker,
  }) : _dependencies = dependencies,
       _kind = kind,
       _outbox = outbox,
       _rights = rights,
       _facts = facts,
       _keepsDraft = keepsDraft {
    final panel = dependencies.composer.panel;
    teardowns.add(() => _$isClosed = true);
    feedback = ChatSession$Feedback(
      teardowns,
      bulletinSurfaces: bulletinSurfaces,
      surfaces: surfaces,
      libraryLimits: panel.packs.library.limits,
    );
    host = teardowns.own(
      ChatCapabilitiesBinding(
        chatId: chatId,
        initial: _resolve(),
        bulletins: bulletinSurfaces,
        strings: () => ChatDenialStrings.of(feedback.l10n),
      ),
      (host) => host.dispose(),
    );
    teardowns.add(() => _followRights(null, null));
    _followRights(rights, facts);
    teardowns.add(outbox.followCapabilities(host.capabilities));
    final library = teardowns.own(
      LibraryActions(
        packs: panel.packs.source,
        library: panel.packs.library,
        shown: panel.packs.libraryShown,
        canPickStickers: () => host.value.sending.stickers.isAllowed,
      ),
      (library) => library.dispose(),
    );
    sends = teardowns.own(
      ChatSends(outbox: outbox, rights: host),
      (sends) => sends.dispose(),
    );
    _commands = _LeadCommands(library: library, sends: sends);
    outcomes = ChatOutcomes(
      feedback: feedback,
      surfaces: surfaces,
      input: () => input,
      library: library,
    );
    _$sent = teardowns.own(ValueNotifier(const []), (sent) => sent.dispose());
    outbox.addNoticeListener(_onNotice);
    teardowns.add(() => outbox.removeNoticeListener(_onNotice));

    final client = teardowns.own(http.Client(), (client) => client.close());
    linkPreviews = kIsWeb
        ? const AddressLinkPreviewResolver()
        : HttpOpenGraphResolver(client: client, chatId: chatId);
    final platformPolicy = MessageMediaPolicy.platform();
    final words = feedback.l10n;
    mediaPolicy = platformPolicy.copyWith(
      rows: platformPolicy.rows.copyWith(
        audio: platformPolicy.rows.audio.copyWith(
          words: MediaAudioWords(
            unknownTitle: words.playerUnknownTitle,
            unknownPerformer: words.playerUnknownPerformer,
          ),
        ),
      ),
    );
    mediaState = teardowns.own(MessageMediaState(), (state) => state.dispose());
    final media = teardowns.own(
      MessageMediaBinding(
        chatId: chatId,
        resolver: linkPreviews,
        downloadContext: kind.downloadContext,
        policy: mediaPolicy,
      ),
      (media) => media.dispose(),
    );

    input = teardowns.own(
      ComposerSession(
        dependencies: dependencies.composer,
        view: view,
        actions: commands,
        surfaces: surfaces,
        onOutcome: outcomes.carryOut,
        keyboard: softKeyboard,
        policy: presentationPolicy,
        chat: ComposerChat(
          id: chatId,
          // The composer's length follows the chat's limits.
          capabilities: host.capabilities,
          feedback: host.feedback,
          panelFeedback: host.panelFeedback,
          accessAction: host.accessAction,
        ),
        // The strip's draft options preview the draft as this chat draws a
        // message it sent, by its media policy.
        linkPreviews: ComposerLinkPreviews(
          resolver: linkPreviews,
          mediaPolicy: mediaPolicy,
          optionsBubble: (context, preview) => surfaces.draftBubble(
            preview,
            bodies: _joined?.bodies() ?? bodies.host,
            sender: dependencies.account.backend.session.user?.name ?? '',
            chatId: chatId,
          ),
        ),
        media: this,
        // A created sticker is on this device alone, so it is offered where
        // the messages are too: not in a chat of a server, whose people
        // would get a sticker they cannot see.
        createsStickers: outbox.takesMedia,
      ),
      (input) => input.dispose(),
    );
    bodies = ChatSession$Bodies(
      teardowns,
      facts: facts,
      kind: kind,
      dependencies: dependencies,
      feedback: feedback,
      stickers: host.capabilities.select((c) => c.sending.stickers),
      media: media,
      held: input.chatPlaybackHeld,
      stages: environment.stages,
      documentStyle: environment.documentStyle,
    );
    final presence = switch (dependencies.account) {
      Account$Synced(:final presence) => presence,
      Account$Unsynced() => null,
    };
    if (presence != null) {
      final feed = teardowns.own(
        ChatPresenceFeed(
          presence: presence,
          chat: chatId,
          text: input.composer.text,
          hasText: () => !input.composer.richText.isEmpty,
          editing: input.editing,
          panel: Listenable.merge([
            input.presentation.state,
            input.shell.selectedPageId,
          ]),
          stickersShown: () =>
              input.presentation.state.value.isVisible &&
              input.shell.selectedPageId.value == MediaPanelPages.stickersId,
        ),
        (feed) => feed.dispose(),
      );
      sends.addSentListener(feed.messageSent);
    }
    attach = teardowns.own(
      ChatAttach(
        dependencies: dependencies.attach,
        composer: input.composer,
        l10n: () => feedback.l10n,
        bulletins: bulletinSurfaces,
        actions: commands,
        underlay: input,
        chatTitle: title,
        capabilities: host.attach,
        picker: attachPicker,
        surfaces: surfaces.attach,
        allowsCover: kind.takesCovers,
        offersViewOnce: kind == ChatDeliveryKind.privateChat,
        media: mediaPolicy,
        chatKey: () => keepsDraft ? '$chatId' : null,
      ),
      (attach) => attach.dispose(),
    );
    final recorder = dependencies.recording;
    if (keepsDraft) input.awaitDraft();
    // After the recording is over, and before the field is.
    teardowns.add(() {
      for (final words in input.takeHeldWords()) {
        recorder.keepClosed(chatId, words);
      }
    });
    recording = switch (recorder) {
      final app when app.kinds.isNotEmpty => teardowns.own<ChatRecording>(
        ChatRecording(
          chatId: chatId,
          app: app,
          outbox: outbox,
          media: dependencies.account.outbox.media,
          offersViewOnce: kind == ChatDeliveryKind.privateChat,
          capabilities: host.capabilities,
          closedRights: _closedRights,
          feedback: host.feedback,
          recordsRound: dependencies.playback.recordingRound,
          notice: feedback.showNotice,
          l10n: () => feedback.l10n,
          onKeepText: input.addSpoken,
          onSendText: _sendSpoken,
          onSpeechSettings: () => unawaited(surfaces.openSpeechSettings(null)),
          onActivity: presence == null
              ? null
              : (activity) => activity == null
                    ? presence.presence.userStopped(chatId)
                    : presence.userActed(chatId, activity),
        ),
        (recording) => recording.dispose(),
      ),
      _ => null,
    };
    bulletinObstruction = teardowns.own(
      input.insets.bottomPadding.map(
        (bottom) => EdgeInsets.only(bottom: bottom),
      ),
      (obstruction) => obstruction.dispose(),
    );
    this.environment = environment;
  }

  /// The chat.
  final ChatId chatId;

  final ChatDependencies _dependencies;
  final ChatDeliveryKind _kind;
  final OutboxChat _outbox;

  /// What the chat shows over its page.
  final ChatSurfaces surfaces;
  final bool _keepsDraft;
  bool _$isClosed = false;

  // --- What the user may do --------------------------------------------------

  ValueListenable<ChatRights>? _rights;
  ValueListenable<ChatFactsState>? _facts;

  /// The chat's capabilities: the one signal the composer, the picker, the
  /// large-emoji gate and the Logs screen read, with the denial feedback that
  /// shows an attempt as a bulletin.
  late final ChatCapabilitiesBinding host;

  ChatCapabilities _resolve() => _resolveOf(_rights!, _facts!);

  ChatCapabilities _resolveOf(
    ValueListenable<ChatRights> rights,
    ValueListenable<ChatFactsState> facts,
  ) => rights.value.resolve(
    DateTime.now(),
    kind: _kind,
    messageLength: _dependencies.messageLengthMax,
    slowMode: facts.value.facts.slowMode,
  );

  ClosedChatRights _closedRights() {
    final (rights, facts) = (_rights!, _facts!);
    return ClosedChatRights(
      last: host.value,
      resolve: () => _resolveOf(rights, facts),
    );
  }

  // A `Listenable.merge` cannot be told that only the slow mode counts.
  Duration? _$slowMode;

  void _onRights() => host.takeRights(_resolve());

  void _onFacts() {
    final slowMode = _facts?.value.facts.slowMode;
    if (slowMode == _$slowMode) return;
    _$slowMode = slowMode;
    _onRights();
  }

  void _followRights(
    ValueListenable<ChatRights>? rights,
    ValueListenable<ChatFactsState>? facts,
  ) {
    _rights?.removeListener(_onRights);
    _facts?.removeListener(_onFacts);
    _rights = rights;
    _facts = facts;
    if (rights == null || facts == null) return;
    rights.addListener(_onRights);
    facts.addListener(_onFacts);
    _$slowMode = facts.value.facts.slowMode;
  }

  // --- The parts --------------------------------------------------------------

  /// The bulletins and notices.
  late final ChatSession$Feedback feedback;

  /// Sending.
  late final ChatSends sends;

  /// What the composer, the panel and the attach sheet do in the chat.
  late final ComposerCommands commands = _commands;

  /// Shows and carries out what a command came to.
  late final ChatOutcomes outcomes;

  /// Looks up link previews, for the composer's strip and for a received
  /// message that came without a page: the page's Open Graph tags, fetched
  /// from here. A browser's page may not fetch another site's, so the web
  /// shows the address alone.
  late final LinkPreviewResolver linkPreviews;

  /// How the chat lays media out.
  late final MessageMediaPolicy mediaPolicy;

  /// What the media of [sent] remember.
  late final MessageMediaState mediaState;

  /// What the bodies of [sent] are drawn with, and the draft's before the
  /// messages are there.
  late final ChatSession$Bodies bodies;

  /// The composer, the panel shell and its presentation.
  late final ComposerSession input;

  /// The attach host: the sheet, the confirm box and the drop zones.
  late final ChatAttach attach;

  /// The voices and round videos recorded here; null on a device that records
  /// nothing.
  late final ChatRecording? recording;

  /// What covers the chat's bottom for a bulletin: the composer, its safe
  /// inset and the keyboard or panel.
  late final MappedValueListenable<double, EdgeInsets> bulletinObstruction;

  /// Takes the window, the theme and the preview the chat is shown in.
  set environment(ChatSessionEnvironment next) {
    bodies.restyle(stages: next.stages, documentStyle: next.documentStyle);
    // A preview is a card below the status bar with nothing to type into:
    // its header is not under the status bar and the viewport keeps no
    // room for a composer.
    final previewing = next.previewing;
    input
      ..updateEnvironment(
        size: next.size,
        safeTop: previewing ? 0 : next.safeTop,
        safeBottom: next.safeBottom,
      )
      ..applyTheme(next.composer);
    input.insets
      ..setHeaderBar(GlassHeaderMetrics.barHeight)
      ..setComposerShown(shown: !previewing);
  }

  // --- What was said ---------------------------------------------------------

  // Sends spoken words as the composer sends what is typed, and leaves what is
  // typed alone. Nothing is cut to fit.
  Future<bool> _sendSpoken(String words) async {
    final text = RichText.plain(words.trim());
    final limit = input.messageLengthLimit;
    if (limit != null && text.plain.runes.length > limit) {
      feedback.showNotice(feedback.l10n.recordSpeechTextTooLong);
      return false;
    }
    final outcome = sends.sendText(ChatBodyMarkdown.send(text));
    unawaited(outcomes.carryOut(outcome));
    return outcome is! ChatActionOutcome$Denied;
  }

  // --- The draft --------------------------------------------------------------

  /// Reads the unsent text of the chat into the composer. One that cannot be
  /// read comes with the chat ([join]); spoken words wait for either.
  Future<void> readDraft() async {
    if (!_keepsDraft) return;
    final store = _dependencies.stores.drafts;
    try {
      final saved = await store.read(chatId);
      if (_$isClosed) return;
      input.takeDrafts(ComposerDrafts(store: store, saved: saved));
    } on Exception catch (error, stackTrace) {
      dev.log(
        'Reading the draft failed',
        name: 'chat_draft',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  // --- What was sent meanwhile -------------------------------------------------

  late final ValueNotifier<List<IChatMessage>> _$sent;

  /// The messages sent before the chat's were there, the newest first, as the
  /// chat will show them. One with a sound is left out: its row needs the
  /// chat's player.
  ValueListenable<List<IChatMessage>> get sent => _$sent;

  static const List<MediaItemKind> _heard = [
    MediaItemKind.voice,
    MediaItemKind.audio,
    MediaItemKind.round,
  ];

  final Set<Object> _$sentIds = {};

  /// Whether anything was sent before the chat's messages were there.
  bool get hasSent => _$sentIds.isNotEmpty;

  // While nobody else shows the chat: the session tells what comes later.
  void _onNotice(OutboxNotice notice) {
    if (_joined != null) return;
    switch (notice) {
      case OutboxNotice$Denied(:final action, :final reason):
        _$told.add(notice);
        host.showDenied(action, reason);
      case OutboxNotice$SendPhase(
        :final message,
        phase: OutboxSendPhase.started,
      ):
        _$told.add(notice);
        surfaces.announce(DeliveryGlyph.sending);
        if (!_$sentIds.add(message.clientMessageId)) return;
        // A place of its own: the chat's rows have none yet.
        final row = _outbox.rowOf(message.withPosition(_$sentIds.length));
        if (row.media.any((item) => _heard.contains(item.kind))) return;
        _$sent.value = [row, ..._$sent.value];
      case OutboxNotice$SendPhase() ||
          OutboxNotice$EditSettled() ||
          OutboxNotice$EditLost():
        break;
    }
  }

  final Set<OutboxNotice> _$told = Set.identity();

  /// What of [missed] was not told yet, for the chat to tell as it shows.
  ChatOpenMissed untold(ChatOpenMissed missed) => ChatOpenMissed(
    notices: [
      for (final notice in missed.notices)
        if (!_$told.contains(notice)) notice,
    ],
    readElsewhere: missed.readElsewhere,
    historyStale: missed.historyStale,
  );

  // --- The messages -----------------------------------------------------------

  late final _LeadCommands _commands;
  _Joined? _joined;

  /// The chat [chat] is there: [actions] edit its messages, [bodies] draw
  /// them, and [selection] is what is selected of them. The answer parts them
  /// again, for a chat that is shown anew.
  VoidCallback join({
    required OpenedChat chat,
    required ChatActions actions,
    required ChatSelectionController selection,
    required MessageBodyContext Function() bodies,
  }) {
    final joined = _joined = _Joined(bodies);
    _followRights(chat.rights, chat.facts);
    _onRights();
    outcomes.selection = selection;
    final leave = input.join(messages: chat.source, selection: selection);
    if (_keepsDraft) {
      input.takeDrafts(
        ComposerDrafts(store: _dependencies.stores.drafts, saved: chat.draft),
      );
    }
    _commands.actions = actions;
    return () {
      if (!identical(_joined, joined)) return;
      _joined = null;
      _commands.actions = null;
      leave();
    };
  }

  /// The media of the message being edited; null before the chat's messages
  /// are there.
  ChatMediaEdit? mediaEdit;

  @override
  bool maySaveText(int id) => mediaEdit?.maySaveText(id) ?? true;

  @override
  Map<MediaItemId, bool> spoilersOf(int id) =>
      mediaEdit?.spoilersOf(id) ?? const {};

  // Where files go through the send box, pasted media opens it.
  @override
  Future<bool?> takePasted(List<PastedMedia> media) =>
      surfaces.overChat((context) async {
        // While a message is edited the media goes into it.
        if (await mediaEdit?.takePasted(context, media) ?? false) return true;
        if (attach.policy.confirmBox == null) return null;
        final files = await attach.filesOfPasted(media);
        if (!context.mounted || files.isEmpty) return files.isNotEmpty;
        unawaited(attach.openBox(context, files));
        return true;
      });

  /// Takes [files] dropped on the chat at [context]: into the message being
  /// edited, or else into the box, [asFiles] as files (null as the user last
  /// sent).
  Future<void> takeDropped(
    BuildContext context,
    List<IntakeFile> files, {
    required bool? asFiles,
  }) async {
    if (await mediaEdit?.take(context, files, asFile: asFiles) ?? false) return;
    if (!context.mounted) return;
    await attach.openBox(context, files, asFiles: asFiles);
  }

  /// Says why what was dropped on the chat gave no file.
  void refuseDropped(DropRefusal reason) => feedback.bulletinSurfaces.show(
    ChatDropBulletins.refused(
      reason,
      ChatDropStrings.of(feedback.l10n),
      isEditing: input.editing.value != null,
    ),
  );
}

/// The chat a lead was joined with.
final class _Joined {
  _Joined(this.bodies);

  /// What its bodies are drawn with, there once the session is whole.
  final MessageBodyContext Function() bodies;
}

/// The composer's commands, whether the chat's messages are there or not: an
/// edit of one waits until they are.
final class _LeadCommands implements ComposerCommands {
  _LeadCommands({required this.library, required ChatSends sends})
    : _sends = sends;

  final ChatSends _sends;
  ChatActions? _actions;
  final List<Completer<ChatActions>> _$waiting = [];

  /// The commands on the messages; null while they are not there.
  set actions(ChatActions? next) {
    _actions = next;
    if (next == null) return;
    final waiting = List.of(_$waiting);
    _$waiting.clear();
    for (final one in waiting) {
      one.complete(next);
    }
  }

  @override
  final LibraryActions library;

  @override
  Future<ChatActionOutcome> sendComposed(ChatOutgoingMessage message) =>
      _sends.sendComposed(message);

  @override
  Future<ChatActionOutcome> sendPlanned(
    List<PlannedSend> sends, {
    required Map<AttachItemId, PreparedMedia> prepared,
    required Map<AttachItemId, PublishSource> sources,
    required List<List<Rect?>> origins,
  }) => _sends.sendPlanned(
    sends,
    prepared: prepared,
    sources: sources,
    origins: origins,
  );

  @override
  ChatActionOutcome sendPasted(List<PastedMedia> media) =>
      _sends.sendPasted(media);

  @override
  Future<ChatActionOutcome> edit(
    int messageId,
    String body, {
    Map<MediaItemId, bool> spoilers = const {},
  }) async {
    final actions = _actions ?? await _wait();
    return actions.edit(messageId, body, spoilers: spoilers);
  }

  Future<ChatActions> _wait() {
    final waiting = Completer<ChatActions>();
    _$waiting.add(waiting);
    return waiting.future;
  }
}
