import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/initialization/dependencies.dart';
import 'package:chat_scroll_view_example/src/features/chat/edit/editor_content_pages.dart';
import 'package:chat_scroll_view_example/src/features/chat/input/chat_input_set.dart';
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
    required this.dependencies,
    required this.kind,
    required this.anchor,
    required this.onDone,
    required this.onGone,
  });

  /// The app's content.
  final Dependencies dependencies;

  /// What was asked for.
  final EditContentKind kind;

  /// The button, on the screen: the popup is over its middle.
  final Rect anchor;

  /// Told what was picked, or null, as soon as that is sure.
  final ValueChanged<ContentPicked?> onDone;

  /// The popup is off the screen.
  final VoidCallback onGone;

  /// Opens it over [context]; completes with what was picked, or with null.
  static Future<ContentPicked?> show(
    BuildContext context, {
    required Dependencies dependencies,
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
          dependencies: dependencies,
          kind: kind,
          anchor: anchor,
          onDone: done,
          onGone: () {
            if (route.isActive) navigator.removeRoute(route);
          },
        ),
      ),
    );
    navigator.push(route).whenComplete(() => done(null)).ignore();
    return picked.future;
  }

  @override
  State<EditorContentPopup> createState() => _EditorContentPopupState();
}

class _EditorContentPopupState extends State<EditorContentPopup> {
  static const AnchoredPopupStyle _style = ChatInputSet.popupStyle;

  final AnchoredPopupStrategy _popup = AnchoredPopupStrategy(style: _style);
  EditorContentPages? _pages;
  PanelPresentationController? _presentation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final presentation = _presentation ??= _open();
    final width = MediaQuery.widthOf(context);
    // As low as a popup is at the least: the picture stays in sight.
    presentation.updateWindow(
      PanelWindow(width: width, height: PanelPresentationPolicy.popupMinHeight),
    );
  }

  PanelPresentationController _open() {
    final pages = _pages = EditorContentPages(
      dependencies: widget.dependencies,
      kind: widget.kind,
      view: View.of(context),
      onPicked: _pick,
    );
    final presentation = PanelPresentationController(
      shell: pages.shell,
      policy: const PanelPresentationPolicy.desktop(),
      strategies: [_popup],
    );
    final Rect(:center, :top, :bottom) = widget.anchor;
    // Its end edge goes to the anchor's, less the gap: it is centred by that.
    final half = _style.width / 2 + _style.edgeGap;
    presentation.anchor(
      Rect.fromLTRB(center.dx - half, top, center.dx + half, bottom),
    );
    presentation.state.addListener(_follow);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) presentation.toggle();
    });
    return presentation;
  }

  void _pick(ContentPicked picked) {
    widget.onDone(picked);
    _presentation?.hide();
  }

  void _follow() {
    switch (_presentation?.state.value) {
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

  // The pages' own search goes first, then the popup.
  void _escape() {
    widget.dependencies.previews.dismiss();
    switch (_pages?.shell) {
      case final shell? when shell.search.value.isOpen:
        shell.closeSearch();
      case _:
        _presentation?.hide();
    }
  }

  @override
  void dispose() {
    _presentation?.state.removeListener(_follow);
    _presentation?.dispose();
    _popup.dispose();
    _pages?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.escape): _escape},
    child: Focus(
      autofocus: true,
      child: switch (_presentation) {
        final presentation? => PanelPresentationView(controller: presentation),
        null => const SizedBox.shrink(),
      },
    ),
  );
}
