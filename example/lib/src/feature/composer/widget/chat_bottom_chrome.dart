import 'dart:async';

import 'package:bulletins/bulletins.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/widget/listen_value_builder.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header_motion.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/chat_media_edit.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:panel_presentation/panel_presentation.dart';

/// The chat's bottom chrome: the composer and, under it, the room the panel
/// takes.
///
/// Where the panel replaces the soft keyboard (a mobile policy) the room is a
/// box as tall as the presentation's occupancy, which holds the soft keyboard
/// while it is up and the panel while it is, and the panel's view fills it.
/// Elsewhere the panel is a popup or a dock the screen draws over the chat,
/// the occupancy at the bottom is zero, and this widget only wraps the
/// composer in the actions Escape and the toggle shortcut need.
class ChatBottomChrome extends StatefulWidget {
  /// The bottom chrome of [input].
  const ChatBottomChrome({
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
    this.searching,
    this.searchPanel,
    super.key,
  });

  /// The chat's input set.
  final ComposerSession input;

  /// While a selection is active the composer is hidden on touch platforms.
  final ChatSelectionController selection;

  /// Key of the composer's glass island.
  final GlobalKey islandKey;

  /// The box the popup's anchor is reported in; null where there is no popup.
  final GlobalKey? anchorSpace;

  /// The chat's bulletins, for the composer's offer to apply formatting.
  final BulletinController? bulletins;

  /// Attach button.
  final VoidCallback? onAttachPressed;

  /// The voice button.
  final VoidCallback? onVoicePressed;

  /// What of the edited message's media may change; see
  /// [ChatComposer.mediaEdit].
  final ChatMediaEdit? mediaEdit;

  /// [ChatComposer.onOpenMessage].
  final ValueChanged<int>? onOpenMessage;

  /// The up arrow in an empty field; see [ChatComposer.onEditLast].
  final bool Function()? onEditLast;

  /// Whether the search is open: [searchPanel] takes the composer's place,
  /// the two cross-fading ([ChatHeaderMotion.searchPanel]). The composer
  /// stays laid out under it, its room in the chat kept.
  final ValueListenable<bool>? searching;

  /// What stands in the composer's place while [searching].
  final Widget? searchPanel;

  /// Whether the panel replaces the soft keyboard under [input]'s policy, in
  /// the window it was last told of.
  static bool replacesKeyboard(ComposerSession input) =>
      input.panelInKeyboardPlace;

  @override
  State<ChatBottomChrome> createState() => _ChatBottomChromeState();
}

class _ChatBottomChromeState extends State<ChatBottomChrome>
    with SingleTickerProviderStateMixin {
  late final AnimationController _$search;

  @override
  void initState() {
    super.initState();
    _$search = AnimationController(
      vsync: this,
      value: widget.searching?.value ?? false ? 1 : 0,
    );
    widget.searching?.addListener(_onSearching);
  }

  @override
  void didUpdateWidget(ChatBottomChrome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.searching, widget.searching)) {
      oldWidget.searching?.removeListener(_onSearching);
      widget.searching?.addListener(_onSearching);
      _onSearching();
    }
  }

  @override
  void dispose() {
    widget.searching?.removeListener(_onSearching);
    _$search.dispose();
    super.dispose();
  }

  void _onSearching() {
    _$search.duration = ChromeMotionScope.of(
      context,
    ).speed.scale(ChatHeaderMotion.searchPanel.duration);
    if (widget.searching?.value ?? false) {
      unawaited(_$search.forward());
    } else {
      unawaited(_$search.reverse());
    }
  }

  // The composer and the search panel, cross-fading: the composer stays
  // laid out (only hidden) so the chat keeps its room under the panel.
  Widget _withSearch(Widget composer) {
    final panel = widget.searchPanel;
    if (panel == null) return composer;
    final safeInset = widget.input.composerSafeInset;
    return AnimatedBuilder(
      animation: Listenable.merge([_$search, ?safeInset]),
      builder: (context, _) {
        final t = ChatHeaderMotion.searchPanel.curve.transform(_$search.value);
        // One shape whatever the fade, so the composer is never remounted
        // (its draft, its focus and its field stay).
        return Stack(
          alignment: Alignment.bottomCenter,
          children: [
            IgnorePointer(
              ignoring: t > 0,
              child: Opacity(opacity: 1 - t, child: composer),
            ),
            if (t > 0)
              Positioned(
                left: 0,
                right: 0,
                // On the composer's own pad: the part of the bottom band the
                // keyboard or the panel has not covered.
                bottom: switch (safeInset) {
                  final inset? => inset.value,
                  null => MediaQuery.viewPaddingOf(context).bottom,
                },
                child: IgnorePointer(
                  ignoring: _$search.status == AnimationStatus.reverse,
                  child: Opacity(opacity: t, child: panel),
                ),
              ),
          ],
        );
      },
    );
  }

  // Built once: the strategy keeps the shell mounted, and a frame of the
  // slot's motion rebuilds only the box around it.
  late final Widget _panelView = RepaintBoundary(
    child: PanelPresentationView(controller: widget.input.presentation),
  );

  @override
  Widget build(BuildContext context) {
    final input = widget.input;
    final replacesKeyboard = ChatBottomChrome.replacesKeyboard(input);
    final composer = ChatComposer(
      input: input,
      selection: widget.selection,
      islandKey: widget.islandKey,
      anchorSpace: replacesKeyboard ? null : widget.anchorSpace,
      bulletins: widget.bulletins,
      onAttachPressed: widget.onAttachPressed,
      onVoicePressed: widget.onVoicePressed,
      mediaEdit: widget.mediaEdit,
      onOpenMessage: widget.onOpenMessage,
      onEditLast: widget.onEditLast,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (replacesKeyboard)
          _withSearch(composer)
        else
          Shortcuts(
            shortcuts: AnchoredPopupShortcuts.standard,
            child: AnchoredPopupActions(
              controller: input.presentation,
              child: _withSearch(composer),
            ),
          ),
        if (replacesKeyboard)
          ListenValueBuilder<PanelOccupancy>(
            listenable: input.presentation.occupancy,
            builder: (context, occupancy) =>
                SizedBox(height: occupancy.bottom, child: _panelView),
          ),
      ],
    );
  }
}
