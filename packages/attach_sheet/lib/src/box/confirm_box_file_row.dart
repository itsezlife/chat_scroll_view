import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_controls.dart';
import 'package:attach_sheet/src/box/confirm_box_dialogs.dart';
import 'package:attach_sheet/src/box/confirm_box_item_frame.dart';
import 'package:attach_sheet/src/box/confirm_box_picture.dart';
import 'package:attach_sheet/src/box/confirm_box_pictures.dart';
import 'package:attach_sheet/src/box/confirm_box_slots.dart';
import 'package:attach_sheet/src/policy/confirm_box_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart' hide RichText;

/// A file: its picture or its kind, its name and size, and the first line of
/// its own caption.
class ConfirmBoxFileRow extends StatelessWidget {
  /// The row of [item], [width] wide.
  const ConfirmBoxFileRow({
    required this.item,
    required this.width,
    required this.slots,
    super.key,
  });

  /// The item.
  final AttachItem item;

  /// How wide it is.
  final double width;

  /// The host's parts.
  final ConfirmBoxSlots slots;

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    return ListenableBuilder(
      listenable: ListenableBridge(box.selection.captionChanges),
      builder: (context, _) =>
          _build(context, box.selection.ownCaptionOf(item.id)?.plain),
    );
  }

  Widget _build(BuildContext context, String? caption) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final style = box.style.row;
    final face = ChromeTypography.of(context);
    final hasPicture = slots.thumbnail != null || box.pictures.of(item) != null;
    final layout = hasPicture ? style.picture : style.icon;
    final captionStyle = face
        .copyWith(color: colors.title)
        .merge(style.caption);
    final hasCaption = caption != null && caption.trim().isNotEmpty;
    final captionHeight = hasCaption
        ? MediaQuery.textScalerOf(
                context,
              ).scale(captionStyle.fontSize ?? kDefaultFontSize) *
              style.captionLine
        : 0.0;
    final buttons = style.buttons;
    final taken = buttons == null
        ? 0.0
        : buttons.extent * ConfirmBoxItemButton.of(box, item).length +
              buttons.gap;
    final nameStyle = face.copyWith(color: colors.title).merge(style.name);
    Widget name = _MiddleText(item.facts.name ?? '', style: nameStyle);
    if (box.style.itemActions == ConfirmBoxItemActions.pillAndMenu &&
        box.isFile(item)) {
      name = Semantics(
        button: true,
        child: ChromeInk(
          key: ValueKey('confirm-box-name-${item.id}'),
          color: colors.press,
          borderRadius: BorderRadius.circular(style.picture.radius),
          onTap: () => unawaited(
            ConfirmBoxScope.over(
              context,
              () => ConfirmBoxDialogs.rename(context, box, item),
            ),
          ),
          child: name,
        ),
      );
    }
    return ConfirmBoxItemFrame(
      key: ValueKey('confirm-box-row-${item.id}'),
      item: item,
      size: Size(
        width,
        layout.height + (hasCaption ? style.captionGap + captionHeight : 0),
      ),
      slots: slots,
      rowButtons: buttons,
      child: Stack(
        children: [
          PositionedDirectional(
            start: 0,
            top: (layout.height - layout.leading) / 2,
            width: layout.leading,
            height: layout.leading,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(layout.radius),
              child: hasPicture || !style.iconOnAccent
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        ConfirmBoxThumb(
                          item: item,
                          size: Size.square(layout.leading),
                          slots: slots,
                        ),
                        if (ConfirmBoxPictures.editedOf(item) != null)
                          PositionedDirectional(
                            start: box.style.mark.inset,
                            bottom: box.style.mark.inset,
                            child: const ConfirmBoxEditMark(),
                          ),
                      ],
                    )
                  : ColoredBox(
                      color: colors.accent,
                      child: Center(
                        child: ChromeIcon(
                          ConfirmBoxKindIcon.iconOf(item.kind),
                          size: style.iconSize,
                          color: colors.onAccent,
                        ),
                      ),
                    ),
            ),
          ),
          PositionedDirectional(
            start: layout.leading + layout.gap,
            end: taken,
            top: layout.nameTop ?? 0,
            height: layout.nameTop == null ? layout.height : null,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              heightFactor: layout.nameTop == null ? null : 1,
              child: name,
            ),
          ),
          if ((style.status, item.effectiveByteSize) case (
            final status?,
            final bytes?,
          ))
            PositionedDirectional(
              start: layout.leading + layout.gap,
              end: taken,
              top: layout.statusTop,
              child: Text(
                ChromeStringsScope.of(context).media.size(bytes),
                key: ValueKey('confirm-box-size-${item.id}'),
                maxLines: 1,
                style: face.copyWith(color: colors.muted).merge(status),
              ),
            ),
          if (hasCaption)
            PositionedDirectional(
              start: 0,
              end: 0,
              top: layout.height + style.captionGap,
              child: Text(
                caption.trim().replaceAll(_lines, ' '),
                key: ValueKey('confirm-box-row-caption-${item.id}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: captionStyle.copyWith(height: style.captionLine),
              ),
            ),
        ],
      ),
    );
  }

  static final RegExp _lines = RegExp(r'\s*\n\s*');
}

/// One line that loses its middle where it does not fit, so the ending of a
/// file name stays.
class _MiddleText extends StatelessWidget {
  const _MiddleText(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => Text(
        _fit(constraints.maxWidth, scaler, direction),
        semanticsLabel: text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.clip,
        style: style,
      ),
    );
  }

  String _fit(double width, TextScaler scaler, TextDirection direction) {
    final painter = TextPainter(
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    );
    bool fits(String text) {
      painter
        ..text = TextSpan(text: text, style: style)
        ..layout();
      return painter.width <= width;
    }

    try {
      if (fits(text)) return text;
      final letters = text.characters.toList();
      String cut(int kept) {
        final start = (kept / 2).ceil();
        return '${letters.take(start).join()}…'
            '${letters.skip(letters.length - (kept - start)).join()}';
      }

      var low = 0;
      var high = letters.length - 1;
      while (low < high) {
        final kept = (low + high + 1) ~/ 2;
        if (fits(cut(kept))) {
          low = kept;
        } else {
          high = kept - 1;
        }
      }
      return cut(low);
    } finally {
      painter.dispose();
    }
  }
}
