import 'dart:math' as math;

import 'package:chat_scroll_view_example/src/common/widgets/example_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/dependencies.dart';
import 'package:chat_scroll_view_example/src/features/chat/edit/editor_content_pages.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:mpx_editor/mpx_editor.dart' show EditContentKind;
import 'package:panel_shell/panel_shell.dart';

/// The chat's panel pages in a sheet over the media editor: the stickers and
/// the emoji, one of which is laid over the picture.
///
/// The first pick closes the sheet with it; a burst of taps picks one.
class EditorContentSheet extends StatefulWidget {
  /// The pages of [dependencies], opening on those of [kind].
  const EditorContentSheet({
    required this.dependencies,
    required this.kind,
    super.key,
  });

  /// The app's content.
  final Dependencies dependencies;

  /// What was asked for.
  final EditContentKind kind;

  /// The share of the screen the sheet's pages take.
  static const double heightFactor = 0.6;

  /// Opens the sheet over [context]; completes with what was picked,
  /// or with null.
  static Future<ContentPicked?> show(
    BuildContext context, {
    required Dependencies dependencies,
    required EditContentKind kind,
  }) => ChromeSheetRoute.show<ContentPicked>(
    context,
    opening: const ChromeSheetOpening.slide(
      open: ExampleSheet.openDuration,
      close: ExampleSheet.closeDuration,
    ),
    barrierColor: Colors.black54,
    builder: (context) => ChromeSheet(
      grabHandle: true,
      maxWidth: ExampleSheet.maxWidth,
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          height: math.max(
            240,
            MediaQuery.sizeOf(context).height * heightFactor,
          ),
          child: EditorContentSheet(dependencies: dependencies, kind: kind),
        ),
      ),
    ),
  );

  @override
  State<EditorContentSheet> createState() => _EditorContentSheetState();
}

class _EditorContentSheetState extends State<EditorContentSheet> {
  late final EditorContentPages _pages = EditorContentPages(
    dependencies: widget.dependencies,
    kind: widget.kind,
    view: View.of(context),
    onPicked: (picked) {
      if (mounted) Navigator.of(context).pop(picked);
    },
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pages;
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      PanelShell(controller: _pages.shell, background: const Color(0x00000000));
}
