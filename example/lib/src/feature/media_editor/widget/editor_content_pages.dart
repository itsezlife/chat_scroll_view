import 'dart:async';
import 'dart:ui' show FlutterView;

import 'package:chat_scroll_view_example/src/feature/composer/widget/emoji_panel_page.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/media_panel_pages.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/editor_sheet_preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:glyph_atlas/glyph_atlas.dart';
import 'package:mpx_editor/mpx_editor.dart' show EditContentKind;
import 'package:panel_shell/panel_shell.dart';

/// The chat's stickers and emoji for the media editor, whatever they are shown
/// in: tells the first pick, and no other after it.
final class EditorContentPages {
  /// The pages of [dependencies] drawn in [view], opening on those of [kind].
  factory EditorContentPages({
    required Dependencies dependencies,
    required EditContentKind kind,
    required FlutterView view,
    required ValueChanged<ContentPicked> onPicked,
  }) {
    final frames = SchedulerBakeFrameSource(view: view);
    final emoji = EmojiPanelPage.of(
      dependencies: dependencies,
      frames: frames,
      // What it is shown in comes in while the page mounts.
      deferChrome: () => true,
    );
    final stickers = MediaPanelPages.stickers(dependencies: dependencies);
    return EditorContentPages._(
      frames: frames,
      onPicked: onPicked,
      shell: PanelShellController(
        pages: switch (kind) {
          EditContentKind.emoji => [emoji, stickers],
          EditContentKind.sticker || EditContentKind.photo => [stickers, emoji],
        },
        preferences: EditorSheetPreferences(dependencies.preferences),
      ),
    );
  }

  EditorContentPages._({
    required SchedulerBakeFrameSource frames,
    required ValueChanged<ContentPicked> onPicked,
    required this.shell,
  }) : _frames = frames,
       _onPicked = onPicked {
    _events = shell.events.listen(_onEvent);
  }

  /// The pages.
  final PanelShellController shell;

  final SchedulerBakeFrameSource _frames;
  final ValueChanged<ContentPicked> _onPicked;
  late final StreamSubscription<PanelEvent> _events;
  bool _isPicked = false;

  void _onEvent(PanelEvent event) {
    if (event case final ContentPicked picked when !_isPicked) {
      _isPicked = true;
      _onPicked(picked);
    }
  }

  /// Ends the pages.
  void dispose() {
    unawaited(_events.cancel());
    shell.dispose();
    _frames.dispose();
  }
}
