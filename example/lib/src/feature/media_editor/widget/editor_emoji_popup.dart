import 'dart:async';
import 'dart:ui' show FlutterView;

import 'package:chat_scroll_view_example/src/common/widget/listen_value_builder.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/floating_panel.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_text_emoji.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeTextRoot;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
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
  /// The popup over [content].
  EditorEmojiPopup(this.content);

  /// What the chat's panel lists: the emoji, the recents, the previews.
  final PanelContent content;

  final ValueNotifier<bool> _isOpen = ValueNotifier(false);
  final ValueNotifier<double> _extent = ValueNotifier(0);
  final ValueNotifier<FloatingPanel?> _panel = ValueNotifier(null);
  StreamSubscription<PanelEvent>? _events;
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
  PanelShellController? get shell => _panel.value?.shell;

  @override
  void open(EntitiesController text, {Rect? anchor}) {
    final view = _view;
    if (_isDisposed || view == null) return;
    _text = text;
    // Asked for by no button, it is over the middle of the bottom edge.
    _anchor = anchor ?? Rect.fromLTWH(_size.width / 2, _size.height, 0, 0);
    (_panel.value ??= _make(view))
      ..keepLow(_size.width)
      ..centreOver(_anchor)
      ..presentation.show();
  }

  @override
  void close({required bool toKeyboard}) {
    final panel = _panel.value;
    // The editor takes keys given back to the text for the end of this.
    if (_isDisposed || _isGivingKeys || panel == null) return;
    content.emoji.previews.dismiss();
    toKeyboard ? panel.presentation.hide() : panel.back();
  }

  FloatingPanel _make(FlutterView view) {
    final panel = FloatingPanel.emoji(content, view: view);
    panel.presentation.state.addListener(_follow);
    panel.shell.search.addListener(_follow);
    _events = panel.shell.events.listen(_onEvent);
    return panel;
  }

  void _follow() {
    final panel = _panel.value;
    if (_isDisposed || panel == null) return;
    _isOpen.value = switch (panel.presentation.state.value) {
      PanelVisibility$Showing() || PanelVisibility$Shown() => true,
      PanelVisibility$Hiding() || PanelVisibility$Hidden() => false,
    };
    // The search had the keys; the text has them again without it.
    if (_isOpen.value && panel.shell.search.value.isOpen) {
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
    EditorTextEmoji.type(
      event,
      text,
      recents: content.recents,
      textOf: content.known.textOf,
    );
  }

  // Where the window is another, the button is elsewhere.
  void _environment(FlutterView view, Size size) {
    _view = view;
    if (_size == size) return;
    _size = size;
    final panel = _panel.value;
    if (panel == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isDisposed) return;
      panel
        ..presentation.hide()
        ..keepLow(size.width);
    });
  }

  @override
  Widget build(BuildContext context) => _PopupPlace(popup: this);

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    if (_panel.value case final panel?) {
      panel.shell.search.removeListener(_follow);
      panel.presentation.state.removeListener(_follow);
      unawaited(_events?.cancel());
      panel.dispose();
    }
    _panel.dispose();
    _isOpen.dispose();
    _extent.dispose();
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
  Widget build(BuildContext context) => ListenValueBuilder<FloatingPanel?>(
    listenable: widget.popup._panel,
    builder: (context, panel) => panel == null
        ? const SizedBox.shrink()
        : ListenValueBuilder<bool>(
            listenable: widget.popup._isOpen,
            builder: (context, _) => Stack(
              children: [
                Positioned.fill(
                  child: ChromeTextRoot(
                    child: PanelPresentationView(
                      controller: panel.presentation,
                    ),
                  ),
                ),
                // A press on the button is the button's: it closes the popup
                // itself and is no press beside it.
                Positioned.fromRect(
                  rect: widget.popup._anchor,
                  child: IgnorePointer(
                    child: AnchoredPopupExemptRegion(
                      strategy: panel.strategy,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ],
            ),
          ),
  );
}
