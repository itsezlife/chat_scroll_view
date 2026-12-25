import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_actions.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_appearance.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_column.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_config.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_item.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_page.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_picker.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_placement.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_presentation.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_reactions.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_scrim.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_slots.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_layout.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_pre_ime_back.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/overlay_back_button_listener.dart';
import 'package:content_model/content_model.dart' show Reaction;
import 'package:flutter/foundation.dart' show ValueListenable, clampDouble;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Full-screen message menu host (presentation chrome + reactions + actions).
///
/// [ChatMessageMenuPresentation.sheet] paints the dimmed scrim with one
/// undimmed hole: the message surface in its outline when the config has a
/// surface, otherwise the slot. [ChatMessageMenuPresentation.popup] uses a
/// transparent outside-dismiss layer only — no viewport dim and no slot
/// outline / lift. Session dismiss and result paths are shared.
class ChatMessageMenuHost extends StatefulWidget {
  /// Creates the host.
  const ChatMessageMenuHost({
    required this.config,
    required this.onResult,
    required this.onClosed,
    this.backButtonDispatcher,
    this.viewInsets = EdgeInsets.zero,
    super.key,
  });

  /// Presentation snapshot.
  final ChatMessageMenuPresentConfig config;

  /// Called as soon as the user chooses, dismisses, or presence aborts.
  ///
  /// Leave animation may still be running. [onClosed] runs after it.
  final ValueChanged<ChatMessageMenuResult?> onResult;

  /// Called after leave animation so the route can be removed.
  final VoidCallback onClosed;

  /// Host [Router] dispatcher captured outside the overlay entry.
  final BackButtonDispatcher? backButtonDispatcher;

  /// The screen's own insets. The menu keeps its place over a keyboard that
  /// comes and goes; the full picker, which has a field, follows it.
  final EdgeInsets viewInsets;

  @override
  State<ChatMessageMenuHost> createState() => _ChatMessageMenuHostState();
}

class _ChatMessageMenuHostState extends State<ChatMessageMenuHost>
    with TickerProviderStateMixin {
  final GlobalKey _menuKey = GlobalKey();
  final GlobalKey<ChatMessageMenuAppearanceState> _appearanceKey =
      GlobalKey<ChatMessageMenuAppearanceState>();

  late final ChatMessageMenuPages _pages = ChatMessageMenuPages(
    vsync: this,
    onClose: () => _close(null),
  );
  AnimationController? _scrim;
  late final ChatPreImeBackClaim _backClaim;
  Size _menuSize = const Size(220, 200);
  var _closing = false;

  /// The full picker, while it shows.
  ChatMessageMenuPicker? _picker;

  /// What the last full picker gave back to the strip.
  ChatMessageMenuReturn? _$returned;

  /// How much a pull has the strip grown over what is under it.
  final ValueNotifier<double> _stripGrown = ValueNotifier(0);

  /// How opaque the menu is under a phone's full picker.
  final ValueNotifier<double> _shown = ValueNotifier(1);

  /// Runs while the menu stays after a reaction was chosen.
  Timer? _$stay;

  @override
  void initState() {
    super.initState();
    switch (widget.config.presentation) {
      case ChatMessageMenuPresentation.sheet:
        _scrim = AnimationController(
          vsync: this,
          duration: ChatMessageMenuScrim.duration,
        )..forward();
      case ChatMessageMenuPresentation.popup:
        break;
    }
    _backClaim = ChatPreImeBackClaim.push(_onBackButtonPressed);
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
    final presence = widget.config.presence;
    if (presence != null && widget.config.isPresent != null) {
      presence.addListener(_onPresence);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureMenu();
      if (widget.config.presence != null && widget.config.isPresent != null) {
        _onPresence();
      }
    });
  }

  @override
  void dispose() {
    widget.config.presence?.removeListener(_onPresence);
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    _backClaim.pop();
    _$stay?.cancel();
    _scrim?.dispose();
    _picker?.dispose();
    _stripGrown.dispose();
    _shown.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _onPresence() {
    final isPresent = widget.config.isPresent;
    if (isPresent == null) return;
    if (!isPresent()) _close(null);
  }

  // Where the menu may be: the screen less its bars and margins.
  static Rect _roomOf(ChatMessageMenuPresentConfig config) => config.safePadding
      .copyWith(
        bottom: math.max(config.safePadding.bottom, config.keyboardHeight),
      )
      .deflateRect(Offset.zero & config.screenSize)
      .deflate(ChatMessageMenuPlacement.sheetScreenInset);

  // The strip and its gap, over the card.
  double get _besidesCard => widget.config.reactions.isEmpty
      ? 0
      : _stripLayout.height + _stripLayout.gap;

  ChatMessageMenuStripLayout get _stripLayout =>
      widget.config.stripLayout ??
      ChatMessageMenuStripLayout.of(widget.config.presentation);

  void _measureMenu() {
    final box = _menuKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final size = box.size;
    if (size == _menuSize) return;
    setState(() => _menuSize = size);
  }

  void _onReaction(Reaction reaction, Rect slot) => _close(
    ChatMessageMenuResult.reaction(reaction, slot: slot),
    // The host's picture leaves the slot before the strip does.
    stays: switch (widget.config.presentation) {
      ChatMessageMenuPresentation.sheet => ChatMessageMenuReactions.stay,
      ChatMessageMenuPresentation.popup => Duration.zero,
    },
  );

  void _onExpand(ChatMessageMenuStripSlots origin) {
    if (_closing || _picker != null) return;
    setState(
      () => _picker = ChatMessageMenuPicker(
        origin: origin,
        presentation: widget.config.presentation,
        onChoose: (choice) => _close(
          ChatMessageMenuResult.reaction(
            choice.reaction,
            slot: choice.picture,
            picture: choice.picture,
            source: choice.source,
          ),
        ),
        onHidden: _onPickerHidden,
      )..progress.addListener(_onPickerProgress),
    );
  }

  // One that goes with the menu keeps its place until the menu is gone, so the
  // strip does not come back.
  void _onPickerHidden() {
    if (!mounted || _closing) return;
    final picker = _picker;
    // In one frame: the strip's pictures take over before the picker's go.
    setState(() {
      _$returned = picker?.returned;
      _picker = null;
    });
    picker?.dispose();
    _shown.value = 1;
  }

  // A pointer's menu stays as it is.
  void _onPickerProgress() {
    final picker = _picker;
    if (picker?.presentation != ChatMessageMenuPresentation.sheet) return;
    _shown.value = 1 - clampDouble(picker?.progress.value ?? 0, 0, 1);
  }

  void _onPressBesidePicker(ChatMessageMenuPicker picker) =>
      switch (picker.presentation) {
        ChatMessageMenuPresentation.sheet => picker.close(),
        ChatMessageMenuPresentation.popup => _close(null).ignore(),
      };

  // Whether Back or Escape was for what is over the menu's own card.
  bool _stepBack() {
    if (_closing) return true;
    if (_picker case final picker?) {
      if (picker.takesBack()) return true;
      if (picker.presentation == ChatMessageMenuPresentation.popup) {
        return false;
      }
      picker.close();
      return true;
    }
    return _pages.stepBack();
  }

  Future<void> _close(
    ChatMessageMenuResult? result, {
    Duration stays = Duration.zero,
  }) async {
    if (_closing) return;
    _closing = true;
    widget.onResult(result);
    _picker?.closeWithMenu();
    if (stays > Duration.zero) {
      final stayed = Completer<void>();
      _$stay = Timer(stays, stayed.complete);
      await stayed.future;
    }
    await Future.wait<void>([
      _appearanceKey.currentState?.dismiss() ?? Future<void>.value(),
      _scrim?.reverse() ?? Future<void>.value(),
      ?_picker?.whenHidden,
    ]);
    if (!mounted) return;
    widget.onClosed();
  }

  Future<bool> _onBackButtonPressed() async {
    if (_stepBack()) return true;
    // Do not await leave animation — [WidgetsBinding.handlePopRoute]
    // would deadlock waiting on Tickers that need another frame.
    _close(null).ignore();
    return true;
  }

  bool _onHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (event.logicalKey != LogicalKeyboardKey.escape) return false;
    if (_stepBack()) return true;
    _close(null);
    return true;
  }

  Widget _buildDismissLayer(Size screenSize) {
    switch (widget.config.presentation) {
      case ChatMessageMenuPresentation.sheet:
        return switch (_scrim) {
          final scrim? => Positioned.fill(
            child: AnimatedBuilder(
              animation: scrim,
              builder: (context, _) => ChatMessageMenuScrim(
                progress: scrim.value,
                hole: widget.config.surfaceRect ?? widget.config.messageRect,
                holeShape: switch (widget.config.surfaceRect) {
                  null => null,
                  _ => widget.config.surfaceShape,
                },
                holeClip: widget.config.visibleRect,
                onDismiss: () => _close(null),
              ),
            ),
          ),
          null => const SizedBox.shrink(),
        };
      case ChatMessageMenuPresentation.popup:
        // Hit-test only — no paint, so the list stays undimmed and there
        // is no slot hole / outline lift chrome.
        return Positioned.fill(
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (_) => _close(null),
            child: const SizedBox.expand(),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    final screenSize = config.screenSize;
    final placement = ChatMessageMenuPlacement.compute(
      screenSize: screenSize,
      keyboardHeight: config.keyboardHeight,
      messageRect: config.messageRect,
      menuSize: _menuSize,
      tapGlobal: config.tapGlobal,
      safePadding: config.safePadding,
      presentation: config.presentation,
      hasReactions: config.reactions.isNotEmpty,
      stripLayout: _stripLayout,
    );
    final expands = config.pickerBuilder != null;
    final stripLayout = expands ? _stripLayout.expanding : _stripLayout;
    final picker = _picker;
    final slots = ChatMessageMenuSlots(
      stripLayout: stripLayout,
      items: config.items,
      reactions: config.reactions,
      onSelectItem: (id) => _close(ChatMessageMenuResult.item(id)),
      onSelectReaction: _onReaction,
      actionList: _UnderStrip(
        grown: _stripGrown,
        child: ChatMessageMenuActionList(
          items: config.items,
          onSelect: (id) => _close(ChatMessageMenuResult.item(id)),
          itemBuilder: config.itemBuilder,
          surfaceBuilder: config.surfaceBuilder,
          pages: _pages,
          // Whatever else the menu shows keeps its room.
          maxPageHeight: math.max(0, _roomOf(config).height - _besidesCard),
          // A popup's card is as wide as the desktop pointer menu allows.
          minWidth: switch (config.presentation) {
            ChatMessageMenuPresentation.sheet =>
              ChatMessageMenuCard.defaultMinWidth,
            ChatMessageMenuPresentation.popup =>
              ChatMessageMenuCard.popupMinWidth,
          },
          maxWidth: switch (config.presentation) {
            ChatMessageMenuPresentation.sheet => double.infinity,
            ChatMessageMenuPresentation.popup =>
              ChatMessageMenuCard.popupMaxWidth,
          },
        ),
      ),
      reactionStrip: config.reactions.isEmpty
          ? const SizedBox.shrink()
          : _UnderPage(
              pages: _pages,
              hidden: picker != null,
              child: ChatMessageMenuReturnScope(
                returned: _$returned,
                child: ChatMessageMenuReactions(
                  reactions: config.reactions,
                  layout: stripLayout,
                  onReaction: _onReaction,
                  reactionBuilder: config.reactionBuilder,
                  surfaceBuilder: config.surfaceBuilder,
                  chosen: config.chosenReactions,
                  expandBuilder: config.expandBuilder,
                  onExpand: expands ? _onExpand : null,
                  grown: _stripGrown,
                ),
              ),
            ),
    );

    final Widget session = Stack(
      clipBehavior: Clip.hardEdge,
      children: <Widget>[
        _buildDismissLayer(screenSize),
        Positioned.fill(
          child: _UnderPicker(
            picker: picker,
            shown: _shown,
            whole: config.surfaceBuilder == null,
            child: CustomSingleChildLayout(
              delegate: _MenuPlace(
                origin: placement.menuOrigin,
                room: _roomOf(config),
                pages: _pages,
              ),
              child: ChatMessageMenuAppearance(
                key: _appearanceKey,
                presentation: config.presentation,
                origin: placement.origin,
                rows: config.items.length,
                hasReactions: config.reactions.isNotEmpty,
                transitionBuilder: config.transitionBuilder,
                child: KeyedSubtree(
                  key: _menuKey,
                  // As wide as its widest row, up to the screen.
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: math.max(
                        0,
                        screenSize.width -
                            config.safePadding.horizontal -
                            2 * ChatMessageMenuPlacement.sheetScreenInset,
                      ),
                    ),
                    child:
                        config.menuBuilder?.call(context, slots) ??
                        ChatMessageMenuColumn(slots: slots),
                  ),
                ),
              ),
            ),
          ),
        ),
        if ((picker, config.pickerBuilder) case (
          final picker?,
          final builder?,
        )) ...[
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => _onPressBesidePicker(picker),
            ),
          ),
          Positioned.fill(
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(viewInsets: widget.viewInsets),
              child: Builder(builder: (context) => builder(context, picker)),
            ),
          ),
        ],
      ],
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _onBackButtonPressed();
      },
      child: OverlayBackButtonListener(
        parentDispatcher: widget.backButtonDispatcher,
        onBackButtonPressed: _onBackButtonPressed,
        child: SizedBox(
          width: screenSize.width,
          height: screenSize.height,
          child: config.rootBuilder?.call(context, session) ?? session,
        ),
      ),
    );
  }
}

/// Puts the menu at [origin]; one with a page open moves as far as keeps it
/// in [room].
class _MenuPlace extends SingleChildLayoutDelegate {
  _MenuPlace({required this.origin, required this.room, required this.pages});

  final Offset origin;
  final Rect room;
  final ChatMessageMenuPages pages;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      const BoxConstraints();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    if (pages.shown == null) return origin;
    double fit(double at, double extent, double start, double end) =>
        math.max(math.min(at, end - extent), math.min(at, start));
    return Offset(
      fit(origin.dx, childSize.width, room.left, room.right),
      fit(origin.dy, childSize.height, room.top, room.bottom),
    );
  }

  @override
  bool shouldRelayout(_MenuPlace oldDelegate) =>
      oldDelegate.origin != origin ||
      oldDelegate.room != room ||
      !identical(oldDelegate.pages, pages);
}

/// The menu under a full picker: as opaque as [shown], the [whole] of it at
/// once or, with a host's surfaces, each of them by itself.
class _UnderPicker extends StatelessWidget {
  const _UnderPicker({
    required this.picker,
    required this.shown,
    required this.whole,
    required this.child,
  });

  final ChatMessageMenuPicker? picker;
  final ValueListenable<double> shown;
  final bool whole;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    excluding: picker != null,
    child: whole
        ? ValueListenableBuilder(
            valueListenable: shown,
            child: child,
            builder: (context, shown, child) =>
                Opacity(opacity: shown, child: child),
          )
        : ChatMessageMenuFade(shown: shown, child: child),
  );
}

/// What goes while a page is shown: [child] fades as the page comes; [hidden]
/// while the full picker has its place.
class _UnderPage extends StatelessWidget {
  const _UnderPage({
    required this.pages,
    required this.hidden,
    required this.child,
  });

  final ChatMessageMenuPages pages;
  final bool hidden;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: pages,
    child: FadeTransition(
      opacity: ReverseAnimation(pages.progress),
      child: Opacity(opacity: hidden ? 0 : 1, child: child),
    ),
    builder: (context, child) => IgnorePointer(
      ignoring: hidden || pages.shown != null,
      child: ExcludeSemantics(excluding: pages.shown != null, child: child),
    ),
  );
}

/// What is under the strip, moved down by as much as a pull has it grown.
class _UnderStrip extends StatelessWidget {
  const _UnderStrip({required this.grown, required this.child});

  final ValueNotifier<double> grown;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: grown,
    child: child,
    builder: (context, grown, child) =>
        Transform.translate(offset: Offset(0, grown), child: child),
  );
}
