import 'dart:async';

import 'package:chat_composer/chat_composer.dart' show ComposerLinkPrompt;
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show RichClipboard;
import 'package:flutter/material.dart';

/// The dialog a composer asks for a link's URL with.
abstract final class LinkUrlDialog {
  /// The composer's question for a link's address (`ComposerSpec.linkPrompt`)
  /// as this dialog, with [clipboard]'s text offered; one at a time.
  static ComposerLinkPrompt promptOver(RichClipboard clipboard) =>
      (context, currentUrl) => AppNavigator.open(
        context,
        () => show(
          context,
          currentUrl: currentUrl,
          clipboardText: () async => (await clipboard.read())?.plain,
        ),
      );

  /// Asks for a link's URL in the shape of a "Create Link" dialog: one URL
  /// field, prefilled and selected, and a Paste
  /// chip over the field while it holds nothing worth keeping.
  ///
  /// Completes with the trimmed URL, or null when the user cancelled or left the
  /// field blank.
  ///
  /// - [currentUrl] is the target of the link being edited; the field starts
  ///   with it and the title says "edit". Without it the field starts with the
  ///   clipboard's text ([clipboardText], selected, so typing replaces it) or
  ///   with `http://`.
  /// - [clipboardText] is read once, before the dialog opens: the field's first
  ///   frame already holds what it will hold. A clipboard that fails reads as
  ///   empty, and the dialog still opens.
  static Future<String?> show(
    BuildContext context, {
    required Future<String?> Function() clipboardText,
    String? currentUrl,
  }) async {
    final clipboard = await _readClipboard(clipboardText);
    if (!context.mounted) return null;
    return ChromeAlert.open<String>(
      context,
      barrierLabel: ChromeStringsScope.of(context).panel.cancelAction,
      builder: (context) =>
          _LinkUrlDialog(currentUrl: currentUrl, clipboard: clipboard),
    );
  }

  static Future<String?> _readClipboard(Future<String?> Function() read) async {
    try {
      final text = await read();
      return text == null || text.trim().isEmpty ? null : text;
    } on Object catch (error, stackTrace) {
      // No clipboard is no Paste chip, not a dialog that never opens.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'chat_scroll_view_example',
          context: ErrorDescription('while reading the clipboard for a link'),
        ),
      );
      return null;
    }
  }
}

/// The field's text when the user has typed nothing.
const String _scheme = 'http://';

class _LinkUrlDialog extends StatefulWidget {
  const _LinkUrlDialog({required this.currentUrl, required this.clipboard});

  final String? currentUrl;
  final String? clipboard;

  @override
  State<_LinkUrlDialog> createState() => _LinkUrlDialogState();
}

class _LinkUrlDialogState extends State<_LinkUrlDialog>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _url;

  // 0 hidden, 1 shown: the chip's alpha, and its scale from 0.7.
  late final AnimationController _chip;

  @override
  void initState() {
    super.initState();
    final initial = widget.currentUrl ?? widget.clipboard ?? _scheme;
    _url = TextEditingController(text: initial)
      ..selection = TextSelection(baseOffset: 0, extentOffset: initial.length);
    _chip = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: _chipWanted ? 1 : 0,
    );
    _url.addListener(_onChanged);
  }

  @override
  void dispose() {
    _url.dispose();
    _chip.dispose();
    super.dispose();
  }

  // The chip offers the clipboard while there is nothing in the field but the
  // scheme it started with.
  bool get _chipWanted =>
      widget.clipboard != null && (_url.text.isEmpty || _url.text == _scheme);

  void _onChanged() {
    if (_chipWanted) {
      unawaited(_chip.forward());
    } else {
      unawaited(_chip.reverse());
    }
  }

  void _paste() {
    final text = widget.clipboard;
    if (text == null) return;
    _url.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _submit() {
    final url = _url.text.trim();
    Navigator.of(context).pop(url.isEmpty ? null : url);
  }

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.of(context);
    final palette = ChromeThemeScope.paletteOf(context);
    final editing = widget.currentUrl != null;
    return ChromeAlert(
      title: editing
          ? strings.formatting.editLinkAction
          : strings.formatting.createLinkAction,
      confirm: 'OK',
      cancel: strings.panel.cancelAction,
      destructive: false,
      onAnswer: (confirmed) {
        if (confirmed) {
          _submit();
        } else {
          Navigator.of(context).pop();
        }
      },
      content: SizedBox(
        height: _fieldHeight,
        child: Stack(
          alignment: AlignmentDirectional.centerEnd,
          children: [
            // The field's ink and selection handles need a material.
            Material(
              type: MaterialType.transparency,
              child: TextField(
                controller: _url,
                autofocus: true,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.done,
                style: ChromeTypography.of(context).copyWith(
                  fontSize: _fieldText,
                  color: palette.onSurface,
                  // The field asks for a baseline of a style that does not
                  // inherit.
                  textBaseline: TextBaseline.alphabetic,
                ),
                decoration: const InputDecoration(labelText: 'URL'),
                onSubmitted: (_) => _submit(),
              ),
            ),
            Positioned.directional(
              textDirection: Directionality.of(context),
              end: 0,
              bottom: _chipBottom,
              child: _PasteChip(
                progress: _chip,
                color: palette.accent,
                onTap: _paste,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const double _fieldHeight = 64;
  static const double _fieldText = 18;
  static const double _chipBottom = 10;
}

/// The Paste chip: 12 dp bold text on a 26 dp rounded tint, fading in and
/// growing from 0.7 on the ease-out-quint curve.
class _PasteChip extends StatelessWidget {
  const _PasteChip({
    required this.progress,
    required this.color,
    required this.onTap,
  });

  final Animation<double> progress;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: progress,
      curve: Curves.easeOutQuint,
    );
    return AnimatedBuilder(
      animation: curved,
      builder: (context, child) => IgnorePointer(
        ignoring: progress.value == 0,
        child: Opacity(
          opacity: curved.value.clamp(0.0, 1.0),
          child: Transform.scale(scale: 0.7 + 0.3 * curved.value, child: child),
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: ChromeInk(
          color: color.withValues(alpha: 0.12),
          hoverColor: color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: SizedBox(
            height: 26,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Center(
                widthFactor: 1,
                child: Text(
                  context.l10n.actionPaste,
                  style: ChromeTypography.of(context).copyWith(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
