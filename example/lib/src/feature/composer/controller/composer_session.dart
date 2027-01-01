import 'dart:async';
import 'dart:ui' show FlutterView;

import 'package:attach_sheet/attach_sheet.dart' show AttachLog;
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatDataSource,
        ChatMutation,
        ChatPreImeBackClaim,
        ChatSelectionController,
        RemoveBatchMutation;
import 'package:chat_scroll_view_example/src/common/model/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/chat_moments.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_panel_availability.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_viewport_insets.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_copy.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart'
    show AttachUnderlay;
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_draft_options.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_draft_sync.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_format_offer.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_link_preview.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_commands.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_keyboard_intent_host.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_media.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_panel_field.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/ime_sample_feed.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/mention_suggestions_controller.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/panel_playback_hold.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/panel_texture_warmer.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/pasted_mentions.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/emoji_panel_page.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/media_panel_pages.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_outgoing_message.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_link_previews.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_panel_tokens.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/mention_token.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/spoken_insertion.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_editability.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' hide RichText;
import 'package:glyph_atlas/glyph_atlas.dart';
import 'package:listen/listen.dart' as listen;
import 'package:message_media/message_media.dart' show MessageMediaPolicy;
import 'package:panel_presentation/panel_presentation.dart';
import 'package:panel_shell/panel_shell.dart';

/// The message being edited: what the composer's header names.
@immutable
final class ChatEditTarget {
  /// Edit of message [id], whose text reads [preview]; [caption] when the
  /// text is a media message's caption.
  const ChatEditTarget({
    required this.id,
    required this.preview,
    this.caption = false,
    this.item,
  });

  /// The message id.
  final int id;

  /// The message text, for the header.
  final String preview;

  /// Whether the text is a media message's caption, which may be cleared:
  /// an empty edit is saved. Text alone keeps some text.
  final bool caption;

  /// The album item the edit was opened on, whose media may be changed; null
  /// for the message's one, or its first.
  final MediaItemId? item;

  /// Whether [text] may be saved as the edit: any text, or none for a
  /// caption.
  bool accepts(String text) => caption || text.trim().isNotEmpty;

  @override
  bool operator ==(Object other) =>
      other is ChatEditTarget &&
      other.id == id &&
      other.preview == preview &&
      other.caption == caption &&
      other.item == item;

  @override
  int get hashCode => Object.hash(id, preview, caption, item);
}

/// The per-chat controller set: everything one chat screen creates, wires to
/// the app's [ComposerDependencies] and disposes with the screen.
///
/// | Created here | Role |
/// | --- | --- |
/// | [composer] | the input: text, focus, extent, soft-keyboard option |
/// | [shell] | the panel's pages, search and events (one emoji page, with the animated emoji pack after its categories) |
/// | [presentation] | where the panel appears and how much space it takes |
/// | the three strategies | keyboard replacement, anchored popup, docked |
/// | [insets] | the aggregation into what the viewport reserves |
///
/// The creator disposes: [dispose] frees all of the above in the reverse of
/// the order they were made, and leaves [ComposerDependencies] as it found it. The
/// shell disposes the page controllers it holds, among them the glyph atlas
/// host of the emoji page.
///
/// What the set decides, in one place each:
///
/// - **Insert and record.** A picked emoji, unicode or animated, becomes an
///   inline content reference in the composer and one `RecentsStore.record`;
///   a picked sticker is sent and put first in the content library's recent
///   stickers, a picked GIF sent and saved (ADR 044); backspace edits the
///   composer; clearing recents asks first. What a pack sheet picks comes
///   back through [pickContent], and what its preview copies through
///   [copyContent].
/// - **Pasted media.** An image or file pasted into the composer, or an
///   image a keyboard inserts, is asked about and sent, and no text goes in;
///   when it is not sent, the text that came with it does.
/// - **Menu actions.** A right-click menu of the recents asks for a copy
///   (the emoji's text goes to the clipboard) and for one emoji to be
///   forgotten (`RecentsStore.remove`); its third item is the clear above.
/// - **Holds.** A menu or variant picker the panel opens stands outside the
///   panel, so the pointer moving onto it would read as leaving a popup. The
///   shell counts the holds its pages take; while any is up the set holds
///   the presentation's auto-hide with one hold of its own.
/// - **Send and edit.** A send downgrades the mentions the host did not
///   resolve, detects URLs, names and tags, and encodes ([submit]); an edit
///   loads with the detected entities stripped ([beginEdit]); a text over
///   [messageLengthLimit] is refused, never cut. An edit whose message is
///   deleted ends, its text with it ([ComposerChat.messages]); one that
///   changed nothing ends without a save.
/// - **Drafts.** The set is made with the chat's unsent text in it
///   ([ComposerChat.drafts]), edit mode included, and keeps it saved while
///   the user types. An edit stands over the text typed before it, which
///   comes back however the edit ends.
/// - **Soft keyboard.** While a keyboard-replacement panel is on screen the
///   composer declares no soft keyboard; every other time it does. A raised
///   keyboard is asked to lower when the panel takes its place, and is asked
///   for again only when the panel leaves for it ([handOffToKeyboard]): a
///   panel closed with back leaves focus in the field and the keyboard down.
/// - **Paced mount.** A panel that grows into a free slot mounts its page over
///   three frames (grid, search field, strip); one that replaces the keyboard
///   mounts at once.
/// - **Playback.** Nothing plays while the panel moves in or out, and the
///   chat's animations hold while a popup panel is over it
///   ([chatPlaybackHeld]); see `PanelPlaybackHold`.
/// - **Back.** While the panel is on screen the set holds a pre-IME back claim
///   so back closes search, then the panel.
final class ComposerSession implements AttachUnderlay {
  /// Creates the set for one chat screen by what [chat] is known by. Its
  /// messages and its draft may come later ([join], [takeDrafts]).
  ///
  /// [view] is the screen's view (the atlas bakes on its frames), [keyboard]
  /// the soft keyboard's readings and commands. What it sends, edits and
  /// changes goes through [actions], each outcome to [onOutcome], and what
  /// it asks first through [surfaces]. [policy] defaults to the one of the
  /// platform. The message length is [messageLengthLimit] where given, else
  /// that of the chat's capabilities. A link in the text is previewed as
  /// [linkPreviews] say. [media] is the media half of an edit, and takes what
  /// is pasted; null edits text alone. With [createsStickers] the stickers
  /// page has the button that makes one.
  factory ComposerSession({
    required ComposerDependencies dependencies,
    required FlutterView view,
    required ComposerChat chat,
    required ComposerCommands actions,
    required ChatSurfaces surfaces,
    required Future<void> Function(ChatActionOutcome outcome) onOutcome,
    SoftKeyboardPort keyboard = const PlatformSoftKeyboard(),
    PanelPresentationPolicy? policy,
    int? messageLengthLimit,
    ComposerLinkPreviews linkPreviews = const ComposerLinkPreviews(),
    ComposerMedia? media,
    bool createsStickers = false,
  }) {
    final panel = dependencies.panel;
    final PanelContent(:emoji, media: panelMedia) = panel;
    // What has been made so far, to free in reverse if a later step throws
    // (a constructor assertion, a keyboard that cannot be read): a half-built
    // set has no handle for anyone to dispose.
    final teardowns = TeardownStack();
    try {
      late final ComposerSession set;
      final ime = teardowns.own(ImeInput(), (ime) => ime.dispose());
      final window = teardowns.own(
        ValueNotifier<PanelWindow>(const PanelWindow(width: 0, height: 0)),
        (window) => window.dispose(),
      );
      final text = teardowns.own(
        ComposerTextController(
          inlineContentBuilder: ContentViewSpans.builder(scope: emoji.assets),
        ),
        (text) => text.dispose(),
      );
      final composer = teardowns.own(
        ComposerController(
          text: text,
          clipboard: dependencies.clipboard,
          onPastedMedia: (media) => set._onPastedMedia(media),
          queryKinds: MentionToken.queriesOf(dependencies.mentions.kinds),
          onPaste: (paste) => set._onPaste(paste),
          capabilityFeedback: chat.feedback,
          chatId: chat.id,
        ),
        (composer) => composer.dispose(),
      );
      final keyboardStrategy = teardowns.own(
        KeyboardReplacementStrategy(
          ime: ime,
          heights: panel.keyboardHeights,
          window: window,
        ),
        (strategy) => strategy.dispose(),
      );
      final popup = teardowns.own(
        AnchoredPopupStrategy(
          style: ComposerPanelTokens.popup,
          composerFocus: composer.focusNode,
        ),
        (strategy) => strategy.dispose(),
      );
      final docked = teardowns.own(
        DockedStrategy(
          style: ComposerPanelTokens.dock,
          composerFocus: composer.focusNode,
        ),
        (strategy) => strategy.dispose(),
      );
      final frames = teardowns.own(
        SchedulerBakeFrameSource(view: view),
        (frames) => frames.dispose(),
      );
      final shell = teardowns.own(
        PanelShellController(
          pages: [
            EmojiPanelPage.of(
              content: emoji,
              frames: frames,
              // The panel that grows into a free slot mounts while nothing
              // else moves; the one that replaces the keyboard is on screen
              // already.
              deferChrome: () =>
                  set.presentation.state.value.kind is KeyboardReplacement &&
                  !keyboardStrategy.keyboardIsUp,
            ),
            // Type tabs in the order of the panel: emoji, GIFs, stickers.
            MediaPanelPages.gif(content: panelMedia),
            MediaPanelPages.stickers(
              content: panelMedia,
              createLabel: createsStickers
                  ? () => surfaces.l10n.editorCreateSticker
                  : null,
            ),
          ],
          preferences: emoji.preferences,
        ),
        (shell) => shell.dispose(),
      );
      // The sticker and GIF pages take the chat's denied form.
      if (chat.capabilities case final capabilities?) {
        teardowns.own(
          ChatPanelAvailability(
            shell: shell,
            capabilities: capabilities,
            feedback: chat.panelFeedback ?? chat.feedback,
            chatId: chat.id,
            stickersPageId: MediaPanelPages.stickersId,
            gifPageId: MediaPanelPages.gifId,
          ),
          (availability) => availability.dispose(),
        );
      }
      // The texture pool creates nothing while the panel's page moves, and
      // is warmed for the page that plays when it opens (ADR 043, "Pool").
      teardowns.add(emoji.scrolling.followPanel(shell));
      if (emoji.assets.textures case final pool?) {
        teardowns.own(
          PanelTextureWarmer(
            shell: shell,
            pool: pool,
            devicePixelRatio: view.devicePixelRatio,
          ),
          (warmer) => warmer.dispose(),
        );
      }
      final presentation = teardowns.own(
        PanelPresentationController(
          shell: shell,
          policy: policy,
          strategies: [keyboardStrategy, popup, docked],
          window: window.value,
          preferences: emoji.preferences,
          dockWidths: panel.dockWidths,
        ),
        (presentation) => presentation.dispose(),
      );
      teardowns.add(panelMedia.trace.followPanel(presentation.state));
      final playbackHold = teardowns.own(
        PanelPlaybackHold(
          presentation: presentation.state,
          clock: emoji.assets.clock,
          keyboardIsUp: () => keyboardStrategy.keyboardIsUp,
        ),
        (hold) => hold.dispose(),
      );
      final insets = teardowns.own(
        ChatViewportInsets(
          composerExtent: composer.extent,
          occupancy: presentation.occupancy,
        ),
        (insets) => insets.dispose(),
      );
      return set = ComposerSession._(
        teardowns: teardowns,
        dependencies: dependencies,
        keyboardPort: keyboard,
        chat: chat,
        actions: actions,
        surfaces: surfaces,
        onOutcome: onOutcome,
        messageLengthLimit: messageLengthLimit,
        linkPreviews: linkPreviews,
        media: media,
        ime: ime,
        window: window,
        text: text,
        composer: composer,
        keyboardStrategy: keyboardStrategy,
        popup: popup,
        docked: docked,
        shell: shell,
        presentation: presentation,
        playbackHold: playbackHold,
        insets: insets,
      );
    } on Object {
      teardowns.dispose();
      rethrow;
    }
  }

  ComposerSession._({
    required TeardownStack teardowns,
    required ComposerDependencies dependencies,
    required SoftKeyboardPort keyboardPort,
    required ComposerChat chat,
    required ComposerCommands actions,
    required ChatSurfaces surfaces,
    required Future<void> Function(ChatActionOutcome outcome) onOutcome,
    required int? messageLengthLimit,
    required ComposerLinkPreviews linkPreviews,
    required ComposerMedia? media,
    required this.ime,
    required ValueNotifier<PanelWindow> window,
    required ComposerTextController text,
    required this.composer,
    required this.keyboardStrategy,
    required this.popup,
    required this.docked,
    required this.shell,
    required this.presentation,
    required PanelPlaybackHold playbackHold,
    required this.insets,
  }) : _teardowns = teardowns,
       _dependencies = dependencies,
       _chat = chat,
       _selection = chat.selection,
       _actions = actions,
       _messageLengthLimit = messageLengthLimit,
       _playbackHold = playbackHold,
       _keyboardPort = keyboardPort,
       _surfaces = surfaces,
       _onOutcome = onOutcome,
       _media = media,
       onLinkPreviewOpen = linkPreviews.onOpen,
       _window = window,
       _text = text,
       linkPreview = ChatLinkPreview(
         text: text,
         resolver: linkPreviews.resolver,
         policy:
             linkPreviews.dismissal ??
             LinkPreviewDismissalPolicy.forPlatform(
               defaultTargetPlatform,
               isWeb: kIsWeb,
             ),
         correlation: () => ChatCorrelation(chatId: chat.id),
         capabilities: chat.capabilities,
       ),
       suggestions = MentionSuggestionsController(
         chat: chat.id,
         directory: dependencies.mentions,
         query: composer.query,
         reachable: dependencies.reachable,
       ),
       _pastedMentions = PastedMentions(
         chat: chat.id,
         directory: dependencies.mentions,
         trust: composer.trustMention,
         reachable: dependencies.reachable,
       ) {
    teardowns
      ..add(linkPreview.dispose)
      ..add(suggestions.dispose)
      ..add(_pastedMentions.dispose)
      ..add(_formatOffer.dispose)
      ..add(_busy.dispose)
      ..add(_editing.dispose)
      ..add(() => _offerTimer?.cancel());
    draftOptions = teardowns.own(
      ChatDraftOptions(
        linkPreview: linkPreview,
        composer: composer,
        mediaPolicy: linkPreviews.mediaPolicy ?? MessageMediaPolicy.platform(),
        bubbleBuilder: linkPreviews.optionsBubble,
        policy: linkPreviews.optionsPolicy,
        correlation: () => ChatCorrelation(chatId: chat.id),
        clock: linkPreviews.optionsClock,
      ),
      (options) => options.dispose(),
    );
    // A surface over the composer (the draft options) states a keyboard
    // intent through the composer; the slot carries it out.
    teardowns.own(
      ComposerKeyboardIntentHost(
        composer: composer,
        keyboard: keyboardStrategy,
        hideKeyboard: _hideKeyboard,
      ),
      (host) => host.dispose(),
    );
    _dock = teardowns.own(
      KeyboardPanelDock(
        presentation: presentation,
        keyboard: keyboardStrategy,
        field: ComposerPanelField(composer),
        hideKeyboard: _hideKeyboard,
      ),
      (dock) => dock.dispose(),
    );
    // A screen opened with the keyboard already up has no stream event yet.
    _imeFeed = teardowns.own(
      ImeSampleFeed(keyboard: keyboardPort, ime: ime),
      (feed) => feed.dispose(),
    );
    teardowns.own(
      shell.events.listen(_onPanelEvent),
      (events) => unawaited(events.cancel()),
    );

    teardowns.add(() {
      shell.autoHideHolds.removeListener(_onPanelHolds);
      _autoHideHold?.release();
      _autoHideHold = null;
    });
    shell.autoHideHolds.addListener(_onPanelHolds);
    _onPanelHolds();
    teardowns.add(() => shell.search.removeListener(_onSearchState));
    shell.search.addListener(_onSearchState);
    teardowns.add(() {
      presentation.state.removeListener(_onPresentationState);
      _backClaim?.pop();
      _backClaim = null;
    });
    presentation.state.addListener(_onPresentationState);
    _onPresentationState();
    teardowns.add(() => composer.text.removeListener(_onComposerText));
    composer.text.addListener(_onComposerText);
    // Before the draft, whose edit may be of a message with a caption.
    teardowns.add(() => _followMessages(null));
    _followMessages(chat.messages);
    teardowns.add(() => _draftSync?.dispose());
    if (chat.drafts case final drafts?) takeDrafts(drafts);
    // While the panel stands in the keyboard's place the composer keeps its
    // focus with no keyboard: a surface opened over the panel (a pack sheet,
    // a dialog from it) leaves that focus to the panel, which gives the
    // keyboard back by its own hand-off.
    teardowns.own(
      SurfaceKeyboard.holdFocus(
        () => !_disposed && panelReplacesKeyboard && composer.hasFocus,
      ),
      (hold) => hold.release(),
    );
  }

  /// All of the above and what the set made around it, freed in the reverse
  /// of the order it was made.
  final TeardownStack _teardowns;
  final ComposerDependencies _dependencies;
  final ComposerChat _chat;
  // The chat's messages and selection, which may come after the set ([join]).
  ChatDataSource? _messages;
  ChatSelectionController? _selection;
  // The chat's commands: what the composer and its panel send, edit and
  // change in the user's lists goes through them.
  final ComposerCommands _actions;

  PanelContent get _panel => _dependencies.panel;

  /// What the composer's suggestion panels offer in this chat.
  final MentionSuggestionsController suggestions;

  final PastedMentions _pastedMentions;

  /// The most code points of plain text a message may have now, or null for
  /// no limit: the one the set was made with, else the [capabilities]'
  /// `limits.messageLength`, read live. Unit and rules: see
  /// `AppConfig.messageLengthMax`.
  int? get messageLengthLimit =>
      _messageLengthLimit ?? capabilities?.value.limits.messageLength;
  final int? _messageLengthLimit;

  /// The limit the composer's spec names (`ComposerSpec.messageLengthLimit`):
  /// the one the set was made with. Null with capabilities lets the composer
  /// follow their `limits` live.
  int? get specMessageLengthLimit => _messageLengthLimit;

  /// The chat's capabilities, which the composer view is given; null for a
  /// composer that allows everything.
  listen.ValueListenable<ChatCapabilities>? get capabilities =>
      _chat.capabilities;

  /// The action on the composer's default write-access panels.
  ComposerPanelActionResolver? get accessAction => _chat.accessAction;

  /// The single port the soft keyboard's readings enter the presentation by.
  final ImeInput ime;

  /// The input.
  final ComposerController composer;

  /// The link the composer's header offers a preview of, read from the typed
  /// text.
  final ChatLinkPreview linkPreview;

  /// The host's answer to a tap on the link preview strip, with the strip's
  /// global rect, in place of the [draftOptions]; null opens them.
  final ComposerLinkPreviewOpen? onLinkPreviewOpen;

  /// The draft options the link preview strip opens: their edits go into
  /// the draft through [linkPreview], and the keyboard intent they state is
  /// carried out by the keyboard slot.
  late final ChatDraftOptions draftOptions;

  /// The keyboard-replacement strategy (mobile).
  final KeyboardReplacementStrategy keyboardStrategy;

  /// The anchored-popup strategy (desktop and web).
  final AnchoredPopupStrategy popup;

  /// The docked strategy (desktop and web, wide windows).
  final DockedStrategy docked;

  /// The panel's pages, search and events.
  final PanelShellController shell;

  /// Where the panel appears.
  final PanelPresentationController presentation;

  /// What the viewport reserves for the composer and the panel.
  final ChatViewportInsets insets;

  final PanelPlaybackHold _playbackHold;

  /// Whether the chat's playback is held because a popup panel or a pack
  /// sheet is over it; the chat's embeds follow it (`MessageBodyContext.held`).
  ValueListenable<bool> get chatPlaybackHeld => _playbackHold.chatHeld;

  /// Holds the chat's playback until the claim is released: the host claims
  /// it for a pack sheet over the chat, which plays its own stickers on the
  /// same clock (see `PanelPlaybackHold.holdChat`).
  @override
  ChatPlaybackClaim holdChatPlayback() => _playbackHold.holdChat();

  final SoftKeyboardPort _keyboardPort;
  // Where the user is asked before something is cleared or pasted media sent.
  final ChatSurfaces _surfaces;
  // Carries an outcome out; its future completes when what it opened (a pack
  // sheet, a question) has closed.
  final Future<void> Function(ChatActionOutcome outcome) _onOutcome;
  // What an edit changes of the message's media; null for text alone.
  final ComposerMedia? _media;
  // What the field held when the edit began.
  ComposerDraft? _beneath;
  final ValueNotifier<PanelWindow> _window;
  final ComposerTextController _text;

  final ValueNotifier<ChatEditTarget?> _editing =
      ValueNotifier<ChatEditTarget?>(null);
  final ValueNotifier<bool> _busy = ValueNotifier<bool>(false);
  final ValueNotifier<ChatFormatOffer?> _formatOffer =
      ValueNotifier<ChatFormatOffer?>(null);

  // Reads too the end of the keyboard's motion, which can come with no height of its
  // own: without it, the last reading stays "animating" and the slot never
  // sees the keyboard at rest, so it neither confirms a hand-off nor
  // remembers the height a cold open needs.
  late final ImeSampleFeed _imeFeed;
  late final KeyboardPanelDock _dock;
  Timer? _offerTimer;
  ChatDraftSync? _draftSync;

  // Whether the panel is on screen, as the last presentation state said: it
  // is while the set holds its back claim, which back then takes first. The
  // two never differ, so the claim is the state.
  ChatPreImeBackClaim? _backClaim;

  // The modes below are independent of it and of each other. The hold is up
  // while a page of the panel holds; search may want the focus of a panel in
  // any phase; a surface over the chat owns the keyboard with the panel in
  // its place or away.
  PanelAutoHideHold? _autoHideHold;
  var _searchWantedFocus = false;
  var _surfaceOwnsKeyboard = false;
  var _disposed = false;

  // --- State ----------------------------------------------------------------

  /// The message being edited, or null.
  ValueListenable<ChatEditTarget?> get editing => _editing;

  /// Whether a send or an edit is in flight.
  ValueListenable<bool> get busy => _busy;

  /// Whether the panel is on its way to giving its slot to the keyboard while
  /// it is still on screen: search shrinks back first. The user's choice is
  /// made, so the toggle already reads as a panel that is leaving.
  ValueListenable<bool> get leavingForKeyboard => _dock.leavingForKeyboard;

  /// Whether the panel is on screen or on its way there (not on its way out).
  bool get isPanelOpening => switch (presentation.state.value) {
    PanelVisibility$Showing() || PanelVisibility$Shown() => true,
    PanelVisibility$Hiding() || PanelVisibility$Hidden() => false,
  };

  /// Whether the panel is on screen in any phase.
  bool get isPanelVisible => presentation.state.value.isVisible;

  /// Whether the panel stands in for the soft keyboard (the mobile kind) and
  /// is not on its way out, hiding or [leavingForKeyboard]: the composer's
  /// toggle then shows the keyboard's glyph, because pressing it gives the
  /// keyboard back.
  bool get panelReplacesKeyboard => _dock.panelReplacesKeyboard;

  /// Whether the panel is docked and not on its way out: the composer's
  /// toggle then draws in its active state.
  bool get isPanelDocked =>
      isPanelOpening && presentation.state.value.kind is Docked;

  /// Whether the panel takes the soft keyboard's place in the window the set
  /// was last told of ([updateEnvironment]): always on a phone, never on a
  /// desktop, and in a browser only in a handheld window, so a resize across
  /// that line moves it.
  bool get panelInKeyboardPlace =>
      presentation.policy.defaultKind(window: presentation.window.value)
          is KeyboardReplacement;

  /// Whether the panel is a popup or a dock beside the composer, as opposed
  /// to a panel that replaces the soft keyboard.
  bool get hasPopup => !panelInKeyboardPlace;

  /// Where the composer puts the panel's toggle: at the start edge where the
  /// panel replaces the keyboard, and at the end edge where a popup anchors
  /// to the composer's end edge, so the toggle sits under it and the pointer
  /// crosses from one to the other.
  ActionPlacement get panelPlacement =>
      hasPopup ? ActionPlacement.trailing : ActionPlacement.leading;

  /// Wraps the composer's panel toggle so a mouse hovering it opens the
  /// popup, and so a press on it is not an outside press of that popup. Where
  /// the panel replaces the keyboard there is no popup, and the toggle stays
  /// as it is.
  Widget wrapPanelToggle(BuildContext context, Widget toggle) => hasPopup
      ? AnchoredPopupToggleRegion(
          strategy: popup,
          controller: presentation,
          child: toggle,
        )
      : toggle;

  /// Marks the composer as a place where a press does not dismiss the popup:
  /// the user clicking back into it to keep typing is not leaving it.
  Widget keepPopupOpenOver(Widget composer) => hasPopup
      ? AnchoredPopupExemptRegion(strategy: popup, child: composer)
      : composer;

  /// The icon of the page the panel is showing, for the composer's toggle.
  ChromeIconId get pageIcon => shell.selectedPage.tab.icon;

  /// The part of the bottom safe area the keyboard presentation's occupancy
  /// has not covered yet: the composer's bottom pad. Where the panel does not
  /// take the keyboard's place ([panelInKeyboardPlace]) the composer keeps
  /// its default pad.
  ValueListenable<double>? get composerSafeInset =>
      panelInKeyboardPlace ? keyboardStrategy.composerSafeInset : null;

  // --- Environment ----------------------------------------------------------

  /// Tells the set what the view looks like now: the window, the safe top and
  /// the bottom safe area. Called whenever they may have changed.
  void updateEnvironment({
    required Size size,
    required double safeTop,
    required double safeBottom,
  }) {
    if (_disposed) return;
    insets
      ..setSafeTop(safeTop)
      ..setSafeBottom(safeBottom);
    final window = PanelWindow(width: size.width, height: size.height);
    if (_window.value != window) {
      _window.value = window;
      presentation.updateWindow(window);
    }
    _imeFeed.safeBottom = safeBottom;
  }

  /// Tells the popup where the composer is, in the coordinates of the box the
  /// presentation view fills.
  void anchorTo(Rect composerRect) {
    if (_disposed) return;
    presentation.anchor(composerRect);
  }

  /// Applies the chrome theme to the text the composer shows.
  void applyTheme(ComposerTokens tokens) {
    if (_disposed) return;
    _text.entityStyles = ComposerEntityStyles.fromTokens(tokens);
  }

  // --- Composer -------------------------------------------------------------

  /// Loads the message [id] with the markdown body [body] into the composer
  /// for editing.
  ///
  /// What detection made (a link to its own URL, a username, a hashtag) loads
  /// as the text it was typed as; saving detects it again.
  ///
  /// The composer takes focus with the caret at the end of the text, and on a
  /// touch platform the soft keyboard rises (see [_raiseKeyboardForEdit]).
  /// Only a user's own edit does this: a draft that restores into edit mode
  /// ([ComposerChat.drafts]) leaves focus and the keyboard as they are.
  ///
  /// Does nothing for a body that is a sticker or a GIF
  /// ([MessageEditability]): this is the one door every way into edit mode
  /// goes through, so the rule holds for a door added later too.
  ///
  /// [item] is the album item the user opened the edit on. The text in the
  /// field is kept beneath the edit, and comes back when it ends.
  void beginEdit(
    int id,
    String body, {
    bool caption = false,
    MediaItemId? item,
  }) {
    if (_disposed ||
        !MessageEditability.canEditBody(body, describe: _panel.describe)) {
      return;
    }
    if (_editing.value == null) {
      _beneath = _fieldDraft();
      linkPreview.sent();
    }
    final text = ChatBodyMarkdown.decodeForEdit(body);
    composer.restore(
      text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _editing.value = ChatEditTarget(
      id: id,
      preview: text.plain,
      caption: caption,
      item: item,
    );
    composer.requestFocus();
    _raiseKeyboardForEdit();
  }

  // Focus alone is not the keyboard. A composer that took focus when the chat
  // opened, or while a panel held the keyboard's place, attached with no
  // keyboard type and stays that way until the keyboard is asked for; so an
  // edit asks: the keyboard opens with the field's text input mode, and the
  // desktop field takes its inner focus.
  //
  // The ask waits for the frame that follows. An edit begun from the selection
  // bar clears the selection in the same breath, and the composer is not in
  // the tree until that frame builds it: a request made now would reach a
  // field that is not there and be lost.
  //
  // A panel that replaces the keyboard gives the slot back to it (the hand-off
  // a tap on the field makes), where a bare request would show nothing while
  // the keyboard is suppressed for the panel.
  void _raiseKeyboardForEdit() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed) return;
      if (panelReplacesKeyboard) {
        handOffToKeyboard();
      } else {
        composer.requestKeyboard();
      }
    });
  }

  /// The chat's messages are there, for a set made before them
  /// ([ComposerChat]): an edit follows [messages], and back clears
  /// [selection] first. The answer parts them again.
  VoidCallback join({
    required ChatDataSource messages,
    required ChatSelectionController selection,
  }) {
    _followMessages(messages);
    _selection = selection;
    // A draft that was an edit came back before its message was known.
    if (_editing.value case final target?) {
      _editing.value = ChatEditTarget(
        id: target.id,
        preview: target.preview,
        caption: _editsCaption(target.id),
        item: target.item,
      );
    }
    return () {
      if (!identical(_messages, messages)) return;
      _followMessages(null);
      _selection = null;
    };
  }

  void _followMessages(ChatDataSource? messages) {
    _messages?.removeMutationListener(_onMessages);
    _messages = messages;
    messages?.addMutationListener(_onMessages);
  }

  bool _editsCaption(int id) => switch (_messages?.getMessage(id)) {
    final message? => MessageEditability.editsCaption(message),
    null => false,
  };

  bool _awaitsDraft = false;
  final List<String> _heldWords = [];

  /// The chat's draft is on its way ([takeDrafts]): spoken words wait for it,
  /// since a draft goes only into an empty field.
  void awaitDraft() {
    if (!keepsDraft) _awaitsDraft = true;
  }

  /// The spoken words that wait for the draft, which are the caller's from now
  /// on.
  List<String> takeHeldWords() {
    final words = [..._heldWords];
    _heldWords.clear();
    return words;
  }

  /// Whether the chat's draft is in the field and kept from there.
  bool get keepsDraft => _draftSync != null;

  /// Puts the saved draft back in the composer (a draft that was an edit, into
  /// edit mode for the same message) and keeps the chat's record from here on:
  /// every change is saved after a pause (see [ChatDraftSync]), a send clears
  /// the record, and [dispose] saves what is pending.
  ///
  /// What was typed before the record was read stays, and is the draft. Once:
  /// a record given later is not taken. Spoken words that came before it go
  /// behind it.
  void takeDrafts(ComposerDrafts drafts) {
    if (_disposed || keepsDraft) return;
    if (drafts.saved case final saved?
        when composer.richText.isEmpty && _editing.value == null) {
      _restoreDraft(saved);
    }
    _draftSync = ChatDraftSync(
      store: drafts.store,
      chatId: _chat.id,
      composer: composer,
      editing: _editing,
      editOf: () => switch (_editing.value) {
        final target? => (id: target.id, item: target.item, beneath: _beneath),
        null => null,
      },
      linkPreview: linkPreview,
      saved: drafts.saved,
    );
    _awaitsDraft = false;
    takeHeldWords().forEach(addSpoken);
  }

  // The message being edited was deleted (by the user, or by a change that
  // arrived): the edit ends as [cancelEdit] ends it.
  void _onMessages(ChatMutation mutation) {
    if (mutation case RemoveBatchMutation(
      :final ids,
    ) when ids.contains(_editing.value?.id)) {
      cancelEdit();
    }
  }

  /// Writes the draft now, for the moments the user may not return from (the
  /// app hiding).
  void flushDraft() => _draftSync?.flush();

  void _restoreDraft(ComposerDraft draft) {
    final text = ChatBodyMarkdown.decodeDraft(draft.markdown);
    composer.restore(
      text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    if (draft.editing case final id?) {
      _beneath = draft.beneath;
      _editing.value = ChatEditTarget(
        id: id,
        preview: text.plain,
        caption: _editsCaption(id),
        item: draft.editingItem,
      );
    }
    // After the text: its arrival is an edit the dismissal would read.
    if (!draft.linkPreview.isEmpty) linkPreview.restore(draft.linkPreview);
  }

  // The new message in the field, or null when it is empty.
  ComposerDraft? _fieldDraft() => switch (composer.richText) {
    final text when text.isEmpty => null,
    final text => ComposerDraft(
      markdown: ChatBodyMarkdown.encodeDraft(text),
      linkPreview: linkPreview.draft,
    ),
  };

  /// Leaves edit mode: the text typed before the edit comes back, or the
  /// composer is emptied.
  void cancelEdit() {
    if (_disposed || _editing.value == null) return;
    _leaveEdit();
  }

  void _leaveEdit() {
    final beneath = _beneath;
    _beneath = null;
    _editing.value = null;
    linkPreview.sent();
    composer.clear();
    if (beneath != null) _restoreDraft(beneath);
  }

  /// Ends the edit of message [id], which was saved with its text by other
  /// means than [submit] (new media, or a new message): as [submit] ends it.
  /// Nothing when another edit, or none, is under way.
  void endEdit(int id) {
    if (_disposed || _editing.value?.id != id) return;
    _draftSync?.discard();
    _leaveEdit();
  }

  /// Puts [text], changed on a surface over the chat, back into the edit of
  /// message [id]; nothing when that edit has ended meanwhile.
  void returnEditText(int id, RichText text) {
    if (_disposed || _editing.value?.id != id) return;
    if (text != composer.richText) composer.restore(text);
  }

  // Whether [body] is what the message has already, as the composer would
  // save it.
  bool _isUnchanged(int id, String body) =>
      switch (_messages?.getMessage(id)?.text) {
        final text? =>
          body == ChatBodyMarkdown.send(ChatBodyMarkdown.decodeForEdit(text)),
        null => false,
      };

  /// Sends what the composer holds, or saves the edit; keeps the text when
  /// that fails, or when the edit may not be saved any more. An edit that
  /// changed nothing just ends. Does nothing for a blank composer (but for an
  /// edit of a caption, which may be cleared: [ChatEditTarget.accepts]), one
  /// over the [messageLengthLimit] (nothing is cut to fit) or while a send is
  /// in flight.
  ///
  /// The body is the composer's text with the mentions the host did not
  /// resolve downgraded to usernames, then detected and encoded
  /// ([ChatBodyMarkdown.send]).
  Future<void> submit() async {
    if (_disposed || _busy.value) return;
    final rich = composer.sendableText;
    final target = _editing.value;
    final accepted = switch (target) {
      final target? => target.accepts(rich.plain),
      null => rich.plain.trim().isNotEmpty,
    };
    if (!accepted) return;
    final limit = messageLengthLimit;
    if (limit != null && composer.length > limit) return;
    final body = ChatBodyMarkdown.send(rich);
    final spoilers = switch (target) {
      final target? => _media?.spoilersOf(target.id) ?? const {},
      null => const <MediaItemId, bool>{},
    };
    if (target != null) {
      if (spoilers.isEmpty && _isUnchanged(target.id, body)) {
        return endEdit(target.id);
      }
      if (!(_media?.maySaveText(target.id) ?? true)) return;
    }
    _busy.value = true;
    try {
      final outcome = await switch (target) {
        final target? => _actions.edit(target.id, body, spoilers: spoilers),
        null => _actions.sendComposed(
          ChatOutgoingMessage(
            body: body,
            linkPreview: linkPreview.outgoing,
            invertMedia: linkPreview.invertMedia,
          ),
        ),
      };
      if (_disposed) return;
      unawaited(_onOutcome(outcome));
      if (outcome case ChatActionOutcome$Denied()) return;
      if (target != null) return endEdit(target.id);
      // The draft is a message now: drop its record before the emptied
      // composer would be written as one.
      _draftSync?.discard();
      linkPreview.sent();
      composer.clear();
    } finally {
      if (!_disposed) _busy.value = false;
    }
  }

  /// Puts spoken [words] into the field, at the caret or behind what is
  /// selected: nothing the user wrote is taken away. The field takes them also
  /// while it takes no typing. While the draft is on its way they wait for it
  /// ([awaitDraft]).
  void addSpoken(String words) {
    if (_disposed) return;
    if (_awaitsDraft) return _heldWords.add(words);
    final selection = composer.selection;
    final offset = selection.isValid ? selection.end : _text.text.length;
    final inserted = SpokenInsertion.at(_text.text, offset, words);
    if (inserted.isEmpty) return;
    _text.replaceRange(offset, offset, inserted);
  }

  // --- Formatting menu ------------------------------------------------------

  /// The standing offer to apply formatting to what was just pasted as plain
  /// text, or null. The screen shows it as a toast; any edit, [lifetime] or an
  /// answer ends it. It never holds the paste back.
  ValueListenable<ChatFormatOffer?> get formatOffer => _formatOffer;

  void _onPaste(ComposerPaste paste) {
    if (_disposed) return;
    _setOffer(ChatFormatOffer.of(paste, composer.richText));
    _pastedMentions.check(composer.richText, paste.range);
  }

  void _setOffer(ChatFormatOffer? offer) {
    _offerTimer?.cancel();
    _offerTimer = null;
    _formatOffer.value = offer;
    if (offer == null) return;
    _offerTimer = Timer(ChatFormatOffer.lifetime, () => _setOffer(null));
  }

  void _onComposerText() {
    final offer = _formatOffer.value;
    if (offer != null && composer.richText != offer.after) _setOffer(null);
  }

  /// Replaces the pasted text with what it reads as in markdown. Does nothing
  /// when no offer stands.
  void applyFormatOffer() {
    final offer = _formatOffer.value;
    if (_disposed || offer == null) return;
    _setOffer(null);
    composer.text.replaceRange(
      offer.range.start,
      offer.range.end,
      offer.formatted,
    );
  }

  /// Withdraws the offer, as when the user swipes the toast away.
  void dismissFormatOffer() => _setOffer(null);

  /// How the composer asks for a link's URL (`ComposerSpec.linkPrompt`):
  /// the chat's own question.
  ComposerLinkPrompt get linkPrompt => _surfaces.askForLink;

  /// Takes the system back ahead of the soft keyboard while the selection menu
  /// is open (`ComposerSpec.backPriority`): the menu's claim stacks over the
  /// panel's, so back closes the overflow page, then the menu, and only then
  /// the panel.
  static VoidCallback claimBack(ValueGetter<Future<bool>> onBack) =>
      ChatPreImeBackClaim.push(onBack).pop;

  // --- Panel ----------------------------------------------------------------

  /// The composer's panel button.
  ///
  /// Where the panel replaces the keyboard, a press gives the keyboard back
  /// or opens the panel. On a desktop platform it is the dock control too:
  ///
  /// | The panel is | A press |
  /// | --- | --- |
  /// | hidden or hiding | shows it, docked if that is the saved choice and the window can dock, else as a popup |
  /// | a popup, and the window can dock | docks it; the same panel moves, its page, scroll and search with it |
  /// | a popup, and the window cannot dock | hides it |
  /// | docked | undocks it: the section closes, and the popup does not appear until the pointer re-enters the button |
  ///
  /// The saved choice is `PanelPresentationController.dockPreferred`, which
  /// the preference store keeps, so a later session opens as this one left it.
  ///
  /// Every press acts on what the previous one asked for, not on how far its
  /// motion has come: pressed again while the panel leaves for the keyboard
  /// (search still shrinking, or the keyboard still rising), the panel stays
  /// or comes back and the keyboard goes down; pressed again while it opens,
  /// it leaves.
  void togglePanel() {
    if (_disposed) return;
    final state = presentation.state.value;
    switch (state) {
      case PanelVisibility$Showing(:final kind) ||
          PanelVisibility$Shown(:final kind):
        switch (kind) {
          case KeyboardReplacement():
            _dock.toggle();
          case AnchoredPopup():
            final canDock = presentation.policy.canDock(
              presentation.window.value,
            );
            if (canDock) {
              presentation.dock();
            } else {
              presentation.hide();
            }
          case Docked():
            presentation.undock();
        }
      case PanelVisibility$Hiding() || PanelVisibility$Hidden():
        presentation.show();
    }
  }

  /// A surface opens over the chat (the attach sheet): a soft keyboard the
  /// composer raised gives its place to the panel, at its height, so the
  /// chat does not move under the surface. True when the panel took the
  /// keyboard's place; [handOffToKeyboard] gives it back when the surface
  /// has gone. False with no keyboard up, or a panel already on screen.
  @override
  bool yieldKeyboardToPanel() {
    if (_disposed || isPanelVisible) return false;
    if (!composer.hasFocus || ime.samples.value.height <= 1) return false;
    presentation.show();
    return _dock.panelInKeyboardPlace;
  }

  /// Whether the soft keyboard is up for the chat now.
  @override
  bool get keyboardUp => _imeFeed.height > 1;

  /// A surface over the chat (the attach sheet) owns the soft keyboard
  /// while [surfaceOwnsKeyboard]: the chat neither reads the keyboard's
  /// height (its panel keeps its place, its slot does not follow a
  /// keyboard another field raised) nor lowers it (a panel taking the
  /// keyboard's place would take the surface's field's keyboard down).
  /// Set back, the chat reads the keyboard as it is then.
  @override
  set surfaceOwnsKeyboard(bool value) {
    if (_surfaceOwnsKeyboard == value) return;
    _surfaceOwnsKeyboard = value;
    AttachLog.log(
      AttachLog.chat,
      'keyboard ${value ? 'owned by the sheet' : 'back to the chat'} '
      '(ime ${_imeFeed.height.toStringAsFixed(1)}, panel '
      '${isPanelVisible ? 'up' : 'down'}, composer focus ${composer.hasFocus})',
    );
    _imeFeed.paused = value;
  }

  // Lowers the keyboard for the chat, saying why; never while a surface over
  // the chat owns it.
  Future<void> _hideKeyboard(String why) async {
    if (_surfaceOwnsKeyboard) {
      AttachLog.log(
        AttachLog.chat,
        'keyboard hide skipped ($why): the sheet owns it',
      );
      return;
    }
    AttachLog.log(AttachLog.chat, 'keyboard hide: $why');
    await _keyboardPort.hide();
  }

  /// A tap on the composer's field: back to the keyboard while a panel
  /// replaces it.
  void onFieldTap() => _dock.onFieldTap();

  /// A pointer went down on the composer's field: while a panel replaces
  /// the keyboard the suppression is lifted at once, before the tap brings
  /// focus to the field, so a keyboard up for the panel's search passes to
  /// the composer instead of dropping and rising again.
  void onFieldPointerDown() => _dock.onFieldPointerDown();

  /// The pointer on the composer's field lifted or was cancelled.
  void onFieldPointerEnd() => _dock.onFieldPointerEnd();

  /// Gives the slot back to the soft keyboard ([KeyboardPanelDock]):
  /// [leavingForKeyboard] is true from the call until the panel hides; a
  /// toggle in between keeps the panel ([togglePanel]).
  @override
  void handOffToKeyboard() => _dock.handOffToKeyboard();

  /// Back: a content preview over the panel goes first; then the chat's
  /// selection (a text selection, then the selected messages), as the panel
  /// is the chrome around the chat and the selection is what the user is
  /// doing in it; a hand-off to the keyboard under way ends with both going
  /// down, at once; with search focused over a raised keyboard, the keyboard
  /// goes next; then search closes; then the panel. True when it consumed
  /// the press.
  ///
  /// The panel's back is taken ahead of the soft keyboard while it is up, so
  /// this is the one place that orders the chat's selection against it.
  Future<bool> handleBack() async {
    if (_disposed) return false;
    // A content preview over the panel goes first, menu and all.
    if (_panel.packs.previews.dismiss()) return true;
    if (_selection case final selection?) {
      if (selection.isTextSelectionActive) {
        selection.clearTextSelection();
        return true;
      }
      if (selection.isSelectionMode) {
        selection.clear();
        return true;
      }
    }
    // Back while the panel hands its slot to the keyboard acts at once, not
    // once the keyboard has risen: the hand-off ends, the keyboard on its
    // way up goes down from where it is, and the panel closes from where it
    // is (the presentation stops waiting for the keyboard).
    if (_dock.backDuringHandOff()) return true;
    if (shell.search.value.isOpen && ime.samples.value.height > 1) {
      await _hideKeyboard('back with search open');
      return true;
    }
    return presentation.handleBack();
  }

  // --- Wiring ---------------------------------------------------------------

  // Search that lets go of its focus while it stays open (the catalogue was
  // dragged) lowers the keyboard and leaves the field focused, as on
  // mobile; a press on the field asks for it again.
  void _onSearchState() {
    final search = shell.search.value;
    final released = _searchWantedFocus && !search.wantsFocus;
    _searchWantedFocus = search.isOpen && search.wantsFocus;
    // Not when search let go because focus went to the composer (a tap on it,
    // or the panel handing the keyboard over): the keyboard is the
    // composer's then, and lowering it would only make it bounce back.
    if (released &&
        search.isOpen &&
        ime.samples.value.height > 1 &&
        !composer.hasFocus &&
        !_dock.leavingForKeyboard.value) {
      unawaited(_hideKeyboard('search let go of focus'));
    }
  }

  void _onPanelEvent(PanelEvent event) {
    switch (event) {
      case ContentPicked(:final key, :final recentsKind, :final source):
        _pick(key, recentsKind: recentsKind, source: source);
      case BackspaceRequested():
        ChromeCues.play(ChatMoments.textDeleted);
        composer.backspace();
      case ClearRecentsRequested(:final kind):
        ChromeCues.play(ChatMoments.recentsCleared);
        unawaited(_clearRecents(kind));
      case ContentCopyRequested(:final key):
        copyContent(key);
      case RecentRemoveRequested(:final key, :final kind):
        _forget(key, kind: kind);
      // A pack's edit has its bulletin (a removal held behind Undo). A
      // favourite, a saved GIF, a recent sticker forgotten: the library
      // takes the edit at once, with no undo window, and the open panel
      // shows it.
      case LibraryEditRequested(edit: final LibraryPackEdit edit):
        _editPack(edit);
      case LibraryEditRequested(:final edit):
        _editLibrary(edit);
      case PackRequested(:final id):
        _openPack(id);
      case SearchClosed():
        // What was picked while searching is listed once search is over.
        _commitShownLists();
        // The search field's keyboard goes with its focus; the composer takes
        // it back, still with no keyboard of its own while the panel is up.
        if (isPanelVisible) composer.requestFocus();
      case ActionInvoked(actionId: MediaPanelPages.createStickerId):
        unawaited(_createSticker());
      // A try on a dimmed page is the page availability's to report.
      case ActionInvoked() || PageChanged() || PageDenied() || SearchOpened():
        break;
    }
  }

  // Makes a sticker from a photo and sends it, as a pick of it does.
  Future<void> _createSticker() async {
    if (await _surfaces.createSticker() case final key?) {
      pickContent(key, kind: SemanticKind.sticker);
    }
  }

  /// Takes [key], content of [kind] picked outside the panel (a pack sheet),
  /// as a pick from the panel: an emoji goes into the composer, a sticker
  /// is sent, and either is recorded among its recents.
  void pickContent(ContentKey key, {required SemanticKind kind}) {
    if (_disposed) return;
    _pick(key, recentsKind: kind, source: PickSource.collection);
  }

  /// Puts [key], an emoji copied from the panel or a pack sheet's preview, on
  /// the clipboard as itself, over the text other apps paste: pasted back
  /// into the composer it is the same custom emoji.
  void copyContent(ContentKey key) {
    if (_disposed) return;
    if (_panel.known.textOf(key) case final text?) {
      unawaited(_dependencies.clipboard.write(ChatCopy.content(key, text)));
    }
  }

  void _pick(
    ContentKey key, {
    required SemanticKind recentsKind,
    required PickSource source,
  }) {
    ChromeCues.play(ChatMoments.contentPicked);
    // By the content: this host inserts what it can read as text, a
    // unicode emoji or a custom emoji of a pack.
    if (_panel.known.textOf(key) case final alternativeText?) {
      composer.insertContent(
        InlineContentRef(key: key, alternativeText: alternativeText),
      );
    }
    // A sticker or a GIF is not text: tapping it sends it, and the panel
    // stays open and the composer as it is (sending a sticker or GIF adds it
    // to the recents and leaves the panel up).
    if (StickerMessageBody.ofKey(key, describe: _panel.describe)
        case final body?) {
      unawaited(_sendPicked(body));
    }
    _record(key, kind: recentsKind, source: source);
  }

  // Records a pick in the list the page chose ([kind]): a sticker among the
  // library's recent stickers and a GIF among its saved GIFs, whatever it
  // was found by, on every send; the open panel lists it only when it next
  // opens (a send signals no reload); anything
  // else in the emoji recents, where the emoji page files unicode and
  // animated emoji in one and a pick from search does not count.
  void _record(
    ContentKey key, {
    required SemanticKind kind,
    required PickSource source,
  }) {
    switch (kind) {
      case SemanticKind.sticker:
        _panel.packs.libraryShown.record(LibraryEdit.addRecentSticker(key));
      case SemanticKind.gif:
        _panel.packs.libraryShown.record(LibraryEdit.saveGif(key));
      default:
        unawaited(_panel.recents.record(key, kind: kind, source: source));
    }
  }

  // Forgets one recent of [kind]. The panel's lists lose it at once, and
  // nothing else in them moves: an edit the user asked for, through the
  // library's view; the emoji recents through theirs.
  void _forget(ContentKey key, {required SemanticKind kind}) {
    switch (kind) {
      case SemanticKind.sticker:
        _editLibrary(LibraryEdit.removeRecentSticker(key));
      case SemanticKind.gif:
        _editLibrary(LibraryEdit.unsaveGif(key));
      default:
        unawaited(_panel.recentsShown.remove(key, kind: kind));
    }
  }

  void _editLibrary(LibraryEdit edit) =>
      unawaited(_onOutcome(_actions.library.edit(edit)));

  // The panel the edit came from stays up while a removal is asked about.
  void _editPack(LibraryPackEdit edit) {
    final outcome = _actions.library.editPack(edit);
    final carried = _onOutcome(outcome);
    if (outcome case ChatActionOutcome$AsksPackRemoval()) {
      final hold = presentation.holdAutoHide();
      unawaited(carried.whenComplete(hold.release));
    }
  }

  // Pasted media is shown before it is sent. Cancelling pastes the text that
  // came with the media, if any.
  Future<bool> _onPastedMedia(List<PastedMedia> media) async {
    if (await _media?.takePasted(media) case final taken?) return taken;
    final send = await _surfaces.confirmPastedMedia(media);
    if (send) unawaited(_onOutcome(_actions.sendPasted(media)));
    return send;
  }

  // Sends the body of a picked sticker or GIF. The chat screen has already
  // told the user why a send failed (its sender shows the reason and rethrows),
  // so a failure is reported to the framework, not shown twice, and not lost.
  Future<void> _sendPicked(String body) async {
    try {
      final outcome = await _actions.sendComposed(
        ChatOutgoingMessage(body: body),
      );
      unawaited(_onOutcome(outcome));
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'chat_scroll_view_example',
          context: ErrorDescription('while sending a picked sticker or GIF'),
        ),
      );
    }
  }

  // One hold on the presentation for any number of the pages' holds: it goes
  // up with the first and down with the last.
  void _onPanelHolds() {
    if (_disposed) return;
    if (shell.autoHideHolds.value > 0) {
      _autoHideHold ??= presentation.holdAutoHide();
    } else {
      _autoHideHold?.release();
      _autoHideHold = null;
    }
  }

  // A pack sheet opened from the panel holds the panel up whatever the
  // pointer does; once it closes with the pointer away, the presentation's
  // after-hold delay runs before the panel hides.
  void _openPack(PackId id) {
    final hold = presentation.holdAutoHide();
    unawaited(
      _actions.library.openPack(id).then(_onOutcome).whenComplete(hold.release),
    );
  }

  // The confirmation holds the panel up as a pack sheet does: the panel
  // stays while it is asked, whatever the pointer does over its barrier.
  Future<void> _clearRecents(SemanticKind kind) async {
    final hold = presentation.holdAutoHide();
    final bool confirmed;
    try {
      confirmed = await _surfaces.confirmClearRecents(kind);
    } finally {
      hold.release();
    }
    if (!confirmed || _disposed) return;
    // The library has no edit that clears a list: one removal per key, each
    // leaving the panel's view at once.
    final inLibrary = switch (kind) {
      SemanticKind.sticker => _panel.packs.library.recentStickers.value,
      SemanticKind.gif => _panel.packs.library.savedGifs.value,
      _ => null,
    };
    if (inLibrary case final keys?) {
      for (final key in keys) {
        _forget(key, kind: kind);
      }
      return;
    }
    // Through the view too: what the user asked to forget is not listed a
    // moment longer.
    await _panel.recentsShown.clear(kind: kind);
  }

  void _onPresentationState() {
    // (The dock holds the field's keyboard back while the panel is in its
    // place, and lowers a raised one.)
    switch ((_backClaim, presentation.state.value.isVisible)) {
      case (null, true):
        // The panel shows the recents as of the moment it opens: what was
        // picked in the last session is listed now, not while the user picks.
        _commitShownLists();
        _panel.packs.retryFailed();
        _backClaim = ChatPreImeBackClaim.push(handleBack);
      case (final claim?, false):
        claim.pop();
        _backClaim = null;
      case (null, false) || (_?, true):
        break;
    }
  }

  // Lets the panel's lists catch up with what was picked: the emoji recents
  // and the library's lists.
  void _commitShownLists() {
    _panel.recentsShown.commit();
    _panel.packs.libraryShown.commit();
  }

  // --- Lifecycle ------------------------------------------------------------

  /// Frees everything this set created, in the reverse of the order it made
  /// it. Idempotent. The app's own objects are left as they were.
  void dispose() {
    if (_disposed) return;
    // Before the flag: it saves what the user typed last.
    _draftSync?.dispose();
    _draftSync = null;
    _disposed = true;
    _teardowns.dispose();
  }
}
