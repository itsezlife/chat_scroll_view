import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_controller.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter/services.dart';

/// The questions a confirm box asks about one item, each in a chrome alert.
abstract final class ConfirmBoxDialogs {
  /// Asks for a new name of [item] of [box], its ending left as it is.
  static Future<void> rename(
    BuildContext context,
    ConfirmBoxController box,
    AttachItem item,
  ) => ChromeAlert.open<void>(
    context,
    barrierLabel: ChromeStringsScope.attachOf(context).cancelAction,
    builder: (context) => _Rename(box: box, item: item),
  );

  /// Asks for [item]'s own caption.
  static Future<void> caption(
    BuildContext context,
    ConfirmBoxController box,
    AttachItem item,
  ) => ChromeAlert.open<void>(
    context,
    barrierLabel: ChromeStringsScope.attachOf(context).cancelAction,
    builder: (context) => _Caption(box: box, item: item),
  );
}

class _Rename extends StatefulWidget {
  const _Rename({required this.box, required this.item});

  final ConfirmBoxController box;
  final AttachItem item;

  @override
  State<_Rename> createState() => _RenameState();
}

class _RenameState extends State<_Rename> {
  late final String _ending = ConfirmBoxController.nameOf(widget.item).ending;
  late final TextEditingController _name = TextEditingController.fromValue(
    switch (ConfirmBoxController.nameOf(widget.item).stem) {
      final stem => TextEditingValue(
        text: stem,
        selection: TextSelection(baseOffset: 0, extentOffset: stem.length),
      ),
    },
  );
  bool _isAnswered = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  // The alert's own signature.
  // ignore: avoid_positional_boolean_parameters
  void _answer(bool save) {
    if (_isAnswered) return;
    if (save && !widget.box.rename(widget.item.id, _name.text)) return;
    _isAnswered = true;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.attachOf(context);
    final palette = ChromeThemeScope.paletteOf(context);
    return ChromeAlert(
      title: strings.box.renameTitle,
      confirm: strings.box.save,
      cancel: strings.cancelAction,
      destructive: false,
      onAnswer: _answer,
      content: Material(
        type: MaterialType.transparency,
        child: TextField(
          key: const ValueKey('confirm-box-name'),
          controller: _name,
          autofocus: true,
          cursorColor: palette.accent,
          inputFormatters: [
            LengthLimitingTextInputFormatter(
              widget.box.style.nameLimit - _ending.length,
            ),
          ],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _answer(true),
          style: ChromeTypography.of(context)
              .copyWith(
                color: palette.onSurface,
                textBaseline: TextBaseline.alphabetic,
              )
              .merge(widget.box.style.dialog.name),
        ),
      ),
    );
  }
}

class _Caption extends StatefulWidget {
  const _Caption({required this.box, required this.item});

  final ConfirmBoxController box;
  final AttachItem item;

  @override
  State<_Caption> createState() => _CaptionState();
}

class _CaptionState extends State<_Caption> {
  late final ComposerTextController? _text = widget.box.host
      .createCaptionText();
  final FocusNode _focus = FocusNode(debugLabel: 'ItemCaption');
  late final ComposerController _caption = ComposerController(
    text: _text,
    focusNode: _focus,
    clipboard: widget.box.host.captionClipboard,
  )..restore(widget.box.selection.captionOf(widget.item.id));
  bool _isAnswered = false;

  int get _limit => widget.box.panel.captionLimit;

  @override
  void dispose() {
    _caption.dispose();
    _focus.dispose();
    _text?.dispose();
    super.dispose();
  }

  // The alert's own signature.
  // ignore: avoid_positional_boolean_parameters
  void _answer(bool save) {
    if (_isAnswered) return;
    if (save) {
      if (_caption.length > _limit) return;
      widget.box.selection.setCaptionOf(widget.item, _caption.richText);
    }
    _isAnswered = true;
    Navigator.of(context).pop();
  }

  KeyEventResult _key(FocusNode _, KeyEvent event) {
    final composing = _caption.text.value.composing;
    final isEnter = switch (event) {
      KeyDownEvent(
        logicalKey: LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter,
      ) =>
        !HardwareKeyboard.instance.isShiftPressed,
      _ => false,
    };
    if (!isEnter || (composing.isValid && !composing.isCollapsed)) {
      return KeyEventResult.ignored;
    }
    _answer(true);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.attachOf(context);
    final palette = ChromeThemeScope.paletteOf(context);
    return ChromeAlert(
      title: strings.box.editCaption,
      confirm: strings.box.save,
      cancel: strings.cancelAction,
      destructive: false,
      onAnswer: _answer,
      content: Material(
        type: MaterialType.transparency,
        child: Focus(
          onKeyEvent: _key,
          child: ComposerFormField(
            key: const ValueKey('confirm-box-item-caption'),
            controller: _caption,
            autofocus: true,
            minLines: 1,
            maxLines: widget.box.style.dialog.maxLines,
            maxLength: _limit,
            // Nothing is counted until the caption is over the limit.
            buildCounter:
                (
                  context, {
                  required currentLength,
                  required maxLength,
                  required isFocused,
                }) => currentLength > _limit
                ? Text('${_limit - currentLength}')
                : const SizedBox.shrink(),
            style: ChromeTypography.of(context)
                .copyWith(
                  color: palette.onSurface,
                  textBaseline: TextBaseline.alphabetic,
                )
                .merge(widget.box.style.dialog.caption),
            decoration: InputDecoration(hintText: strings.captionPlaceholder),
          ),
        ),
      ),
    );
  }
}
