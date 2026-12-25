import 'dart:async';
import 'dart:ui' show FlutterView;

import 'package:attach_sheet/attach_sheet.dart' show AttachCaptionPopup;
import 'package:chat_composer/chat_composer.dart' show ComposerController;
import 'package:chat_scroll_view_example/src/feature/composer/widget/floating_panel.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/animated_emoji_pack.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeTextRoot;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:panel_presentation/panel_presentation.dart';
import 'package:panel_shell/panel_shell.dart';

/// The chat's emoji page over the send box, in the popup the chat's own panel
/// floats in. It types into the box's caption.
final class BoxEmojiPopup implements AttachCaptionPopup {
  /// The popup for [caption], drawn in [view].
  factory BoxEmojiPopup({
    required Dependencies dependencies,
    required ComposerController caption,
    required FlutterView view,
  }) => BoxEmojiPopup._(
    dependencies: dependencies,
    caption: caption,
    panel: FloatingPanel.emoji(
      dependencies,
      view: view,
      composerFocus: caption.focusNode,
    ),
  );

  BoxEmojiPopup._({
    required this.dependencies,
    required this.caption,
    required FloatingPanel panel,
  }) : _panel = panel {
    _events = shell.events.listen(_onEvent);
    _presentation.state.addListener(_follow);
    caption.text.addListener(_place);
  }

  /// The app's dependencies: the emoji, the recents, the previews.
  final Dependencies dependencies;

  /// The caption it types into.
  final ComposerController caption;

  final FloatingPanel _panel;

  /// The emoji page's shell.
  @visibleForTesting
  PanelShellController get shell => _panel.shell;

  PanelPresentationController get _presentation => _panel.presentation;

  late final StreamSubscription<PanelEvent> _events;
  final GlobalKey _button = GlobalKey();
  final ValueNotifier<bool> _isOpen = ValueNotifier(false);
  bool _isDisposed = false;

  @override
  ValueListenable<bool> get isOpen => _isOpen;

  void _follow() => _isOpen.value = switch (_presentation.state.value) {
    PanelVisibility$Showing() || PanelVisibility$Shown() => true,
    _ => false,
  };

  @override
  void toggle() => _presentation.toggle();

  @override
  bool close() {
    dependencies.previews.dismiss();
    if (!_isOpen.value) return false;
    _panel.back();
    return true;
  }

  // The box is centred: whatever changes its height moves the button.
  void _place() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_isDisposed) return;
    if (_button.currentContext?.findRenderObject() case final RenderBox box
        when box.attached && box.hasSize) {
      _presentation.anchor(box.localToGlobal(Offset.zero) & box.size);
    }
  });

  void _onEvent(PanelEvent event) {
    switch (event) {
      case ContentPicked(:final key, :final recentsKind, :final source):
        final text = switch (key) {
          ContentKey$Unicode(:final sequence) => sequence,
          _ => AnimatedEmojiPack.of(key)?.sequence,
        };
        if (text == null) return;
        caption.insertContent(
          InlineContentRef(key: key, alternativeText: text),
        );
        unawaited(
          dependencies.recents.record(key, kind: recentsKind, source: source),
        );
      case BackspaceRequested():
        caption.backspace();
      default:
        break;
    }
  }

  @override
  Widget wrapButton(BuildContext context, Widget button) {
    _place();
    return AnchoredPopupToggleRegion(
      key: _button,
      strategy: _panel.strategy,
      controller: _presentation,
      child: button,
    );
  }

  @override
  Widget wrapPage(BuildContext context, Widget page) {
    final size = MediaQuery.sizeOf(context);
    final window = PanelWindow(width: size.width, height: size.height);
    if (_presentation.window.value != window) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_isDisposed) _presentation.updateWindow(window);
      });
      _place();
    }
    return Stack(
      children: [
        Positioned.fill(child: page),
        Positioned.fill(
          child: ChromeTextRoot(
            child: PanelPresentationView(controller: _presentation),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    caption.text.removeListener(_place);
    _presentation.state.removeListener(_follow);
    unawaited(_events.cancel());
    _panel.dispose();
    _isOpen.dispose();
  }
}
