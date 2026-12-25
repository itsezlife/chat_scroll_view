import 'dart:ui' show FlutterView;

import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/emoji_panel_page.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/editor_sheet_preferences.dart';
import 'package:flutter/widgets.dart';
import 'package:glyph_atlas/glyph_atlas.dart';
import 'package:panel_presentation/panel_presentation.dart';
import 'package:panel_shell/panel_shell.dart';

/// Pages of the chat's panel in the popup it floats in on a desktop, away from
/// the chat's composer: over the send box, over the media editor.
///
/// Its owner hears [shell] and [presentation], says where it is, and shows it.
final class FloatingPanel {
  /// The pages of [shell]; [release] frees them, after the popup.
  /// [composerFocus] is the field it types into.
  FloatingPanel({
    required this.shell,
    required VoidCallback release,
    FocusNode? composerFocus,
  }) : _release = release,
       strategy = AnchoredPopupStrategy(
         style: _style,
         composerFocus: composerFocus,
       );

  /// The emoji page alone, drawn in [view].
  factory FloatingPanel.emoji(
    Dependencies dependencies, {
    required FlutterView view,
    FocusNode? composerFocus,
  }) {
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
    return FloatingPanel(
      shell: shell,
      composerFocus: composerFocus,
      release: () {
        shell.dispose();
        frames.dispose();
      },
    );
  }

  static const AnchoredPopupStyle _style = ChatInputSet.popupStyle;

  /// The pages.
  final PanelShellController shell;

  /// The rules of the popup.
  final AnchoredPopupStrategy strategy;

  final VoidCallback _release;

  /// Where the popup is and whether it is shown.
  late final PanelPresentationController presentation =
      PanelPresentationController(
        shell: shell,
        policy: const PanelPresentationPolicy.desktop(),
        strategies: [strategy],
      );

  /// As low as a popup is at the least, in a window [width] wide: the picture
  /// under it stays in sight.
  void keepLow(double width) => presentation.updateWindow(
    PanelWindow(width: width, height: PanelPresentationPolicy.popupMinHeight),
  );

  /// Over the middle of [button]: its end edge goes to an anchor's, less the
  /// gap.
  void centreOver(Rect button) {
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

  /// One step back: the pages' own search goes first, then the popup.
  void back() =>
      shell.search.value.isOpen ? shell.closeSearch() : presentation.hide();

  /// Frees the popup, then the pages.
  void dispose() {
    presentation.dispose();
    strategy.dispose();
    _release();
  }
}
