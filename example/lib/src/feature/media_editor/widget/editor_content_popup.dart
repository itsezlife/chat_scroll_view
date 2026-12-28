import 'dart:async';

import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/floating_panel.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_content_pages.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeTextRoot;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_editor/mpx_editor.dart' show EditContentKind;
import 'package:panel_presentation/panel_presentation.dart';
import 'package:panel_shell/panel_shell.dart';

/// The chat's stickers and emoji over the button of a desktop's media editor
/// that asked for them, in the popup the chat's own panel floats in.
///
/// The first pick, a press beside it, the pointer leaving it and Escape close
/// it. Under it nothing hears a key or a press.
class EditorContentPopup extends StatefulWidget {
  const EditorContentPopup._({
    required this.content,
    required this.kind,
    required this.anchor,
    required this.onDone,
    required this.onGone,
  });

  /// The app's content.
  final PanelContent content;

  /// What was asked for.
  final EditContentKind kind;

  /// The button, on the screen: the popup is over its middle.
  final Rect anchor;

  /// Told what was picked, or null, as soon as that is sure.
  final ValueChanged<ContentPicked?> onDone;

  /// The popup is off the screen.
  final VoidCallback onGone;

  /// Opens it over [context]; completes with what was picked, or with null.
  /// While one is open, another tap opens none and answers null.
  static Future<ContentPicked?> show(
    BuildContext context, {
    required PanelContent content,
    required EditContentKind kind,
    required Rect anchor,
  }) {
    final navigator = Navigator.of(context, rootNavigator: true);
    final picked = Completer<ContentPicked?>();
    void done(ContentPicked? pick) {
      if (!picked.isCompleted) picked.complete(pick);
    }

    late final RawDialogRoute<void> route;
    route = RawDialogRoute<void>(
      barrierDismissible: false,
      barrierColor: null,
      transitionDuration: Duration.zero,
      pageBuilder: (context, _, _) => ChromeTextRoot(
        child: EditorContentPopup._(
          content: content,
          kind: kind,
          anchor: anchor,
          onDone: done,
          onGone: () {
            if (route.isActive) navigator.removeRoute(route);
          },
        ),
      ),
    );
    AppNavigator.open<void>(
      context,
      () => AppNavigator.raise(navigator, route),
    ).whenComplete(() => done(null)).ignore();
    return picked.future;
  }

  @override
  State<EditorContentPopup> createState() => _EditorContentPopupState();
}

class _EditorContentPopupState extends State<EditorContentPopup> {
  FloatingPanel? _panel;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    (_panel ??= _open()).keepLow(MediaQuery.widthOf(context));
  }

  FloatingPanel _open() {
    final pages = EditorContentPages(
      content: widget.content,
      kind: widget.kind,
      view: View.of(context),
      onPicked: _pick,
    );
    final panel = FloatingPanel(shell: pages.shell, release: pages.dispose)
      ..centreOver(widget.anchor);
    panel.presentation.state.addListener(_follow);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) panel.presentation.toggle();
    });
    return panel;
  }

  void _pick(ContentPicked picked) {
    widget.onDone(picked);
    _panel?.presentation.hide();
  }

  void _follow() {
    switch (_panel?.presentation.state.value) {
      case PanelVisibility$Hiding():
        widget.onDone(null);
      case PanelVisibility$Hidden():
        widget.onDone(null);
        // Told out of the controller's own call, which the pages outlive.
        scheduleMicrotask(widget.onGone);
      case PanelVisibility$Showing() || PanelVisibility$Shown() || null:
        break;
    }
  }

  void _escape() {
    widget.content.emoji.previews.dismiss();
    _panel?.back();
  }

  @override
  void dispose() {
    _panel?.presentation.state.removeListener(_follow);
    _panel?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.escape): _escape},
    child: Focus(
      autofocus: true,
      child: switch (_panel) {
        final panel? => PanelPresentationView(controller: panel.presentation),
        null => const SizedBox.shrink(),
      },
    ),
  );
}
