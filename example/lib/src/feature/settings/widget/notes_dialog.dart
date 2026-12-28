import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/link_url_dialog.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show RichClipboard;
import 'package:flutter/material.dart';

/// The notes field.
///
/// The chat's composer keeps lists off, as a chat does; this is the one field
/// of the app that edits them (`ComposerTextController(lists: true)`): typed
/// `- `, `* ` and `1. ` markers, Enter, Backspace and Tab in an item, and the
/// Bullet and Numbered items of the selection menu.
class NotesDialog extends StatefulWidget {
  const NotesDialog._({required this.clipboard});

  /// What the field pastes from and copies to.
  final RichClipboard clipboard;

  /// Shows the field over [context]'s page; done once it is closed.
  static Future<void> show(
    BuildContext context, {
    required RichClipboard clipboard,
  }) => ChromeAlert.open<void>(
    context,
    barrierLabel: ChromeStringsScope.of(context).panel.cancelAction,
    builder: (context) => NotesDialog._(clipboard: clipboard),
  );

  @override
  State<NotesDialog> createState() => _NotesDialogState();
}

class _NotesDialogState extends State<NotesDialog> {
  late final ComposerController _composer = ComposerController(
    text: ComposerTextController(lists: true),
    clipboard: widget.clipboard,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _composer.text.entityStyles = ComposerEntityStyles.fromTokens(
      ChromeThemeScope.composerOf(context),
    );
  }

  @override
  void dispose() {
    _composer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.of(context);
    final palette = ChromeThemeScope.paletteOf(context);
    final text = ChromeTypography.of(
      context,
    ).copyWith(color: palette.onSurface);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: ChromeBox(
        maxWidth: 420,
        maxHeight: 360,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                child: Text(
                  context.l10n.pageNotes,
                  style: text.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: Text(
                  context.l10n.notesHint,
                  style: text.copyWith(fontSize: 16),
                ),
              ),
              const Spacer(),
              ComposerView(
                controller: _composer,
                safeAreaBottom: 0,
                spec: ComposerSpec(
                  formatting: ComposerFormattingOption.all,
                  linkPrompt: LinkUrlDialog.promptOver(widget.clipboard),
                  backPriority: ComposerSession.claimBack,
                  actions: [
                    ActionDescriptor(
                      id: 'close',
                      icon: ChromeIconId.close,
                      semanticLabel: strings.panel.cancelAction,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
