import 'dart:async';
import 'dart:developer' as dev;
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
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_panel_availability.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_viewport_insets.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_copy.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_draft_options.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_draft_sync.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_format_offer.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_link_preview.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_keyboard_intent_host.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_panel_field.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/ime_sample_feed.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/panel_playback_hold.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/panel_texture_warmer.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/address_link_preview_resolver.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/chat_directory.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/chat_draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_outgoing_message.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/emoji_panel_page.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/link_url_dialog.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/media_panel_pages.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/lab_media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_editability.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/animated_emoji_pack.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' hide ChatDraft;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart' hide RichText;
import 'package:glyph_atlas/glyph_atlas.dart';
import 'package:listen/listen.dart' as listen;
import 'package:message_media/message_media.dart' show MessageMediaPolicy;
import 'package:panel_presentation/panel_presentation.dart';
import 'package:panel_shell/panel_shell.dart';

/// What the screen does with what the input set produces: a message's body
/// and, from the composer, its link preview fields.
typedef ChatBodySender = Future<void> Function(ChatOutgoingMessage message);

/// Saves the edited [body] of message [id].
typedef ChatBodyEditor = Future<void> Function(int id, String body);

/// Asks whether the edit of message [id] may be saved now, and tells the user
/// why when it may not.
typedef ChatEditGate = bool Function(int id);

/// Asks the user whether to clear the recent content of [kind]; true when
/// they agreed.
typedef ClearRecentsConfirm = Future<bool> Function(SemanticKind kind);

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
/// the app's [Dependencies] and disposes with the screen.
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
/// the order they were made, and leaves [Dependencies] as it found it. The
/// shell disposes the page controllers it holds, among them the glyph atlas
/// host of the emoji page.
///
/// What the set decides, in one place each:
///
/// - **Insert and record.** A picked emoji, unicode or animated, becomes an
///   inline content reference in the composer and one `RecentsStore.record`;
///   a picked sticker is sent and put first in the content library's recent
///   stickers, a picked GIF sent and saved (ADR 044); backspace edits the
///   composer; clearing recents asks [confirmClearRecents] first. What a pack
///   sheet picks comes back through [pickContent], and what its preview
///   copies through [copyContent].
/// - **Pasted media.** An image or file pasted into the composer, or an
///   image a keyboard inserts, goes to `onPastedMedia` to send, and no text
///   goes in; when it is not sent, the text that came with it does.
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
///   deleted ends, its text with it ([bindMessages]); one that changed
///   nothing ends without a save.
/// - **Drafts.** [bindDrafts] restores the chat's unsent text, edit mode
///   included, and keeps it saved while the user types. An edit stands over
///   the text typed before it, which comes back however the edit ends.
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
final class ChatInputSet {
  /// Creates the set for one chat screen.
  ///
  /// [view] is the screen's view (the atlas bakes on its frames), [keyboard]
  /// the soft keyboard's readings and commands. [send] and [edit] take the
  /// markdown body of a message; [maySaveEdit] is asked before an [edit], and
  /// [changesMedia] whether there is one to save with the text as it was.
  /// [policy] defaults to the one of the platform.
  /// [selection] is the chat's: back clears it before it closes the panel.
  /// [capabilities] are the chat's rights, read by the composer, whose
  /// denials go to [capabilityFeedback] under [chatId]; with them the
  /// message length is the capabilities' unless [messageLengthLimit] names
  /// one, and the sticker and GIF pages follow them, their attempts going to
  /// [panelFeedback] (the composer's feedback when null). Link previews
  /// are looked up through [linkPreviewResolver] (the address alone by
  /// default), dismissed under [linkPreviewDismissal] (the platform's
  /// policy by default), and a tap on the strip goes to [onLinkPreviewOpen],
  /// or else opens the [draftOptions] (of [draftOptionsPolicy], the
  /// platform's by default), whose live preview [draftBubble] draws and
  /// whose size row follows [mediaPolicy]'s size rule, on [draftOptionsClock].
  /// With [onCreateSticker] the stickers page has the button that calls it.
  factory ChatInputSet({
    required Dependencies dependencies,
    required FlutterView view,
    required ChatBodySender send,
    required ChatBodyEditor edit,
    required ClearRecentsConfirm confirmClearRecents,
    ChatEditGate? maySaveEdit,
    bool Function(int id)? changesMedia,
    SoftKeyboardPort keyboard = const PlatformSoftKeyboard(),
    PanelPresentationPolicy? policy,
    ChatSelectionController? selection,
    Future<bool> Function(List<PastedMedia> media)? onPastedMedia,
    Future<void> Function(PackId id)? onPackRequested,
    ValueChanged<LibraryPackEdit>? onPackEditRequested,
    ValueChanged<AppliedEdit>? onLibraryEdited,
    Future<void> Function()? onCreateSticker,
    int? messageLengthLimit = DemoConfig.messageLengthMax,
    listen.ValueListenable<ChatCapabilities>? capabilities,
    CapabilityFeedback capabilityFeedback = CapabilityFeedback.none,
    CapabilityFeedback? panelFeedback,
    String? chatId,
    ComposerPanelActionResolver? accessAction,
    LinkPreviewResolver linkPreviewResolver =
        const AddressLinkPreviewResolver(),
    LinkPreviewDismissalPolicy? linkPreviewDismissal,
    ComposerLinkPreviewOpen? onLinkPreviewOpen,
    DraftOptionsPolicy? draftOptionsPolicy,
    DraftOptionsBubbleBuilder? draftBubble,
    MessageMediaPolicy? mediaPolicy,
    ComposerClock draftOptionsClock = ComposerClock.system,
  }) {
    // What has been made so far, to free in reverse if a later step throws
    // (a constructor assertion, a keyboard that cannot be read): a half-built
    // set has no handle for anyone to dispose.
    final unwind = <void Function()>[];
    T owned<T>(T value, void Function(T value) dispose) {
      unwind.add(() => dispose(value));
      return value;
    }

    try {
      late final ChatInputSet set;
      final ime = owned(ImeInput(), (ime) => ime.dispose());
      final window = owned(
        ValueNotifier<PanelWindow>(const PanelWindow(width: 0, height: 0)),
        (window) => window.dispose(),
      );
      final text = owned(
        ComposerTextController(
          inlineContentBuilder: ContentViewSpans.builder(
            scope: dependencies.assets,
          ),
        ),
        (text) => text.dispose(),
      );
      final composer = owned(
        ComposerController(
          text: text,
          clipboard: dependencies.clipboard,
          onPastedMedia: onPastedMedia,
          queryKinds: ChatDirectory.queryKinds,
          onPaste: (paste) => set._onPaste(paste),
          confirmMention: ChatDirectory.knowsUser,
          capabilityFeedback: capabilityFeedback,
          chatId: chatId,
        ),
        (composer) => composer.dispose(),
      );
      final keyboardStrategy = owned(
        KeyboardReplacementStrategy(
          ime: ime,
          heights: dependencies.keyboardHeights,
          window: window,
        ),
        (strategy) => strategy.dispose(),
      );
      final popup = owned(
        AnchoredPopupStrategy(
          style: popupStyle,
          composerFocus: composer.focusNode,
        ),
        (strategy) => strategy.dispose(),
      );
      final docked = owned(
        DockedStrategy(style: _dockedStyle, composerFocus: composer.focusNode),
        (strategy) => strategy.dispose(),
      );
      final frames = owned(
        SchedulerBakeFrameSource(view: view),
        (frames) => frames.dispose(),
      );
      final shell = owned(
        PanelShellController(
          pages: [
            EmojiPanelPage.of(
              dependencies: dependencies,
              frames: frames,
              // The panel that grows into a free slot mounts while nothing
              // else moves; the one that replaces the keyboard is on screen
              // already.
              deferChrome: () =>
                  set.presentation.state.value.kind is KeyboardReplacement &&
                  !keyboardStrategy.keyboardIsUp,
            ),
            // Type tabs in the order of the panel: emoji, GIFs, stickers.
            MediaPanelPages.gif(dependencies: dependencies),
            MediaPanelPages.stickers(
              dependencies: dependencies,
              creates: onCreateSticker != null,
            ),
          ],
          preferences: dependencies.preferences,
        ),
        (shell) => shell.dispose(),
      );
      // The sticker and GIF pages take the chat's denied form.
      final pageAvailability = switch (capabilities) {
        final capabilities? => owned(
          ChatPanelAvailability(
            shell: shell,
            capabilities: capabilities,
            feedback: panelFeedback ?? capabilityFeedback,
            chatId: chatId,
            stickersPageId: MediaPanelPages.stickersId,
            gifPageId: MediaPanelPages.gifId,
          ),
          (availability) => availability.dispose(),
        ),
        null => null,
      };
      // The texture pool creates nothing while the panel's page moves, and
      // is warmed for the page that plays when it opens (ADR 043, "Pool").
      final stopScrollReport = owned(
        dependencies.scrolling.followPanel(shell),
        (stop) => stop(),
      );
      final textureWarmer = switch (dependencies.assets.textures) {
        final pool? => owned(
          PanelTextureWarmer(
            shell: shell,
            pool: pool,
            devicePixelRatio: view.devicePixelRatio,
          ),
          (warmer) => warmer.dispose(),
        ),
        null => null,
      };
      final presentation = owned(
        PanelPresentationController(
          shell: shell,
          policy: policy,
          strategies: [keyboardStrategy, popup, docked],
          window: window.value,
          preferences: dependencies.preferences,
          dockWidths: dependencies.dockWidths,
        ),
        (presentation) => presentation.dispose(),
      );
      // The lab marks the panel's show and hide and reads the texture pool
      // around them.
      if (DemoConfig.scrollLab) {
        owned(LabMediaTrace.watchPanel(presentation.state), (stop) => stop());
      }
      final playbackHold = owned(
        PanelPlaybackHold(
          presentation: presentation.state,
          clock: dependencies.assets.clock,
          keyboardIsUp: () => keyboardStrategy.keyboardIsUp,
        ),
        (hold) => hold.dispose(),
      );
      final insets = owned(
        ChatViewportInsets(
          composerExtent: composer.extent,
          occupancy: presentation.occupancy,
        ),
        (insets) => insets.dispose(),
      );
      return set = ChatInputSet._(
        dependencies: dependencies,
        frames: frames,
        keyboardPort: keyboard,
        send: send,
        edit: edit,
        maySaveEdit: maySaveEdit,
        changesMedia: changesMedia,
        confirmClearRecents: confirmClearRecents,
        onPackRequested: onPackRequested,
        onPackEditRequested: onPackEditRequested,
        onLibraryEdited: onLibraryEdited,
        onCreateSticker: onCreateSticker,
        selection: selection,
        messageLengthLimit: messageLengthLimit,
        capabilities: capabilities,
        accessAction: accessAction,
        ime: ime,
        window: window,
        text: text,
        composer: composer,
        keyboardStrategy: keyboardStrategy,
        popup: popup,
        docked: docked,
        shell: shell,
        pageAvailability: pageAvailability,
        stopScrollReport: stopScrollReport,
        textureWarmer: textureWarmer,
        presentation: presentation,
        playbackHold: playbackHold,
        insets: insets,
        chatId: chatId,
        linkPreviewResolver: linkPreviewResolver,
        linkPreviewDismissal:
            linkPreviewDismissal ??
            LinkPreviewDismissalPolicy.forPlatform(
              defaultTargetPlatform,
              isWeb: kIsWeb,
            ),
        onLinkPreviewOpen: onLinkPreviewOpen,
        draftOptionsPolicy: draftOptionsPolicy,
        draftBubble: draftBubble,
        mediaPolicy: mediaPolicy ?? MessageMediaPolicy.platform(),
        draftOptionsClock: draftOptionsClock,
      );
    } on Object {
      for (final undo in unwind.reversed) {
        undo();
      }
      rethrow;
    }
  }

  ChatInputSet._({
    required this.dependencies,
    required SchedulerBakeFrameSource frames,
    required SoftKeyboardPort keyboardPort,
    required ChatBodySender send,
    required ChatBodyEditor edit,
    required ChatEditGate? maySaveEdit,
    required bool Function(int id)? changesMedia,
    required ClearRecentsConfirm confirmClearRecents,
    required Future<void> Function(PackId id)? onPackRequested,
    required ValueChanged<LibraryPackEdit>? onPackEditRequested,
    required ValueChanged<AppliedEdit>? onLibraryEdited,
    required Future<void> Function()? onCreateSticker,
    required ChatSelectionController? selection,
    required int? messageLengthLimit,
    required this.capabilities,
    required this.accessAction,
    required this.ime,
    required ValueNotifier<PanelWindow> window,
    required ComposerTextController text,
    required this.composer,
    required this.keyboardStrategy,
    required this.popup,
    required this.docked,
    required this.shell,
    required ChatPanelAvailability? pageAvailability,
    required VoidCallback stopScrollReport,
    required PanelTextureWarmer? textureWarmer,
    required this.presentation,
    required PanelPlaybackHold playbackHold,
    required this.insets,
    required String? chatId,
    required LinkPreviewResolver linkPreviewResolver,
    required LinkPreviewDismissalPolicy linkPreviewDismissal,
    required this.onLinkPreviewOpen,
    required DraftOptionsPolicy? draftOptionsPolicy,
    required DraftOptionsBubbleBuilder? draftBubble,
    required MessageMediaPolicy mediaPolicy,
    required ComposerClock draftOptionsClock,
  }) : _messageLengthLimit = messageLengthLimit,
       _pageAvailability = pageAvailability,
       _frames = frames,
       _playbackHold = playbackHold,
       _stopScrollReport = stopScrollReport,
       _textureWarmer = textureWarmer,
       _keyboardPort = keyboardPort,
       _send = send,
       _edit = edit,
       _maySaveEdit = maySaveEdit,
       _changesMedia = changesMedia,
       _confirmClearRecents = confirmClearRecents,
       _onPackRequested = onPackRequested,
       _onPackEditRequested = onPackEditRequested,
       _onLibraryEdited = onLibraryEdited,
       _onCreateSticker = onCreateSticker,
       _selection = selection,
       _window = window,
       _text = text,
       linkPreview = ChatLinkPreview(
         text: text,
         resolver: linkPreviewResolver,
         policy: linkPreviewDismissal,
         correlation: () => ChatCorrelation(chatId: chatId),
         capabilities: capabilities,
       ) {
    draftOptions = ChatDraftOptions(
      linkPreview: linkPreview,
      composer: composer,
      mediaPolicy: mediaPolicy,
      bubbleBuilder: draftBubble,
      policy: draftOptionsPolicy,
      correlation: () => ChatCorrelation(chatId: chatId),
      clock: draftOptionsClock,
    );
    ImeSampleFeed? feed;
    StreamSubscription<PanelEvent>? panelEvents;
    KeyboardPanelDock? dock;
    ComposerKeyboardIntentHost? keyboardIntent;
    try {
      // A screen opened with the keyboard already up has no stream event yet.
      _imeFeed = feed = ImeSampleFeed(keyboard: keyboardPort, ime: ime);
      _dock = dock = KeyboardPanelDock(
        presentation: presentation,
        keyboard: keyboardStrategy,
        field: ComposerPanelField(composer),
        hideKeyboard: _hideKeyboard,
      );
      // A surface over the composer (the draft options) states a keyboard
      // intent through the composer; the slot carries it out.
      _keyboardIntent = keyboardIntent = ComposerKeyboardIntentHost(
        composer: composer,
        keyboard: keyboardStrategy,
        hideKeyboard: _hideKeyboard,
      );
      _panelEvents = panelEvents = shell.events.listen(_onPanelEvent);
      shell.autoHideHolds.addListener(_onPanelHolds);
      _onPanelHolds();
      shell.search.addListener(_onSearchState);
      presentation.state.addListener(_onPresentationState);
      _onPresentationState();
      composer.text.addListener(_onComposerText);
    } on Object {
      // The factory frees what it passed in; the rest is this object's.
      feed?.dispose();
      unawaited(panelEvents?.cancel());
      shell.autoHideHolds.removeListener(_onPanelHolds);
      shell.search.removeListener(_onSearchState);
      _autoHideHold?.release();
      presentation.state.removeListener(_onPresentationState);
      composer.text.removeListener(_onComposerText);
      dock?.dispose();
      keyboardIntent?.dispose();
      draftOptions.dispose();
      _editing.dispose();
      _busy.dispose();
      _formatOffer.dispose();
      linkPreview.dispose();
      rethrow;
    }
    // While the panel stands in the keyboard's place the composer keeps its
    // focus with no keyboard: a surface opened over the panel (a pack sheet,
    // a dialog from it) leaves that focus to the panel, which gives the
    // keyboard back by its own hand-off.
    _focusHold = SurfaceKeyboard.holdFocus(
      () => !_disposed && panelReplacesKeyboard && composer.hasFocus,
    );
  }

  // The desktop popup: 345 wide, nine columns of 37, a solid panel with
  // corners of 8 over a shadow of 5 blur, 1 down, black at 0.25.
  /// How a panel in a popup looks, over the chat and over a surface of its own.
  static const AnchoredPopupStyle popupStyle = AnchoredPopupStyle(
    width: 345,
    cornerRadius: 8,
    // The room between the popup and the composer corner it floats over.
    edgeGap: 10,
    surface: AnchoredPopupSurface.solid,
    shadows: <BoxShadow>[
      BoxShadow(color: Color(0x40000000), blurRadius: 5, offset: Offset(0, 1)),
    ],
  );

  // No width of its own: a dock nobody has dragged is the policy's narrowest.
  static const DockedStyle _dockedStyle = DockedStyle(
    separator: Color(0x24FFFFFF),
  );

  /// The app's dependencies this set is wired to.
  final Dependencies dependencies;

  /// The most code points of plain text a message may have now, or null for
  /// no limit: the one the set was made with, else the [capabilities]'
  /// `limits.messageLength`, read live. Unit and rules: see
  /// [DemoConfig.messageLengthMax].
  int? get messageLengthLimit =>
      _messageLengthLimit ?? capabilities?.value.limits.messageLength;
  final int? _messageLengthLimit;

  /// The limit the composer's spec names (`ComposerSpec.messageLengthLimit`):
  /// the one the set was made with. Null with capabilities lets the composer
  /// follow their `limits` live.
  int? get specMessageLengthLimit => _messageLengthLimit;

  /// The chat's capabilities, which the composer view is given; null for a
  /// composer that allows everything.
  final listen.ValueListenable<ChatCapabilities>? capabilities;

  /// The action on the composer's default write-access panels.
  final ComposerPanelActionResolver? accessAction;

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

  // The sticker and GIF pages' availability, with capabilities.
  final ChatPanelAvailability? _pageAvailability;

  /// Where the panel appears.
  final PanelPresentationController presentation;

  /// What the viewport reserves for the composer and the panel.
  final ChatViewportInsets insets;

  final PanelPlaybackHold _playbackHold;

  /// Whether the chat's playback is held because a popup panel or a pack
  /// sheet is over it; the chat's embeds follow it (`ChatBodyHost.held`).
  ValueListenable<bool> get chatPlaybackHeld => _playbackHold.chatHeld;

  /// Holds the chat's playback until the claim is released: the host claims
  /// it for a pack sheet over the chat, which plays its own stickers on the
  /// same clock (see `PanelPlaybackHold.holdChat`).
  ChatPlaybackClaim holdChatPlayback() => _playbackHold.holdChat();

  final SchedulerBakeFrameSource _frames;

  /// Stops reporting the panel's motion to the app's scrolling surfaces.
  final VoidCallback _stopScrollReport;

  /// Warms the texture pool for the page that plays; null without a pool.
  final PanelTextureWarmer? _textureWarmer;
  final SoftKeyboardPort _keyboardPort;
  final ChatBodySender _send;
  final ChatBodyEditor _edit;
  final ChatEditGate? _maySaveEdit;
  final bool Function(int id)? _changesMedia;
  final ClearRecentsConfirm _confirmClearRecents;

  // Where "View pack" goes: the host's pack sheet, once there is one. The
  // future completes when the sheet has closed.
  final Future<void> Function(PackId id)? _onPackRequested;
  final ValueChanged<LibraryPackEdit>? _onPackEditRequested;

  // Where an edit the user asked for (a favourite, a saved GIF, a recent
  // forgotten) is reported once the library took it: the host's bulletin.
  final ValueChanged<AppliedEdit>? _onLibraryEdited;
  final Future<void> Function()? _onCreateSticker;

  // The chat's selection, which back clears before the panel.
  final ChatSelectionController? _selection;
  final ValueNotifier<PanelWindow> _window;
  final ComposerTextController _text;

  final ValueNotifier<ChatEditTarget?> _editing =
      ValueNotifier<ChatEditTarget?>(null);
  // What the field held when the edit began.
  ChatDraft? _beneath;
  final ValueNotifier<bool> _busy = ValueNotifier<bool>(false);
  final ValueNotifier<ChatFormatOffer?> _formatOffer =
      ValueNotifier<ChatFormatOffer?>(null);

  late final ImeSampleFeed _imeFeed;
  // The end of the keyboard's motion, which can come with no height of its
  // own: without it, the last reading stays "animating" and the slot never
  // sees the keyboard at rest, so it neither confirms a hand-off nor
  // remembers the height a cold open needs.
  late StreamSubscription<PanelEvent> _panelEvents;
  late final KeyboardPanelDock _dock;
  late final ComposerKeyboardIntentHost _keyboardIntent;
  ChatPreImeBackClaim? _backClaim;
  PanelAutoHideHold? _autoHideHold;
  var _wasVisible = false;
  late final SurfaceKeyboardHold _focusHold;
  var _disposed = false;
  var _searchWantedFocus = false;
  ChatDraftSync? _draftSync;
  Timer? _offerTimer;
  var _bindingDrafts = false;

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
  /// ([bindDrafts]) leaves focus and the keyboard as they are.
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
    if (_disposed || !MessageEditability.canEditBody(body)) return;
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

  /// Keeps the composer's unsent text in [store] under [chatKey], and puts the
  /// draft stored there back in the composer.
  ///
  /// The draft is restored only if the composer is still empty and not
  /// editing by the time it is read: text the user typed meanwhile wins and
  /// replaces the stored draft. A draft that was an edit restores into edit
  /// mode for the same message. From here on every change is saved after a
  /// pause (see [ChatDraftSync]), a send clears the record, and [dispose]
  /// saves what is pending. Call it once, when the chat is known.
  Future<void> bindDrafts(ChatDraftStore store, String chatKey) async {
    if (_disposed || _bindingDrafts) return;
    _bindingDrafts = true;
    ChatDraft? stored;
    try {
      stored = await store.read(chatKey);
    } on Object catch (error, stackTrace) {
      // No draft is better than no composer: carry on empty.
      dev.log(
        'Reading the draft failed',
        name: 'chat_draft',
        error: error,
        stackTrace: stackTrace,
      );
    }
    if (_disposed) return;
    if (stored != null && composer.richText.isEmpty && _editing.value == null) {
      _restoreDraft(stored);
    }
    _draftSync = ChatDraftSync(
      store: store,
      chatKey: chatKey,
      composer: composer,
      editing: _editing,
      editOf: () => switch (_editing.value) {
        final target? => (id: target.id, item: target.item, beneath: _beneath),
        null => null,
      },
      linkPreview: linkPreview,
      saved: stored,
    );
  }

  /// Follows the messages of [source]: when the message being edited is
  /// deleted there (by the user, or by a change that arrives), the edit ends
  /// as [cancelEdit] ends it. A source bound earlier is let go; [dispose] lets
  /// go of the last.
  void bindMessages(ChatDataSource source) {
    if (_disposed || identical(source, _messages)) return;
    _messages?.removeMutationListener(_onMessages);
    _messages = source..addMutationListener(_onMessages);
  }

  ChatDataSource? _messages;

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

  void _restoreDraft(ChatDraft draft) {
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
        caption: switch (_messages?.getMessage(id)) {
          final message? => MessageEditability.editsCaption(message),
          null => false,
        },
        item: draft.editingItem,
      );
    }
    // After the text: its arrival is an edit the dismissal would read.
    if (!draft.linkPreview.isEmpty) linkPreview.restore(draft.linkPreview);
  }

  // The new message in the field, or null when it is empty.
  ChatDraft? _fieldDraft() => switch (composer.richText) {
    final text when text.isEmpty => null,
    final text => ChatDraft(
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
    if (target != null) {
      final changesMedia = _changesMedia?.call(target.id) ?? false;
      if (!changesMedia && _isUnchanged(target.id, body)) {
        return endEdit(target.id);
      }
      if (!(_maySaveEdit?.call(target.id) ?? true)) return;
    }
    _busy.value = true;
    try {
      if (target != null) {
        await _edit(target.id, body);
      } else {
        await _send(
          ChatOutgoingMessage(
            body: body,
            linkPreview: linkPreview.outgoing,
            invertMedia: linkPreview.invertMedia,
          ),
        );
      }
      if (_disposed) return;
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

  // --- Formatting menu ------------------------------------------------------

  /// The standing offer to apply formatting to what was just pasted as plain
  /// text, or null. The screen shows it as a toast; any edit, [lifetime] or an
  /// answer ends it. It never holds the paste back.
  ValueListenable<ChatFormatOffer?> get formatOffer => _formatOffer;

  void _onPaste(ComposerPaste paste) {
    if (_disposed) return;
    _setOffer(ChatFormatOffer.of(paste, composer.richText));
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

  /// The dialog the composer asks for a link's URL with (`ComposerSpec.linkPrompt`):
  /// the Create / Edit Link shape, with the clipboard's text offered.
  ComposerLinkPrompt get linkPrompt => linkPromptOver(dependencies.clipboard);

  /// [linkPrompt] over [clipboard], for a field that has no input set.
  static ComposerLinkPrompt linkPromptOver(RichClipboard clipboard) =>
      (context, currentUrl) => showLinkUrlDialog(
        context,
        currentUrl: currentUrl,
        clipboardText: () async => (await clipboard.read())?.plain,
      );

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
  bool yieldKeyboardToPanel() {
    if (_disposed || isPanelVisible) return false;
    if (!composer.hasFocus || ime.samples.value.height <= 1) return false;
    presentation.show();
    return _dock.panelInKeyboardPlace;
  }

  /// Whether the soft keyboard is up for the chat now.
  bool get keyboardUp => _imeFeed.height > 1;

  /// A surface over the chat (the attach sheet) owns the soft keyboard
  /// while [surfaceOwnsKeyboard]: the chat neither reads the keyboard's
  /// height (its panel keeps its place, its slot does not follow a
  /// keyboard another field raised) nor lowers it (a panel taking the
  /// keyboard's place would take the surface's field's keyboard down).
  /// Set back, the chat reads the keyboard as it is then.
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

  bool _surfaceOwnsKeyboard = false;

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
    if (dependencies.previews.dismiss()) return true;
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
        unawaited(HapticFeedback.selectionClick());
        composer.backspace();
      case ClearRecentsRequested(:final kind):
        unawaited(HapticFeedback.mediumImpact());
        unawaited(_clearRecents(kind));
      case ContentCopyRequested(:final key):
        copyContent(key);
      case RecentRemoveRequested(:final key, :final kind):
        _forget(key, kind: kind);
      // A pack's edit is the host's, with its bulletin (a removal held
      // behind Undo). A favourite, a saved GIF, a recent sticker forgotten:
      // the library takes the edit at once, with no undo window (no
      // bulletin is offered for these), and the open panel shows it.
      case LibraryEditRequested(edit: final LibraryPackEdit edit)
          when _onPackEditRequested != null:
        _onPackEditRequested(edit);
      case LibraryEditRequested(:final edit):
        _edited(dependencies.libraryShown.apply(edit));
      case PackRequested(:final id):
        _openPack(id);
      case SearchClosed():
        // What was picked while searching is listed once search is over.
        _commitShownLists();
        // The search field's keyboard goes with its focus; the composer takes
        // it back, still with no keyboard of its own while the panel is up.
        if (isPanelVisible) composer.requestFocus();
      case ActionInvoked(actionId: MediaPanelPages.createStickerId):
        unawaited(_onCreateSticker?.call());
      // A try on a dimmed page is the page availability's to report.
      case ActionInvoked() || PageChanged() || PageDenied() || SearchOpened():
        break;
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
    if (_textOf(key) case final text?) {
      unawaited(dependencies.clipboard.write(ChatCopy.content(key, text)));
    }
  }

  void _pick(
    ContentKey key, {
    required SemanticKind recentsKind,
    required PickSource source,
  }) {
    unawaited(HapticFeedback.selectionClick());
    // By the content: this host inserts what it can read as text, a
    // unicode emoji or an animated emoji of its pack.
    if (_textOf(key) case final alternativeText?) {
      composer.insertContent(
        InlineContentRef(key: key, alternativeText: alternativeText),
      );
    }
    // A sticker or a GIF is not text: tapping it sends it, and the panel
    // stays open and the composer as it is (sending a sticker or GIF adds it
    // to the recents and leaves the panel up).
    if (StickerMessageBody.ofKey(key, describe: dependencies.describe)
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
        dependencies.libraryShown.record(LibraryEdit.addRecentSticker(key));
      case SemanticKind.gif:
        dependencies.libraryShown.record(LibraryEdit.saveGif(key));
      default:
        unawaited(dependencies.recents.record(key, kind: kind, source: source));
    }
  }

  // Forgets one recent of [kind]. The panel's lists lose it at once, and
  // nothing else in them moves: an edit the user asked for, through the
  // library's view; the emoji recents through theirs.
  void _forget(ContentKey key, {required SemanticKind kind}) {
    switch (kind) {
      case SemanticKind.sticker:
        _edited(
          dependencies.libraryShown.apply(LibraryEdit.removeRecentSticker(key)),
        );
      case SemanticKind.gif:
        _edited(dependencies.libraryShown.apply(LibraryEdit.unsaveGif(key)));
      default:
        unawaited(dependencies.recentsShown.remove(key, kind: kind));
    }
  }

  // Reports an edit the library took. Not `_onLibraryEdited?.call(apply())`:
  // a null-aware call skips its argument, and with no listener the edit
  // would not be made at all.
  void _edited(AppliedEdit applied) => _onLibraryEdited?.call(applied);

  // Sends the body of a picked sticker or GIF. The chat screen has already
  // told the user why a send failed (its sender shows the reason and rethrows),
  // so a failure is reported to the framework, not shown twice, and not lost.
  Future<void> _sendPicked(String body) async {
    try {
      await _send(ChatOutgoingMessage(body: body));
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

  // The text [key] reads as where it cannot be drawn: a unicode emoji itself,
  // an animated emoji the emoji it animates; null for content this host does
  // not insert.
  static String? _textOf(ContentKey key) => switch (key) {
    ContentKey$Unicode(:final sequence) => sequence,
    _ => AnimatedEmojiPack.of(key)?.sequence,
  };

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
    final open = _onPackRequested;
    if (open == null) return;
    final hold = presentation.holdAutoHide();
    unawaited(open(id).whenComplete(hold.release));
  }

  // The confirmation holds the panel up as a pack sheet does: the panel
  // stays while it is asked, whatever the pointer does over its barrier.
  Future<void> _clearRecents(SemanticKind kind) async {
    final hold = presentation.holdAutoHide();
    final bool confirmed;
    try {
      confirmed = await _confirmClearRecents(kind);
    } finally {
      hold.release();
    }
    if (!confirmed || _disposed) return;
    // The library has no edit that clears a list: one removal per key, each
    // leaving the panel's view at once.
    final inLibrary = switch (kind) {
      SemanticKind.sticker => dependencies.library.recentStickers.value,
      SemanticKind.gif => dependencies.library.savedGifs.value,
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
    await dependencies.recentsShown.clear(kind: kind);
  }

  void _onPresentationState() {
    final state = presentation.state.value;
    // The panel shows the recents as of the moment it opens: what was picked
    // in the last session is listed now, not while the user picks.
    final opened = !_wasVisible && state.isVisible;
    if (opened) _commitShownLists();
    _wasVisible = state.isVisible;
    // (The dock holds the field's keyboard back while the panel is in its
    // place, and lowers a raised one.)
    if (state.isVisible) {
      _backClaim ??= ChatPreImeBackClaim.push(handleBack);
    } else {
      _backClaim?.pop();
      _backClaim = null;
    }
  }

  // Lets the panel's lists catch up with what was picked: the emoji recents
  // and the library's lists.
  void _commitShownLists() {
    dependencies.recentsShown.commit();
    dependencies.libraryShown.commit();
  }

  // --- Lifecycle ------------------------------------------------------------

  /// Frees everything this set created, in the reverse of the order it made
  /// it. Idempotent. [Dependencies] is left as it was.
  void dispose() {
    if (_disposed) return;
    // Before the flag: it saves what the user typed last.
    _draftSync?.dispose();
    _draftSync = null;
    _disposed = true;
    _focusHold.release();
    _messages?.removeMutationListener(_onMessages);
    _messages = null;
    _backClaim?.pop();
    _backClaim = null;
    _imeFeed.dispose();
    unawaited(_panelEvents.cancel());
    presentation.state.removeListener(_onPresentationState);
    _dock.dispose();
    draftOptions.dispose();
    _keyboardIntent.dispose();
    composer.text.removeListener(_onComposerText);
    _offerTimer?.cancel();
    shell.autoHideHolds.removeListener(_onPanelHolds);
    shell.search.removeListener(_onSearchState);
    _autoHideHold?.release();
    _autoHideHold = null;
    insets.dispose();
    _playbackHold.dispose();
    presentation.dispose();
    keyboardStrategy.dispose();
    popup.dispose();
    docked.dispose();
    _textureWarmer?.dispose();
    _stopScrollReport();
    _pageAvailability?.dispose();
    shell.dispose();
    ime.dispose();
    _window.dispose();
    _frames.dispose();
    composer.dispose();
    _text.dispose();
    _editing.dispose();
    _busy.dispose();
    _formatOffer.dispose();
    linkPreview.dispose();
  }
}
