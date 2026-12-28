import 'dart:async';

import 'package:bulletins/bulletins.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/common/widget/listen_value_builder.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/chat_record_layer.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_suggestion_bar.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/chat_media_edit.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/chat_edit_strings.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/chat_edit_picture.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide RichText;

/// The chat's composer island: a [ComposerView] over the chat's
/// [ComposerSession].
///
/// Hidden while a message selection is active under a touch selection policy
/// (the actions live on the selection app bar, not on a morph of this
/// island), and starting one leaves edit mode. Under the desktop policy the
/// composer stays, draft and edit included: the actions are on the selection
/// bar at the top, and the field takes nothing from them. Either way starting a selection
/// takes focus away from the field. Builds the [ComposerSpec] of the moment from the
/// input set and the strings of the chrome, and on platforms with an anchored
/// popup reports where the island is so the popup can sit on it.
class ChatComposer extends StatefulWidget {
  /// The composer of [input].
  const ChatComposer({
    required this.input,
    required this.selection,
    required this.islandKey,
    this.anchorSpace,
    this.bulletins,
    this.onAttachPressed,
    this.onVoicePressed,
    this.mediaEdit,
    this.onOpenMessage,
    this.onEditLast,
    super.key,
  });

  /// The chat's input set.
  final ComposerSession input;

  /// When a selection is active the island is hidden, unless the selection's
  /// policy is the desktop one.
  final ChatSelectionController selection;

  /// Key of the glass island, for the bottom fade's cutout.
  final GlobalKey islandKey;

  /// The box whose coordinates the popup's anchor is reported in, when the
  /// presentation is an anchored popup. Null reports nothing.
  final GlobalKey? anchorSpace;

  /// The chat's bulletins, where the offer to apply formatting shows; null
  /// shows no offer.
  final BulletinController? bulletins;

  /// Attach button.
  final VoidCallback? onAttachPressed;

  /// What of the edited message's media may change, and the entries' ways:
  /// null offers the text alone.
  final ChatMediaEdit? mediaEdit;

  /// Shows a message in the chat: where a press on the bar of its edit goes.
  final ValueChanged<int>? onOpenMessage;

  /// The up arrow in an empty field: true when it was taken. Null leaves the
  /// key to the field.
  final bool Function()? onEditLast;

  /// The voice button while the composer is empty.
  final VoidCallback? onVoicePressed;

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  var _selectionMode = false;
  var _anchorWatched = false;
  BulletinHandle? _offer;

  ComposerSession get _input => widget.input;

  @override
  void initState() {
    super.initState();
    _selectionMode = widget.selection.isSelectionMode;
    widget.selection.addListener(_onSelectionChanged);
    widget.input.formatOffer.addListener(_onFormatOffer);
    _watchAnchor();
  }

  @override
  void didUpdateWidget(ChatComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.selection, widget.selection)) {
      oldWidget.selection.removeListener(_onSelectionChanged);
      widget.selection.addListener(_onSelectionChanged);
      _onSelectionChanged();
    }
  }

  @override
  void dispose() {
    widget.selection.removeListener(_onSelectionChanged);
    widget.input.formatOffer.removeListener(_onFormatOffer);
    _closeOfferAfterTeardown();
    super.dispose();
  }

  // --- Apply-formatting offer -----------------------------------------------

  // The input set owns the offer (its lifetime and its end on any edit); this
  // only shows it, as a bulletin with no timeout of its own, so that the
  // set's is the one that ends it.
  void _onFormatOffer() {
    if (widget.input.formatOffer.value == null) {
      _closeOffer();
      return;
    }
    final bulletins = widget.bulletins;
    if (bulletins == null) return;
    _closeOffer();
    final offer = bulletins.show(
      ChatBulletins.formatOffer(
        ChatBulletinStrings.of(context.l10n),
        onApply: widget.input.applyFormatOffer,
      ),
    );
    _offer = offer;
    offer.closed.then((_) {
      // Closed by the user (swiped away) or by another bulletin, not by the
      // set ending the offer.
      if (!identical(_offer, offer)) return;
      _offer = null;
      widget.input.dismissFormatOffer();
    }).ignore();
  }

  void _closeOffer() {
    final offer = _offer;
    _offer = null;
    offer?.dismiss();
  }

  // The bulletin host above is being torn down with the screen: a dismiss
  // now would rebuild a deactivated host. A frame later the host either
  // lives on (the offer goes) or is gone, and took the offer with it.
  void _closeOfferAfterTeardown() {
    final offer = _offer;
    _offer = null;
    if (offer == null) return;
    SchedulerBinding.instance.addPostFrameCallback((_) => offer.dismiss());
  }

  // Whether a message selection takes the island away: on touch, where the
  // selection bar stands in for the composer; not on desktop.
  bool get _hidesForSelection => switch (widget.selection.selectionPolicy) {
    ChatSelectionPolicy$Desktop() => false,
    ChatSelectionPolicy$Mobile() || ChatSelectionPolicy$TextOnly() => true,
  };

  void _onSelectionChanged() {
    final mode = widget.selection.isSelectionMode;
    if (mode == _selectionMode) return;
    if (mode) {
      if (_hidesForSelection) _input.cancelEdit();
      _input.composer.unfocus();
    }
    setState(() => _selectionMode = mode);
  }

  bool get _hidden => _selectionMode && _hidesForSelection;

  // --- Popup anchor ---------------------------------------------------------

  // The island moves without this widget rebuilding: a dock that comes or
  // goes pads the chat region around it, the window resizes, the composer
  // grows. So its place is read after every frame and reported when it
  // changed (the controller ignores an equal one). A post-frame callback
  // schedules no frame, so an idle screen costs nothing.
  void _watchAnchor() {
    if (_anchorWatched) return;
    _anchorWatched = true;
    SchedulerBinding.instance.addPostFrameCallback(_onAnchorFrame);
  }

  void _onAnchorFrame(Duration _) {
    if (!mounted) {
      _anchorWatched = false;
      return;
    }
    if (widget.anchorSpace != null && !_hidden) _reportAnchor();
    SchedulerBinding.instance.addPostFrameCallback(_onAnchorFrame);
  }

  void _reportAnchor() {
    final island = widget.islandKey.currentContext?.findRenderObject();
    final space = widget.anchorSpace?.currentContext?.findRenderObject();
    if (island is! RenderBox ||
        space is! RenderBox ||
        !island.attached ||
        !space.attached) {
      return;
    }
    final origin = island.localToGlobal(Offset.zero, ancestor: space);
    _input.anchorTo(origin & island.size);
  }

  // The field has the arrow first where it holds text; in an empty one there
  // is nowhere for the caret to go.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final onEditLast = widget.onEditLast;
    final keyboard = HardwareKeyboard.instance;
    if (onEditLast == null ||
        event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.arrowUp ||
        keyboard.isShiftPressed ||
        keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        !_input.composer.hasFocus ||
        _input.composer.text.text.isNotEmpty ||
        _input.editing.value != null) {
      return KeyEventResult.ignored;
    }
    return onEditLast() ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  // --- Build ----------------------------------------------------------------

  // The bar of an edit on this platform; null keeps the strip.
  static ComposerEditBarStyle? get _editBar =>
      ComposerEditBarStyle.forPlatform(defaultTargetPlatform, isWeb: kIsWeb);

  // The menu of the media under the edit. The field has the keys again after
  // it, as before it.
  Future<void> _openEditMenu(Offset at) async {
    final media = widget.mediaEdit;
    final offer = media?.offer.value;
    if (media == null || offer == null || !offer.hides) return;
    await ChromeMenu.show(
      context,
      anchor: at & const Size(1, 1),
      // From the pointer on, as a context menu.
      placement: const ChromeMenuPlacement(align: ChromeMenuAlign.start),
      look: const ChromeMenuLook.classic(),
      entries: [
        ChromeMenuEntry.action(
          id: 'edit-spoiler',
          label: ChromeStringsScope.attachOf(context).enableSpoiler,
          checked: offer.item?.spoiler ?? false,
          onSelected: media.toggleSpoiler,
        ),
      ],
    ).closed;
    if (mounted && _input.editing.value != null) {
      _input.composer.focusNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hidden) return const SizedBox.shrink();
    final strings = ChromeStringsScope.of(context);
    final composer = _input.composer;
    final inset = _input.composerSafeInset;
    final record = ChatRecordScope.maybeOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        composer.text,
        _input.editing,
        _input.busy,
        _input.leavingForKeyboard,
        _input.presentation.state,
        _input.shell.selectedPageId,
        _input.suggestions,
        ListenableBridge(_input.linkPreview.card),
        ?widget.mediaEdit?.offer,
        ?record?.changes,
      ]),
      builder: (context, _) {
        final hasText = composer.text.text.trim().isNotEmpty;
        final stock = ChatComposerSpec.of(
          strings: strings,
          editStrings: ChatEditStrings.of(context.l10n),
          editing: _input.editing.value,
          hasText: hasText,
          busy: _input.busy.value,
          messageLengthLimit: _input.specMessageLengthLimit,
          panelReplacesKeyboard: _input.panelReplacesKeyboard,
          panelDocked: _input.isPanelDocked,
          panelPlacement: _input.panelPlacement,
          wrapPanelToggle: _input.wrapPanelToggle,
          pageIcon: _input.pageIcon,
          onTogglePanel: _input.togglePanel,
          onSubmit: () => unawaited(_input.submit()),
          onAttach: widget.onAttachPressed ?? () {},
          onVoice: widget.onVoicePressed ?? () {},
          onCancelEdit: _input.cancelEdit,
          mediaEdit: widget.mediaEdit?.offer.value,
          onEditMedia: () => unawaited(widget.mediaEdit?.edit(context)),
          onReplaceMedia: () => unawaited(widget.mediaEdit?.replace(context)),
          onOpenMessage: widget.onOpenMessage,
          onEditMenu: (at) => unawaited(_openEditMenu(at)),
          editPicture: (item, {required label, onEdit}) => switch (_editBar) {
            final bar? => ChatEditPicture.of(
              item,
              side: bar.preview,
              label: label,
              onEdit: onEdit,
            ),
            null => null,
          },
          editBar: _editBar,
          suggestions: ChatSuggestions.header(
            _input.suggestions,
            onPick: composer.replaceQuery,
          ),
          linkPreview: switch (_input.linkPreview.card.value) {
            final card? => ComposerHeader.linkPreview(
              url: card.url,
              page: card.page,
              onOpen: (rect) => _input.draftOptions.open(context, rect),
              onHover: _input.draftOptions.hoverOf(context),
              onDismiss: _input.linkPreview.dismiss,
            ),
            null => null,
          },
          linkPrompt: _input.linkPrompt,
          backPriority: ComposerSession.claimBack,
        );
        final spec =
            record?.over(
              stock,
              primaryId: ChatComposerActions.primary,
              offered: !hasText && _input.editing.value == null,
              strings: strings.record!,
            ) ??
            stock;
        Widget view(double? safeAreaBottom) => _input.keepPopupOpenOver(
          Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: _onKey,
            child: ComposerView(
              controller: composer,
              spec: spec,
              panelResolver: record?.panelOf,
              wrapField: record?.wrapField,
              islandKey: widget.islandKey,
              onFieldTap: _input.onFieldTap,
              onFieldPointerDown: _input.onFieldPointerDown,
              onFieldPointerEnd: _input.onFieldPointerEnd,
              safeAreaBottom: safeAreaBottom,
              capabilities: _input.capabilities,
              accessAction: _input.accessAction,
            ),
          ),
        );
        // The keyboard presentation owns the bottom band while it is up; the
        // composer pads itself with what the occupancy has not covered yet.
        // Without one the composer keeps its default pad.
        return switch (inset) {
          final safeInset? => ListenValueBuilder<double>(
            listenable: safeInset,
            builder: (context, safe) => view(safe),
          ),
          null => view(null),
        };
      },
    );
  }
}
