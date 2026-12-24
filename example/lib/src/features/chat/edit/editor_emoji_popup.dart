import 'dart:async';
import 'dart:ui' show FlutterView;

import 'package:chat_scroll_view_example/src/common/widgets/listen_value_builder.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/dependencies.dart';
import 'package:chat_scroll_view_example/src/features/chat/edit/editor_sheet_preferences.dart';
import 'package:chat_scroll_view_example/src/features/chat/edit/editor_text_emoji.dart';
import 'package:chat_scroll_view_example/src/features/chat/input/chat_input_set.dart';
import 'package:chat_scroll_view_example/src/features/chat/input/emoji_panel_page.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeTextRoot;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:glyph_atlas/glyph_atlas.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:panel_presentation/panel_presentation.dart';
import 'package:panel_shell/panel_shell.dart';

/// The chat's emoji for a text in the media editor of a desktop, in the popup
/// the chat's own panel floats in, over the button that asked for them.
///
/// It stays for as many picks as are made; the text keeps its caret and is
/// typed on. The button, a press beside it, the pointer leaving it and Escape
/// close it.
final class EditorEmojiPopup implements EditorTextEmoji {
  /// The popup over [dependencies].
  EditorEmojiPopup(this.dependencies);

  /// The app's dependencies: the emoji, the recents, the previews.
  final Dependencies dependencies;

  final ValueNotifier<bool> _isOpen = ValueNotifier(false);
  final ValueNotifier<double> _extent = ValueNotifier(0);
  final ValueNotifier<_PopupParts?> _parts = ValueNotifier(null);
  EntitiesController? _text;
  FlutterView? _view;
  Size _size = Size.zero;
  Rect _anchor = Rect.zero;
  bool _isGivingKeys = false;
  bool _isDisposed = false;

  @override
  ValueListenable<bool> get isOpen => _isOpen;

  @override
  ValueListenable<double> get extent => _extent;

  /// The popup's shell; null until it first opened.
  @visibleForTesting
  PanelShellController? get shell => _parts.value?.shell;

  @override
  void open(EntitiesController text, {Rect? anchor}) {
    final view = _view;
    if (_isDisposed || view == null) return;
    _text = text;
    // Asked for by no button, it is over the middle of the bottom edge.
    _anchor = anchor ?? Rect.fromLTWH(_size.width / 2, _size.height, 0, 0);
    final parts = _parts.value ??= _PopupParts(this, view);
    parts
      ..window(_size.width)
      ..over(_anchor)
      ..presentation.show();
  }

  @override
  void close({required bool toKeyboard}) {
    final parts = _parts.value;
    // The editor takes keys given back to the text for the end of this.
    if (_isDisposed || _isGivingKeys || parts == null) return;
    dependencies.previews.dismiss();
    // The pages' own search goes first, then the popup.
    if (!toKeyboard && parts.shell.search.value.isOpen) {
      parts.shell.closeSearch();
    } else {
      parts.presentation.hide();
    }
  }

  void _follow() {
    final parts = _parts.value;
    if (_isDisposed || parts == null) return;
    _isOpen.value = switch (parts.presentation.state.value) {
      PanelVisibility$Showing() || PanelVisibility$Shown() => true,
      PanelVisibility$Hiding() || PanelVisibility$Hidden() => false,
    };
    // The search had the keys; the text has them again without it.
    if (_isOpen.value && parts.shell.search.value.isOpen) {
      _text?.hideKeyboard();
    } else {
      _isGivingKeys = true;
      _text?.showKeyboard();
      _isGivingKeys = false;
    }
  }

  void _onEvent(PanelEvent event) {
    final text = _text;
    if (_isDisposed || text == null) return;
    EditorTextEmoji.type(event, text, recents: dependencies.recents);
  }

  // Where the window is another, the button is elsewhere.
  void _environment(FlutterView view, Size size) {
    _view = view;
    if (_size == size) return;
    _size = size;
    final parts = _parts.value;
    if (parts == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isDisposed) return;
      parts
        ..presentation.hide()
        ..window(size.width);
    });
  }

  @override
  Widget build(BuildContext context) => _PopupPlace(popup: this);

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _parts.value?.dispose();
    _parts.dispose();
    _isOpen.dispose();
    _extent.dispose();
  }
}

/// What the popup is made of: the chat's popup with its emoji page alone.
final class _PopupParts {
  factory _PopupParts(EditorEmojiPopup popup, FlutterView view) {
    final dependencies = popup.dependencies;
    final frames = SchedulerBakeFrameSource(view: view);
    final shell = PanelShellController(
      pages: [
        EmojiPanelPage.of(
          dependencies: dependencies,
          frames: frames,
          deferChrome: () => true,
        ),
      ],
      preferences: EditorSheetPreferences(dependencies.preferences),
    );
    final strategy = AnchoredPopupStrategy(style: _style);
    return _PopupParts._(
      popup: popup,
      frames: frames,
      shell: shell,
      strategy: strategy,
      presentation: PanelPresentationController(
        shell: shell,
        policy: const PanelPresentationPolicy.desktop(),
        strategies: [strategy],
      ),
    );
  }

  _PopupParts._({
    required this.popup,
    required this.frames,
    required this.shell,
    required this.strategy,
    required this.presentation,
  }) {
    presentation.state.addListener(popup._follow);
    shell.search.addListener(popup._follow);
    _events = shell.events.listen(popup._onEvent);
  }

  static const AnchoredPopupStyle _style = ChatInputSet.popupStyle;

  final EditorEmojiPopup popup;
  final SchedulerBakeFrameSource frames;
  final PanelShellController shell;
  final AnchoredPopupStrategy strategy;
  final PanelPresentationController presentation;
  late final StreamSubscription<PanelEvent> _events;

  // As low as a popup is at the least: the picture stays in sight.
  void window(double width) => presentation.updateWindow(
    PanelWindow(width: width, height: PanelPresentationPolicy.popupMinHeight),
  );

  // Its end edge goes to the anchor's, less the gap: it is centred by that.
  void over(Rect button) {
    final half = _style.width / 2 + _style.edgeGap;
    presentation.anchor(
      Rect.fromLTRB(
        button.center.dx - half,
        button.top,
        button.center.dx + half,
        button.bottom,
      ),
    );
  }

  void dispose() {
    shell.search.removeListener(popup._follow);
    presentation.state.removeListener(popup._follow);
    unawaited(_events.cancel());
    presentation.dispose();
    strategy.dispose();
    shell.dispose();
    frames.dispose();
  }
}

class _PopupPlace extends StatefulWidget {
  const _PopupPlace({required this.popup});

  final EditorEmojiPopup popup;

  @override
  State<_PopupPlace> createState() => _PopupPlaceState();
}

class _PopupPlaceState extends State<_PopupPlace> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.popup._environment(View.of(context), MediaQuery.sizeOf(context));
  }

  @override
  Widget build(BuildContext context) => ListenValueBuilder<_PopupParts?>(
    listenable: widget.popup._parts,
    builder: (context, parts) => parts == null
        ? const SizedBox.shrink()
        : ListenValueBuilder<bool>(
            listenable: widget.popup._isOpen,
            builder: (context, _) => Stack(
              children: [
                Positioned.fill(
                  child: ChromeTextRoot(
                    child: PanelPresentationView(
                      controller: parts.presentation,
                    ),
                  ),
                ),
                // A press on the button is the button's: it closes the popup
                // itself and is no press beside it.
                Positioned.fromRect(
                  rect: widget.popup._anchor,
                  child: IgnorePointer(
                    child: AnchoredPopupExemptRegion(
                      strategy: parts.strategy,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ],
            ),
          ),
  );
}
