import 'dart:async';
import 'dart:ui' show FlutterView;

import 'package:chat_scroll_view_example/src/common/ime_sample_feed.dart';
import 'package:chat_scroll_view_example/src/common/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/common/widgets/listen_value_builder.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/dependencies.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/features/chat/edit/editor_sheet_preferences.dart';
import 'package:chat_scroll_view_example/src/features/chat/input/emoji_panel_page.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeTextRoot;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';
import 'package:glyph_atlas/glyph_atlas.dart';
import 'package:mpx_core/mpx_core.dart' show HostContentKey;
import 'package:mpx_editor/mpx_editor.dart';
import 'package:panel_presentation/panel_presentation.dart';
import 'package:panel_shell/panel_shell.dart';

/// The chat's emoji panel for a text in the media editor, in the place of the
/// keyboard as it is under the chat's own composer.
///
/// An emoji of the chat goes into the text by its content key and moves there;
/// any other is typed as it is. The panel's parts are made as it first opens.
final class EditorEmojiPanel implements EditTextPanel {
  /// The panel over [dependencies]; [keyboard] is the platform's soft
  /// keyboard.
  EditorEmojiPanel(
    this.dependencies, {
    SoftKeyboardPort keyboard = const PlatformSoftKeyboard(),
  }) : _keyboard = keyboard;

  /// The app's dependencies: the emoji, the recents, the keyboard's heights.
  final Dependencies dependencies;

  final SoftKeyboardPort _keyboard;
  final ValueNotifier<bool> _isOpen = ValueNotifier(false);
  final ValueNotifier<double> _extent = ValueNotifier(0);
  final ValueNotifier<_PanelParts?> _parts = ValueNotifier(null);
  EntitiesController? _text;
  FlutterView? _view;
  PanelWindow _window = const PanelWindow(width: 0, height: 0);
  double _safeBottom = 0;
  bool _isDisposed = false;

  @override
  ValueListenable<bool> get isOpen => _isOpen;

  @override
  ValueListenable<double> get extent => _extent;

  /// The panel's shell; null until it first opened.
  @visibleForTesting
  PanelShellController? get shell => _parts.value?.shell;

  @override
  void open(EntitiesController text, {Rect? anchor}) {
    if (_isDisposed) return;
    final view = _view;
    if (view == null) return;
    _text = text;
    final parts = _parts.value ??= _PanelParts(this, view);
    if (!parts.dock.panelReplacesKeyboard) parts.dock.toggle();
  }

  @override
  void close({required bool toKeyboard}) {
    final parts = _parts.value;
    if (_isDisposed || parts == null) return;
    dependencies.previews.dismiss();
    if (toKeyboard) {
      parts.dock.handOffToKeyboard();
    } else if (!parts.dock.backDuringHandOff()) {
      parts.closeSearch();
      parts.presentation.hide();
    }
  }

  void _follow() {
    final parts = _parts.value;
    if (_isDisposed || parts == null) return;
    // Hidden, its place is the keyboard's, which the editor knows itself.
    _extent.value = parts.presentation.state.value.isVisible
        ? parts.presentation.occupancy.value.bottom
        : 0;
    _isOpen.value = parts.dock.panelReplacesKeyboard;
  }

  void _onEvent(PanelEvent event) {
    final text = _text;
    if (_isDisposed || text == null) return;
    switch (event) {
      case ContentPicked(:final key, :final recentsKind, :final source):
        switch (key) {
          case ContentKey$Unicode(:final sequence):
            text.insert(sequence);
          case _:
            final sequence = AnimatedEmojiPack.of(key)?.sequence;
            if (sequence == null) return;
            text.insert(sequence, picture: HostContentKey(key.encoded));
        }
        unawaited(HapticFeedback.selectionClick());
        unawaited(
          dependencies.recents.record(key, kind: recentsKind, source: source),
        );
      case BackspaceRequested():
        unawaited(HapticFeedback.selectionClick());
        text.deleteBack();
      default:
        break;
    }
  }

  // Where the panel is: the screen's size and its bottom safe area.
  void _environment(FlutterView view, Size size, double safeBottom) {
    _view = view;
    _window = PanelWindow(width: size.width, height: size.height);
    _safeBottom = safeBottom;
    _parts.value?.environment();
  }

  @override
  Widget build(BuildContext context) => _PanelPlace(panel: this);

  /// Lets it go, after the editor.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _parts.value?.dispose();
    _parts.dispose();
    _isOpen.dispose();
    _extent.dispose();
  }
}

/// What the panel is made of: the chat's keyboard-replacement stack with its
/// emoji page alone.
final class _PanelParts {
  factory _PanelParts(EditorEmojiPanel panel, FlutterView view) {
    final dependencies = panel.dependencies;
    final ime = ImeInput();
    final window = ValueNotifier(panel._window);
    final slot = KeyboardReplacementStrategy(
      ime: ime,
      heights: dependencies.keyboardHeights,
      window: window,
    );
    final frames = SchedulerBakeFrameSource(view: view);
    final shell = PanelShellController(
      pages: [
        EmojiPanelPage.of(
          dependencies: dependencies,
          frames: frames,
          // Over a raised keyboard it is on screen at once.
          deferChrome: () => !slot.keyboardIsUp,
        ),
      ],
      preferences: EditorSheetPreferences(dependencies.preferences),
    );
    return _PanelParts._(
      panel: panel,
      ime: ime,
      window: window,
      slot: slot,
      frames: frames,
      shell: shell,
      presentation: PanelPresentationController(
        shell: shell,
        policy: const PanelPresentationPolicy.mobile(),
        strategies: [slot],
      ),
    );
  }

  _PanelParts._({
    required this.panel,
    required this.ime,
    required this.window,
    required this.slot,
    required this.frames,
    required this.shell,
    required this.presentation,
  }) {
    feed = ImeSampleFeed(keyboard: panel._keyboard, ime: ime);
    environment();
    // The keyboard may be up already, and at rest.
    feed.report();
    dock = KeyboardPanelDock(
      presentation: presentation,
      keyboard: slot,
      field: _TextField(panel),
      hideKeyboard: (_) => panel._keyboard.hide(),
    );
    presentation.state.addListener(panel._follow);
    presentation.occupancy.addListener(panel._follow);
    dock.leavingForKeyboard.addListener(panel._follow);
    _events = shell.events.listen(panel._onEvent);
  }

  final EditorEmojiPanel panel;
  final ImeInput ime;
  final ValueNotifier<PanelWindow> window;
  final KeyboardReplacementStrategy slot;
  final SchedulerBakeFrameSource frames;
  final PanelShellController shell;
  final PanelPresentationController presentation;
  late final ImeSampleFeed feed;
  late final KeyboardPanelDock dock;
  late final StreamSubscription<PanelEvent> _events;

  void environment() {
    if (window.value != panel._window) {
      window.value = panel._window;
      presentation.updateWindow(panel._window);
    }
    feed.safeBottom = panel._safeBottom;
  }

  // The keyboard of the panel's own search goes with the panel.
  void closeSearch() {
    if (!shell.search.value.isOpen) return;
    shell.closeSearch();
    if (feed.height > 1) unawaited(panel._keyboard.hide());
  }

  void dispose() {
    dock.leavingForKeyboard.removeListener(panel._follow);
    presentation.occupancy.removeListener(panel._follow);
    presentation.state.removeListener(panel._follow);
    unawaited(_events.cancel());
    dock.dispose();
    feed.dispose();
    presentation.dispose();
    slot.dispose();
    shell.dispose();
    frames.dispose();
    ime.dispose();
    window.dispose();
  }
}

/// The text under edit as the field whose keyboard the panel replaces.
final class _TextField implements KeyboardPanelField {
  const _TextField(this._panel);

  final EditorEmojiPanel _panel;

  @override
  bool get hasFocus => _panel._text?.wantsKeyboard.value ?? false;

  // Let go of without a keyboard asked for, the text stays without one until
  // it is tapped.
  @override
  void holdKeyboardBack({required bool held}) {
    if (held) _panel._text?.hideKeyboard();
  }

  @override
  void requestKeyboard() => _panel._text?.showKeyboard();
}

class _PanelPlace extends StatefulWidget {
  const _PanelPlace({required this.panel});

  final EditorEmojiPanel panel;

  @override
  State<_PanelPlace> createState() => _PanelPlaceState();
}

class _PanelPlaceState extends State<_PanelPlace> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.panel._environment(
      View.of(context),
      MediaQuery.sizeOf(context),
      MediaQuery.viewPaddingOf(context).bottom,
    );
  }

  @override
  Widget build(BuildContext context) => ListenValueBuilder<_PanelParts?>(
    listenable: widget.panel._parts,
    builder: (context, parts) => parts == null
        ? const SizedBox.shrink()
        : Align(
            alignment: Alignment.bottomCenter,
            child: _PanelView(presentation: parts.presentation),
          ),
  );
}

class _PanelView extends StatefulWidget {
  const _PanelView({required this.presentation});

  final PanelPresentationController presentation;

  @override
  State<_PanelView> createState() => _PanelViewState();
}

class _PanelViewState extends State<_PanelView> {
  // Built once: a frame of the slot's motion rebuilds only the box around it.
  late final Widget _view = ChromeTextRoot(
    child: RepaintBoundary(
      child: PanelPresentationView(controller: widget.presentation),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenValueBuilder<PanelOccupancy>(
    listenable: widget.presentation.occupancy,
    builder: (context, occupancy) =>
        SizedBox(height: occupancy.bottom, child: _view),
  );
}
