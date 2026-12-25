import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_controls.dart';
import 'package:attach_sheet/src/box/confirm_box_dialogs.dart';
import 'package:attach_sheet/src/box/confirm_box_item_frame.dart';
import 'package:attach_sheet/src/box/confirm_box_picture.dart';
import 'package:attach_sheet/src/box/confirm_box_pictures.dart';
import 'package:attach_sheet/src/box/confirm_box_slots.dart';
import 'package:attach_sheet/src/files/attach_file_skin.dart';
import 'package:attach_sheet/src/policy/confirm_box_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:mpx_ui/mpx_ui.dart' show FileRow;

/// A file, or media that goes as one: the media set's file row, its picture over
/// the badge where it has one, and the first line of its own caption.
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
    final scaler = MediaQuery.textScalerOf(context);
    final captionStyle = ChromeTypography.of(
      context,
    ).copyWith(color: colors.title).merge(style.caption);
    final hasCaption = caption != null && caption.trim().isNotEmpty;
    final captionHeight = hasCaption
        ? scaler.scale(captionStyle.fontSize ?? kDefaultFontSize) *
              style.captionLine
        : 0.0;
    // What the buttons cover at the row's end is kept clear in every row, so a
    // name's ending is never under the pill, nor the name cut anew as it shows.
    final count = ConfirmBoxItemButton.of(box, item).length;
    final taken = switch (style.buttons) {
      final buttons? => buttons.extent * count + buttons.gap,
      null => box.style.pill.button * count + 2 * box.style.pill.inset,
    };
    final row = style.file.copyWith(endInset: taken);
    final height = style.heightAt(scaler);
    final hasPicture =
        item.kind.isMedia &&
        (slots.thumbnail != null || box.pictures.of(item) != null);
    return ConfirmBoxItemFrame(
      key: ValueKey('confirm-box-row-${item.id}'),
      item: item,
      size: Size(
        width,
        height + (hasCaption ? style.captionGap + captionHeight : 0),
      ),
      slots: slots,
      rowButtons: style.buttons,
      child: Stack(
        children: [
          PositionedDirectional(
            start: 0,
            end: 0,
            top: 0,
            child: FileRow(
              key: ValueKey('confirm-box-file-${item.id}'),
              name: item.facts.name ?? '',
              subtitle: switch (item.effectiveByteSize) {
                final bytes? => ChromeStringsScope.mediaOf(context).size(bytes),
                null => null,
              },
              style: row,
              tokens: AttachFileSkin.rowTokensOf(context),
            ),
          ),
          // Media that goes as a file has its picture over the badge.
          if (hasPicture)
            PositionedDirectional(
              start: row.badgeStart,
              top: row.badgeTop,
              width: row.badgeExtent,
              height: row.badgeExtent,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(row.badgeRadius),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ConfirmBoxThumb(
                      item: item,
                      size: Size.square(row.badgeExtent),
                      slots: slots,
                    ),
                    if (ConfirmBoxPictures.editedOf(item) != null)
                      PositionedDirectional(
                        start: box.style.mark.inset,
                        bottom: box.style.mark.inset,
                        child: const ConfirmBoxEditMark(),
                      ),
                  ],
                ),
              ),
            ),
          if (box.style.itemActions == ConfirmBoxItemActions.pillAndMenu &&
              box.isFile(item))
            PositionedDirectional(
              start: row.textStart,
              end: taken,
              top: item.effectiveByteSize == null
                  ? (height - style.nameHeightAt(scaler)) / 2
                  : row.textTop,
              height: style.nameHeightAt(scaler),
              child: Semantics(
                button: true,
                label: ChromeStringsScope.attachOf(context).box.renameFile,
                child: ChromeInk(
                  key: ValueKey('confirm-box-name-${item.id}'),
                  color: colors.press,
                  borderRadius: BorderRadius.circular(_nameRadius),
                  onTap: () => unawaited(
                    ConfirmBoxScope.over(
                      context,
                      () => ConfirmBoxDialogs.rename(context, box, item),
                    ),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          if (hasCaption)
            PositionedDirectional(
              start: 0,
              end: 0,
              top: height + style.captionGap,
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

  // The corners of the ink on a name.
  static const double _nameRadius = 3;

  static final RegExp _lines = RegExp(r'\s*\n\s*');
}
