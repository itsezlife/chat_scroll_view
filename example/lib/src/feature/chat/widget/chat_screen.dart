import 'dart:async';

import 'package:attach_sheet/attach_sheet.dart' show AttachDropOverlay;
import 'package:bulletins/bulletins.dart';
import 'package:chat_composer/chat_composer.dart' show ComposerBottomFade;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/l10n/not_built.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/chat_recording.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/chat_float_area.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/chat_record_layer.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/chat_sound_bars.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_header_commands.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_controller.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_session.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_viewport_insets.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_viewer_stage.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/side_control_tokens.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/unread_boundary_sender_run_layout.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_back_scope.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_back_surfaces_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_open_failed_page.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_presence_subtitle.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_scope.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_search_field.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_top_fade.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_viewer_stage_scope.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/date_separator.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/scroll_to_bottom_button.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/side_controls/chat_side_controls.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/unread_separator.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_record_input.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_drop_zones.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_bottom_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_dropped_files.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_save_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/body_prefill.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/chat_reactor_people.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/delivery_mark_motion.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/row_entrance.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notifications_group.dart';
import 'package:chat_scroll_view_example/src/feature/settings/model/settings_groups.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/widget/app_wallpaper_scope.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:control/control.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter/services.dart';
import 'package:flutter_md/flutter_md.dart' show MarkdownPainterCacheScope;
import 'package:message_media/message_media.dart';
import 'package:mpx_ui/mpx_ui.dart'
    show
        ViewerBackdropLayer,
        ViewerBackdropZoom,
        ViewerFlightLayer,
        ViewerFlightLink;
import 'package:panel_presentation/panel_presentation.dart';
import 'package:viewport_scroll/viewport_scroll.dart' show ViewportScrollRouter;

/// The screen of one chat: its messages, the composer with its panel, the
/// header, and the selection's chrome over them.
///
/// The screen lays the chat out; the chat itself, everything that lives from
/// its open to its close, is the [ChatSession] its [ChatScope] holds.
class ChatScreen extends StatelessWidget {
  /// The screen of the chat [chatId], opened from [chats].
  const ChatScreen({
    required this.dependencies,
    required this.chatId,
    required this.chats,
    this.softKeyboard = const PlatformSoftKeyboard(),
    this.presentationPolicy,
    this.kind = ChatDeliveryKind.standard,
    this.title,
    this.attachPicker,
    super.key,
  });

  /// Picks what to send in place of the attach sheet and the confirm box
  /// ([ChatAttach.picker]), so a harness sends through the real attach flow
  /// without a device library's grid. The app leaves this null.
  final AttachPicker? attachPicker;

  /// The app's long-lived dependencies; the screen disposes none of them.
  final ChatDependencies dependencies;

  /// Opens the chat, by [chatId].
  final ChatRepository chats;

  /// The soft keyboard's readings and commands.
  final SoftKeyboardPort softKeyboard;

  /// Where the panel appears, or null for the policy of the platform.
  final PanelPresentationPolicy? presentationPolicy;

  /// The class of the conversation: its media attach with its download
  /// context ([ChatDeliveryKind.downloadContext]).
  final ChatDeliveryKind kind;

  /// The chat's name: where attached media go (the picker viewer's title);
  /// the app's word for a chat when null.
  final String? title;

  /// The chat's id: every capabilities event of the chat carries it.
  final ChatId chatId;

  @override
  Widget build(BuildContext context) => ChatScope(
    dependencies: dependencies,
    chatId: chatId,
    chats: chats,
    kind: kind,
    title: title,
    softKeyboard: softKeyboard,
    presentationPolicy: presentationPolicy,
    attachPicker: attachPicker,
    // A chat read from the device is ready within the grace: its wallpaper
    // alone shows until the rows land, never a spinner.
    openingBuilder: (context, {required isLong}) => Scaffold(
      body: ChatWallpaperLayer(
        child: isLong
            ? const Center(child: CircularProgressIndicator())
            : const SizedBox.expand(),
      ),
    ),
    failedBuilder: (context, error, retry) => ChatOpenFailedPage(
      error: error,
      hints: dependencies.lab.debugTools?.openFailure(error),
      onRetry: retry,
    ),
    child: _ChatLayout(
      dependencies: dependencies,
      kind: kind,
      title: title,
      softKeyboard: softKeyboard,
    ),
  );
}

/// The open chat laid out: what it holds is of this layout alone.
class _ChatLayout extends StatefulWidget {
  const _ChatLayout({
    required this.dependencies,
    required this.kind,
    required this.title,
    required this.softKeyboard,
  });

  final ChatDependencies dependencies;
  final ChatDeliveryKind kind;
  final String? title;
  final SoftKeyboardPort softKeyboard;

  @override
  State<_ChatLayout> createState() => _ChatLayoutState();
}

class _ChatLayoutState extends State<_ChatLayout> {
  /// The open chat, the scope's.
  late ChatSession _session;

  final GlobalKey _composerGlassKey = GlobalKey(debugLabel: 'ComposerGlass');
  final GlobalKey _presentationSpace = GlobalKey(debugLabel: 'PanelSpace');
  // The box the chat's list fills, under its header and composer.
  final GlobalKey _history = GlobalKey(debugLabel: 'History');
  // The media viewer's flight layer, over the list and under the bars.
  final ViewerFlightLink _flightLink = ViewerFlightLink();
  late final ChatViewerStage _viewerStage = ChatViewerStage(
    visibleBand: _visibleBand,
    flightLink: _flightLink,
  );

  /// Whether the chat is shown as a preview ([ChatPreviewScope]); a stable
  /// listenable the message rows follow, so they take no gesture until the
  /// preview expands.
  final ValueNotifier<bool> _previewing = ValueNotifier<bool>(false);

  /// The preview above the chat, heard directly: it ends as its card's
  /// expand starts, outside a build, so the rows are held in the frame the
  /// card snaps to the window.
  ChatPreviewController? _preview;

  /// The animation of the chat's page: what shows as it comes in is not seen
  /// yet.
  Animation<double>? _arrival;

  bool _isArriving() => !(_arrival?.isCompleted ?? true);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _session = ChatScope.of(context);
    _arrival = ModalRoute.of(context)?.animation;
    _session.reactions
      ..visibleBand = _visibleBand
      ..isArriving = _isArriving;
    // The scope gave the composer the window: the panel may stand elsewhere
    // for a new one ([ComposerSession.panelInKeyboardPlace]), so the layout
    // follows the window too.
    MediaQuery.sizeOf(context);
    MediaQuery.viewPaddingOf(context);
    final preview = ChatPreviewScope.maybeOf(context);
    if (!identical(preview, _preview)) {
      _preview?.removeListener(_onPreviewChanged);
      _preview = preview?..addListener(_onPreviewChanged);
    }
    _previewing.value = preview?.value ?? false;
    if (!_hasArrived) {
      _hasArrived = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _session.media.sounds.arrived();
      });
    }
  }

  // Whether the first layout asked where the chat was opened to go.
  bool _hasArrived = false;

  @override
  void dispose() {
    // Unless the chat's next layout is there already.
    final reactions = _session.reactions;
    if (reactions.visibleBand == _visibleBand) {
      reactions
        ..visibleBand = null
        ..isArriving = null;
    }
    _preview?.removeListener(_onPreviewChanged);
    _flightLink.dispose();
    _previewing.dispose();
    super.dispose();
  }

  ComposerSession get _input => _session.composer.input;

  ChatSelectionController get _selection => _session.viewport.selection;

  // What the header calls the chat.
  String get _title => widget.title ?? context.l10n.chatFallbackTitle;

  // The preview ended: the expand starts. The card snaps to the window in
  // the next frame, and the composer (laid out offstage until now, so its
  // extent is known) and the back come in with it, in the same frame, under
  // the card's bounce: the composer's room is reserved in that frame and
  // the chat relayouts as the full chat at once; nothing settles after.
  // Its rows keep their distance to the band's bottom edge, which moves up
  // from the preview's gap over the card's edge to the composer's top
  // (`ChatViewportInsets.previewGap`), as a list laid out from its
  // bottom does when its box grows and its bottom padding with it: at the
  // tail the viewport keeps them there itself; off it, the box's growth is
  // scrolled back ([PreviewExpandShift]).
  void _onPreviewChanged() {
    final preview = _preview;
    if (!mounted || preview == null || preview.value) return;
    if (!_previewing.value) return;
    if (_session.viewport.scroll.isAtTail.value) return;
    final object = _history.currentContext?.findRenderObject();
    if (object case final RenderBox box when box.attached && box.hasSize) {
      final shift = PreviewExpandShift.of(
        card: MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        ),
        window: MediaQuery.sizeOf(context),
      );
      if (shift != 0) _session.viewport.scroll.scrollBy(shift);
    }
  }

  /// Stable per-state tear-off — same reference for the widget's lifetime,
  /// so the viewport's skip-rebuild cache stays warm across parent rebuilds.
  /// Sender-run chrome comes from viewport [MessageRunLayout], not ad-hoc
  /// neighbor walks here.
  // In a preview a row takes no gesture (a tap, a long press, a double tap,
  // a link, a media cell): the viewport under it still scrolls, and the tap
  // goes to the preview's card.
  Widget _buildMessage(
    BuildContext context,
    int id,
    IChatMessage? message,
    ChatMessageStatus status,
    MessageRunLayout runLayout,
  ) => ValueListenableBuilder<bool>(
    valueListenable: _previewing,
    builder: (context, previewing, row) =>
        IgnorePointer(ignoring: previewing, child: row),
    child: MessageBubble.orSkeleton(
      message,
      runLayout: runLayout,
      isOutgoing: message != null && _session.messages.isSelf(message),
      selection: _selection,
      host: _session.bodies.host,
      delivery: _session.messages.delivery,
      onAvatarTap: _session.commands.openSender,
      onSenderTap: _session.commands.openSender,
    ),
  );

  Future<void> _presentMenu(ChatMessageMenuRequest request) =>
      _session.commands.presentMenu(context, request);

  bool _takesLongPress(ChatMessageMenuRequest request) =>
      _session.commands.takesLongPress(context, request);

  Widget _buildChunkError(
    BuildContext context,
    ChatChunkErrorDetails details,
  ) => ChunkErrorTile(
    firstId: details.firstId,
    lastId: details.lastId,
    attempt: details.attempt,
    onRetry: details.retry,
  );

  Widget _buildEmpty(BuildContext context) => const ChatEmptyState();

  Widget _buildUnreadSeparator(BuildContext context) => const UnreadSeparator();

  Widget _buildInitialSkeleton(BuildContext context) => const ChatSkeleton();

  @override
  Widget build(BuildContext context) {
    final chat = _buildChat(context);
    final attach = _session.composer.attach;
    final drop = attach.dropSource;
    if (drop == null) return chat;
    // Desktop and web: files dragged over the chat open (or add to) the
    // confirm box, by the card they are dropped on.
    final composer = _session.composer;
    final rights = _session.rights.host;
    return ListenableBuilder(
      listenable: Listenable.merge([
        ValueListenableBridge(rights.capabilities),
        _input.editing,
        attach.boxOpen,
      ]),
      builder: (context, child) => AttachDropOverlay(
        source: drop,
        policy: attach.policy,
        zones: ChatDropZones.of(
          attach.policy,
          capabilities: rights.value,
          isEditing: _input.editing.value != null,
          isBoxOpen: attach.boxOpen.value,
        ),
        maxFileBytes: rights.value.limits.fileSize,
        onDrop: (files, zone) => unawaited(
          composer.takeDropped(context, files, asFiles: zone.meaning.asFiles),
        ),
        onRefused: attach.boxOpen.value
            ? null
            : (reason, _) => composer.refuseDropped(reason),
        // Files let go on the chat's row open the box as the user last sent.
        child: ChatDroppedFilesReceiver(
          onFiles: (context, files) =>
              unawaited(composer.takeDropped(context, files, asFiles: null)),
          onRefused: composer.refuseDropped,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      child: chat,
    );
  }

  Widget _buildChat(BuildContext context) {
    final chatScrollTheme = ChatScrollTheme.of(context);
    final messageTheme = chatScrollTheme.message;
    final search = _session.search.controller;
    final mobilePanel = _input.panelInKeyboardPlace;

    // In a preview the back is the preview's own: the chat claims none
    // (it would see the list's route under the card).
    return ChatBackScope(
      leaves: () => _previewing.value || _backLeaves,
      onBack: () {
        if (!_previewing.value) _runBack(ChatBackTrigger.system);
      },
      // The user's message corners (the settings), as they move.
      child: ValueListenableBuilder<int>(
        valueListenable: widget.dependencies.stores.messages.corners.value,
        builder: (context, corners, child) => ChatScrollTheme(
          data: chatScrollTheme.copyWith(
            message: (messageTheme ?? ChatMessageThemeData.fallback).copyWith(
              bubbleRadius: corners.toDouble(),
            ),
          ),
          child: child!,
        ),
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarContrastEnforced: false,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.light,
            systemStatusBarContrastEnforced: false,
          ),
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: ChatSurface(
              // Above the chat, the composer and the panel: the copy
              // shortcut reaches here from any one's focus. The
              // composer's own copy sits below and wins when it has a
              // selection; otherwise its action is disabled and the
              // intent comes up to this one.
              child: Actions(
                actions: <Type, Action<Intent>>{
                  CopySelectionTextIntent: _CopySelectedAction(
                    selection: _selection,
                    onCopy: _session.commands.copySelected,
                  ),
                },
                // Every scroll key has an owner (ADR 012, desktop key
                // routing): the field keeps those it edits with, the
                // panel under the mouse takes the rest, else the chat.
                // On a desktop nobody is left with the focus: the router
                // takes it when the field is left.
                // The field is that fallback: it has the focus when the
                // chat shows and keeps it while the history is clicked;
                // with messages selected the history holds the keys (the
                // router's own node, under the copy action).
                child: ViewportScrollRouter(
                  holdsFocus: switch (AppPlatformPolicy.current()) {
                    AppPlatformPolicy$Desktop() => true,
                    _ => false,
                  },
                  focusFallback: () =>
                      _previewing.value ||
                          _selection.isSelectionMode ||
                          _selection.isTextSelectionActive
                      ? null
                      : _input.composer.focusNode,
                  refocusOn: _selection,
                  child: _buildScreenBody(
                    search: search,
                    mobilePanel: mobilePanel,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The chat region with its bulletins, and the popup or docked panel over
  /// it.
  Widget _buildScreenBody({
    required ChatSearchController search,
    required bool mobilePanel,
  }) {
    final input = _input;
    final insets = input.insets;
    return GlassSourceScope(
      child: Stack(
        key: _presentationSpace,
        children: <Widget>[
          // A docked panel takes width from the chat region; the
          // popup and the dock draw above it.
          Positioned.fill(
            child: ValueListenableBuilder<double>(
              valueListenable: insets.inlineEnd,
              builder: (context, inlineEnd, child) => Padding(
                padding: EdgeInsetsDirectional.only(end: inlineEnd),
                child: child,
              ),
              // The bulletins over the chat, above the
              // composer and its keyboard or panel. They sit
              // at the chat's bottom padding on the frame it
              // changes, so they move with the composer.
              child: ChromeIconScope(
                icons: const {
                  ...ChatBulletins.icons,
                  ...ChatSaveFeedback.icons,
                },
                child: BulletinHost(
                  controller: _session.feedback.bulletins,
                  obstruction: _session.composer.bulletinObstruction,
                  tracksObstruction: true,
                  builders: _session.feedback.builders,
                  child: ChatRecordLayer(
                    recording: _session.composer.recording,
                    enabled: !_previewing.value,
                    platform: widget.dependencies.playback.platform,
                    input: ComposerRecordInput(_input),
                    child: _buildChatRegion(
                      search: search,
                      mobilePanel: mobilePanel,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (!mobilePanel)
            Positioned.fill(
              child: PanelPresentationView(controller: input.presentation),
            ),
        ],
      ),
    );
  }

  /// Where the chat shows its messages now, for the viewer's flight: the
  /// list's box less what it reserves for the header and the composer, in
  /// global coordinates as drawn (a viewer's zoom of the whole screen
  /// included). Null while the list is not laid out.
  Rect? _visibleBand() {
    final object = _history.currentContext?.findRenderObject();
    if (object case final RenderBox box when box.attached && box.hasSize) {
      final insets = _input.insets;
      final top = insets.topPadding.value;
      final bottom = box.size.height - insets.bottomPadding.value;
      final band = Rect.fromLTRB(
        0,
        top,
        box.size.width,
        bottom < top ? top : bottom,
      );
      return MatrixUtils.transformRect(box.getTransformTo(null), band);
    }
    return null;
  }

  /// On a desktop a click in the history is inside the composer's field for
  /// its focus: the history never takes the focus from the field, and typing
  /// goes on after it. A text or
  /// message selection the press starts moves the keys as the scroll
  /// router says (ADR 012, desktop key routing). On touch a tap on the
  /// history lets the field go, and the soft keyboard with it.
  Widget _historyKeepsField(Widget history) =>
      switch (AppPlatformPolicy.current()) {
        AppPlatformPolicy$Desktop() => TextFieldTapRegion(child: history),
        _ => history,
      };

  /// [history] with the media viewer's flight layer over it: in the glass
  /// source and under the bars, so the header and the composer cover the
  /// flying picture, their glass blurring it, as they cover the cell.
  Widget _withFlightLayer(Widget history) => Stack(
    fit: StackFit.expand,
    children: [
      history,
      ViewerFlightLayer(link: _flightLink),
    ],
  );

  /// [history] with the words of its voices, where something hears them.
  Widget _withTranscripts(Widget history) =>
      switch (_session.media.transcripts) {
        final transcripts? => MediaTranscriptsScope(
          transcripts: transcripts,
          child: history,
        ),
        null => history,
      };

  /// [history] with the reactions over it: those on their way to their chips,
  /// and the quick reaction's control beside a message under the pointer.
  Widget _withReactions(Widget history) {
    final insets = _input.insets;
    final binding = _session.reactions.binding;
    return ReactionFlightOverlay(
      flight: _session.reactions.flight,
      personBuilder: ChatReactorPeople(binding, context.l10n).picture,
      child: ValueListenableBuilder(
        valueListenable:
            widget.dependencies.stores.messages.quickReaction.control.value,
        builder: (context, shown, history) => QuickReactionLayer(
          controller: _session.commands.quickReactionControl,
          set: binding.set,
          enabled: shown,
          covered: () => EdgeInsets.only(
            top: insets.topPadding.value,
            bottom: insets.bottomPadding.value,
          ),
          child: history!,
        ),
        child: history,
      ),
    );
  }

  /// The chat, its chrome and the composer, in the box the docked panel
  /// leaves.
  Widget _buildChatRegion({
    required ChatSearchController search,
    required bool mobilePanel,
  }) {
    final input = _input;
    final insets = input.insets;
    final previewing = _previewing.value;
    return ChatViewerStageScope(
      stage: _viewerStage,
      child: ChatSoundBars(
        playback: widget.dependencies.playback,
        insets: insets,
        shown: !previewing,
        builder: (context, bar) => Stack(
          children: <Widget>[
            // Chat fills the screen; the composer is stacked over its bottom.
            Positioned.fill(
              key: _history,
              child: _withReactions(
                GlassSource(
                  child: _withFlightLayer(
                    ChatWallpaperLayer(
                      child: MarkdownPainterCacheScope(
                        cache: _session.viewport.bodyPainters,
                        child: BodyPrefill(
                          cache: _session.viewport.bodyPainters,
                          controller: _session.viewport.scroll,
                          dataSource: _session.chat.source,
                          selection: _selection,
                          isOutgoing: _session.messages.isSelf,
                          embedResolver: _session.bodies.host.embedResolver,
                          child: MessageMediaStateScope(
                            state: _session.media.state,
                            child: MediaItemPlaybackScope(
                              playback: _session.media.sounds.items,
                              child: _withTranscripts(
                                _historyKeepsField(
                                  ChatKeyboardShortcuts(
                                    controller: _session.viewport.scroll,
                                    selectionController: _selection,
                                    reverse: true,
                                    preserveExternalFocus: true,
                                    // A fresh outgoing row appears as its platform does.
                                    child: RowEntranceScope(
                                      atBottom: () => _session
                                          .viewport
                                          .scroll
                                          .isAtTail
                                          .value,
                                      // The list alone, under the bars: the part a
                                      // viewer's policy may scale as content.
                                      builder: (context, rowSlide) => SendFlightScope(
                                        scroll: _session.viewport.scroll,
                                        rowSlide: rowSlide,
                                        child: ViewerBackdropZoom(
                                          layer: ViewerBackdropLayer.content,
                                          child: ChatScrollView(
                                            reverse: true,
                                            rowSlide: rowSlide,
                                            dataSource: _session.chat.source,
                                            controller:
                                                _session.viewport.scroll,
                                            selectionController: _selection,
                                            onIdleMessageTap: previewing
                                                ? null
                                                : _presentMenu,
                                            onSecondaryMessageTap: previewing
                                                ? null
                                                : _presentMenu,
                                            onMessageLongPress: previewing
                                                ? null
                                                : _takesLongPress,
                                            hasDoublePress: _session
                                                .commands
                                                .hasDoublePress,
                                            onDoublePress: previewing
                                                ? null
                                                : _session.commands.pressTwice,
                                            isSelfMessage:
                                                _session.messages.isSelf,
                                            selfInsertFollow:
                                                OutgoingMotion.appearanceOf(
                                                  context,
                                                ).follow,
                                            bottomPadding: insets.bottomPadding,
                                            topPadding: insets.topPadding,
                                            messageBuilder: _buildMessage,
                                            chunkErrorBuilder: _buildChunkError,
                                            emptyBuilder: _buildEmpty,
                                            loadingBuilder:
                                                _buildInitialSkeleton,
                                            scrollActivityTiming:
                                                const ChatScrollActivityTiming(),
                                            dayHeaderDelegate:
                                                const ChatPushingDayHeader(),
                                            dateSeparatorBuilder:
                                                (context, bucket, date) =>
                                                    DateSeparator(date: date),
                                            unreadBoundary:
                                                _session.reading.boundary,
                                            unreadSeparatorBuilder:
                                                _buildUnreadSeparator,
                                            senderRunLayout:
                                                UnreadBoundarySenderRunLayout(
                                                  boundary:
                                                      _session.reading.boundary,
                                                  delegate:
                                                      StandaloneSenderRunLayout(
                                                        standsAlone: _session
                                                            .media
                                                            .sounds
                                                            .isLine,
                                                        changes: _session
                                                            .media
                                                            .sounds
                                                            .openedChanges,
                                                      ),
                                                ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            ChatFloatArea(
              playback: widget.dependencies.playback,
              insets: insets,
            ),
            // Side controls — page-down + search up/down share one stack.
            _ChatSideControlsHost(
              pageDownShown: _session.reading.pageDownShown,
              pageDownCounted: _session.reading.pageDownCounted,
              unreadReactions: _session.reactions.unread,
              previewing: _previewing,
              bottomInset: insets.bottomPadding,
              onSearchStep: _session.search.controller.step,
              pageDown: ChatScrollToBottomButton(
                embedded: true,
                controller: _session.reading.pageDown,
              ),
            ),
            // Soft fade over chat in the chrome zone. Under the composer so the
            // panel is not washed, and outside the glass source so the island
            // frosts the chat and not this wash. None in a preview: there is no
            // composer to fade under. Each slot keeps its place in the stack
            // (an empty positioned box in a preview: a box that is not
            // positioned would size the stack to itself), so expanding keeps
            // the others' state.
            if (previewing)
              const _EmptySlot()
            else
              ValueListenableBuilder<double>(
                valueListenable: insets.bottomPadding,
                builder: (context, zoneHeight, _) {
                  if (zoneHeight <= 0) return const SizedBox.shrink();
                  return Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: zoneHeight,
                    child: ComposerBottomFade(
                      zoneHeight: zoneHeight,
                      color: ChromeThemeScope.composerOf(context).contentFade,
                    ),
                  );
                },
              ),
            // Soft fade over the chat under the header, in a preview too: the
            // header's band and one more, ramping out over its last 48.
            ValueListenableBuilder<double>(
              valueListenable: insets.topPadding,
              builder: (context, top, _) => Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: top + 1,
                child: ChatTopFade(zoneHeight: top + 1),
              ),
            ),
            // What plays, under the header; a preview shows none.
            bar,
            // The chat's header: back, the chat with its subtitle (the
            // connection's status while the app is not online), search and the
            // more-options menu; the search field while searching, the count
            // and the actions on them while messages are selected.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              // Its subtitle counts the members, which the server may say later.
              child: ListenableBuilder(
                listenable: _session.chat.facts,
                builder: (context, _) => previewing
                    ? ChatHeader.preview(
                        title: _title,
                        subtitle: _headerSubtitle,
                        subtitleLine: _presenceSubtitle(),
                        status: widget.dependencies.account.connection.status,
                        chat: _session.chat.chatId,
                      )
                    : ChatHeader(
                        controller: _session.header.controller,
                        title: _title,
                        subtitle: _headerSubtitle,
                        subtitleLine: _presenceSubtitle(),
                        status: widget.dependencies.account.connection.status,
                        chat: _session.chat.chatId,
                        commands: _headerCommands,
                        // A chat that was a preview is pushed over the list once
                        // the card's bounce is over, but it is the full chat
                        // from the expand's start: its back shows with the
                        // composer, not with the route.
                        backInChat:
                            _preview != null ||
                            (ModalRoute.of(context)?.impliesAppBarDismissal ??
                                false),
                        searchField: const ChatSearchField(),
                        menu: _headerMenu(),
                        selectionCapHits: _selection.capHits,
                      ),
              ),
            ),
            // Over the chat and its header, under the composer: what records is
            // over what goes dark.
            ChatRecordPicture(covered: insets.bottomPadding),
            // Bottom chrome. Insets math:
            //   bottomPadding = composer extent + presentation occupancy.bottom
            // The occupancy holds the live soft keyboard or the panel, whichever
            // is taller, bottom safe area included; the composer's own pad is
            // the part of the band the occupancy has not covered.
            // In a preview the composer is laid out offstage (not painted, no
            // input, no focus, no tickers) and the viewport keeps no room for
            // it (only the preview's gap): its extent is known, so the expand
            // reserves its true room in
            // the frame the card snaps, and no row moves a frame later.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Offstage(
                offstage: previewing,
                child: TickerMode(
                  enabled: !previewing,
                  child: ExcludeFocus(
                    excluding: previewing,
                    child: ChatRecordBox(
                      child: ChatBottomChrome(
                        input: input,
                        selection: _selection,
                        islandKey: _composerGlassKey,
                        anchorSpace: _presentationSpace,
                        bulletins: _session.feedback.bulletins,
                        onAttachPressed: () =>
                            unawaited(_session.composer.attach.open(context)),
                        onVoicePressed: () =>
                            _session.feedback.showNotBuilt(NotBuilt.voice),
                        mediaEdit: _session.composer.mediaEdit,
                        onOpenMessage: _session.commands.showMessage,
                        onEditLast: AppPlatformPolicy.current().arrowUpEditsLast
                            ? _session.commands.editLast
                            : null,
                        searching: search.select((s) => !s.isClosed),
                        searchPanel: const ChatSearchPanel(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One back from [trigger]: closes the chat's innermost layer, or leaves
  /// the chat; returns whether it left.
  ///
  /// A recording is asked about before the chat is left.
  bool _runBack(ChatBackTrigger trigger) {
    if (_session.composer.recording case final recording?
        when recording.holds &&
            ChatBackPolicy.resolve(_backSurfaces.state, trigger) ==
                ChatBackStep.leave) {
      unawaited(_leaveRecording(recording));
      return false;
    }
    return ChatBackLadder(_backSurfaces).run(trigger);
  }

  Future<void> _leaveRecording(ChatRecording recording) async {
    if (await recording.letGo() && mounted) _backSurfaces.leave();
  }

  /// Whether the system's back would leave the chat now: none of its layers
  /// is open to close first, and there is a page under it.
  bool get _backLeaves =>
      !(ModalRoute.of(context)?.isFirst ?? true) &&
      !(_session.composer.recording?.holds ?? false) &&
      ChatBackPolicy.resolve(_backSurfaces.state, ChatBackTrigger.system) ==
          ChatBackStep.leave;

  ChatBackSurfaces$Screen get _backSurfaces => ChatBackSurfaces$Screen(
    context: context,
    session: _session,
    softKeyboard: widget.softKeyboard,
    optionsMenuOpen: _session.header.isMenuOpen,
  );

  // What the header's buttons do here.
  late final ChatHeaderCommands _headerCommands = _HeaderCommands(this);

  /// What the header says under the chat's name while online, where the
  /// account's presence says nothing: a line of its [ChatDeliveryKind]; none
  /// for a group or channel whose server counts no members.
  String? get _headerSubtitle {
    final l10n = context.l10n;
    final count = _session.chat.facts.value.facts.memberCount;
    return switch ((widget.kind, count)) {
      (ChatDeliveryKind.privateChat, _) => l10n.presenceLastSeenRecently,
      (ChatDeliveryKind.group, final count?) => l10n.presenceMembers(count),
      (ChatDeliveryKind.channel, final count?) => l10n.chatSubscribers(count),
      _ => null,
    };
  }

  /// The header's subtitle over the account's presence: a send action, the
  /// peer's status, the group's members online; null without presence.
  Widget? _presenceSubtitle() {
    final account = widget.dependencies.account;
    if (account is! Account$Synced) return null;
    final presence = account.presence;
    if (presence == null) return null;
    final chat = _session.chat.chatId;
    return ChatPresenceSubtitle(
      presence: presence.presence,
      chat: chat,
      kind: widget.kind.chatKind,
      peer: presence.peerOf(chat),
      saved: widget.kind == ChatDeliveryKind.savedMessages,
      // A direct chat whose peer is not known yet says nothing rather
      // than a guess.
      fallback: switch (widget.kind) {
        ChatDeliveryKind.privateChat => null,
        _ => _headerSubtitle,
      },
      connection: account.connection.status,
      motion: AppPlatformPolicy.current().statusLineMotion,
    );
  }

  /// The rows of the header's more-options menu.
  List<ChromeMenuEntry> _headerMenu() {
    final dependencies = widget.dependencies;
    return [
      if (_session.debugTools case final debug? when debug.tools.isNotEmpty)
        ChromeMenuEntry.action(
          id: 'debug',
          icon: const Icon(Icons.bug_report_outlined),
          label: context.l10n.pageDebugTools,
          onSelected: () => unawaited(debug.show(context)),
        ),
      // The notes to oneself notify of nothing.
      if (dependencies.notifications case NotificationsGroup$Synced(
        :final soundPickers,
      ) when widget.kind != ChatDeliveryKind.savedMessages)
        ChromeMenuEntry.action(
          id: 'sound',
          icon: const ChromeIcon(ChromeIconId.unmute),
          label: context.l10n.soundPickerTitle,
          onSelected: () => unawaited(
            soundPickers.open(
              context,
              SoundPickerScope.chat(_session.chat.chatId, widget.kind.chatKind),
              name: _title,
            ),
          ),
        ),
      ChromeMenuEntry.action(
        id: 'settings',
        icon: const ChromeIcon(ChromeIconId.settings),
        label: context.l10n.pageSettings,
        onSelected: () => unawaited(
          AppNavigator.push(
            context,
            SettingsPage.routeOf(
              SettingsGroups(
                messages: dependencies.stores.messages,
                lastSeen: dependencies.account.lastSeen,
                data: DataSettingsGroup(journal: dependencies.journal),
                clipboard: dependencies.composer.clipboard,
                pictures: PicturesSettingsGroup(
                  pictures: dependencies.pictures,
                  name: dependencies.account.backend.session.user?.name ?? '',
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }
}

/// Search up/down + page-down chrome driven by [ChatSearchController].
class _ChatSideControlsHost extends StatelessWidget {
  const _ChatSideControlsHost({
    required this.pageDownShown,
    required this.bottomInset,
    required this.pageDown,
    required this.onSearchStep,
    required this.pageDownCounted,
    required this.unreadReactions,
    required this.previewing,
  });

  /// Whether the page-down is on screen: heard here and not by the layout,
  /// which would rebuild every mounted row in the frame of a scroll.
  final ValueListenable<bool> pageDownShown;
  final ValueListenable<double> bottomInset;
  final Widget pageDown;
  final void Function({required bool towardOlder}) onSearchStep;

  /// Whether the page-down has a number on its badge.
  final ValueListenable<bool> pageDownCounted;

  /// The chat's unread reactions; null for a chat without a count.
  final UnreadReactionsController? unreadReactions;

  /// Hides the unread reactions: a preview reads nothing.
  final ValueListenable<bool> previewing;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      unreadReactions,
      pageDownCounted,
      previewing,
    ]),
    builder: (context, _) => _bar(context),
  );

  Widget _bar(BuildContext context) {
    final search = context.controllerOf<ChatSearchController>();
    return ValueListenableBuilder(
      valueListenable: search.select(
        (s) => (
          searching: !s.isClosed,
          hitCount: s.maybeMap(
            populated: (p) => p.hits.length,
            orElse: () => 0,
          ),
          index: s.maybeMap(populated: (p) => p.index, orElse: () => 0),
        ),
        (prev, next) => prev != next,
      ),
      builder: (context, slice, _) => ValueListenableBuilder<bool>(
        valueListenable: pageDownShown,
        builder: (context, pageDownVisible, _) => ChatSideControlsBar(
          searching: slice.searching,
          pageDownVisible: pageDownVisible,
          pageDownHasBadge: pageDownCounted.value,
          reactionsVisible:
              !previewing.value && (unreadReactions?.state.data.count ?? 0) > 0,
          reactions: switch (unreadReactions) {
            final reactions? => UnreadReactionsControl(
              controller: reactions,
              badgeColor: SideControlTokens.counter,
              badgeTextColor: SideControlTokens.onCounter,
              iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            null => null,
          },
          bottomInset: bottomInset,
          onSearchUp: () => onSearchStep(towardOlder: true),
          onSearchDown: () => onSearchStep(towardOlder: false),
          searchHitCount: slice.hitCount,
          searchUpEnabled: slice.index > 0,
          searchDownEnabled:
              slice.hitCount > 0 && slice.index < slice.hitCount - 1,
          // In a preview the page-down keeps its taps: a press on it
          // scrolls the chat, it does not open the chat fully.
          pageDown: PeekKeepsTap(child: pageDown),
        ),
      ),
    );
  }
}

/// The copy shortcut ([CopySelectionTextIntent]) over the chat: it copies
/// what is selected, the messages or the text range, through the same path as
/// the selection bar's Copy.
///
/// Disabled with nothing selected, so a focused field's own copy (or the
/// platform's) is left alone, and for a cut, which copies nothing out of a
/// chat.
class _CopySelectedAction extends Action<CopySelectionTextIntent> {
  _CopySelectedAction({required this.selection, required this.onCopy});

  final ChatSelectionController selection;
  final VoidCallback onCopy;

  @override
  bool isEnabled(CopySelectionTextIntent intent) =>
      !intent.collapseSelection &&
      (selection.isSelectionMode || selection.isTextSelectionActive);

  @override
  Object? invoke(CopySelectionTextIntent intent) {
    onCopy();
    return null;
  }
}

/// A slot of the chat region's stack that shows nothing (a preview's
/// composer and fade): positioned, so the stack keeps sizing to its box.
class _EmptySlot extends StatelessWidget {
  const _EmptySlot();

  @override
  Widget build(BuildContext context) =>
      const Positioned(left: 0, top: 0, child: SizedBox.shrink());
}

/// The header's buttons, over the screen that has the route to leave.
final class _HeaderCommands implements ChatHeaderCommands {
  const _HeaderCommands(this._screen);

  final _ChatLayoutState _screen;

  @override
  Future<bool> back() async => _screen._runBack(ChatBackTrigger.header);

  @override
  void openSearch() => _screen._session.search.controller.open();

  @override
  void onMenu({required bool open}) =>
      _screen._session.header.isMenuOpen = open;
}
