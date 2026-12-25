import 'dart:math' as math;

import 'package:chat_scroll_view_example/src/common/router/app_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_content_pages.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:mpx_editor/mpx_editor.dart' show EditContentKind;
import 'package:panel_shell/panel_shell.dart';

/// The chat's panel pages in a sheet over the media editor: the stickers and
/// the emoji, one of which is laid over the picture.
///
/// The first pick closes the sheet with it; a burst of taps picks one.
class EditorContentSheet extends StatefulWidget {
  /// The pages of [content], opening on those of [kind].
  const EditorContentSheet({
    required this.content,
    required this.kind,
    super.key,
  });

  /// The app's content.
  final PanelContent content;

  /// What was asked for.
  final EditContentKind kind;

  /// The share of the screen the sheet's pages take.
  static const double heightFactor = 0.6;

  /// Opens the sheet over [context]; completes with what was picked,
  /// or with null.
  static Future<ContentPicked?> show(
    BuildContext context, {
    required PanelContent content,
    required EditContentKind kind,
  }) => ChromeSheetRoute.show<ContentPicked>(
    context,
    opening: const ChromeSheetOpening.slide(
      open: AppSheet.openDuration,
      close: AppSheet.closeDuration,
    ),
    barrierColor: Colors.black54,
    builder: (context) => ChromeSheet(
      grabHandle: true,
      maxWidth: AppSheet.maxWidth,
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          height: math.max(
            240,
            MediaQuery.sizeOf(context).height * heightFactor,
          ),
          child: EditorContentSheet(content: content, kind: kind),
        ),
      ),
    ),
  );

  @override
  State<EditorContentSheet> createState() => _EditorContentSheetState();
}

class _EditorContentSheetState extends State<EditorContentSheet> {
  EditorContentPages? _pages;

  EditorContentPages _open() => EditorContentPages(
    content: widget.content,
    kind: widget.kind,
    view: View.of(context),
    onPicked: (picked) {
      if (mounted) Navigator.of(context).pop(picked);
    },
  );

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PanelShell(
    controller: (_pages ??= _open()).shell,
    background: Colors.transparent,
  );
}
