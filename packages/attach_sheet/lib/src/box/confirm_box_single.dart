import 'dart:math' as math;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_controls.dart';
import 'package:attach_sheet/src/box/confirm_box_item_frame.dart';
import 'package:attach_sheet/src/box/confirm_box_media.dart';
import 'package:attach_sheet/src/box/confirm_box_slots.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart' hide RichText;

/// A photo or a video on its own: in its size at once as that is read, and
/// settling to another one.
class ConfirmBoxSingle extends StatefulWidget {
  /// The picture of [item] in a box [width] wide.
  const ConfirmBoxSingle({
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
  State<ConfirmBoxSingle> createState() => _ConfirmBoxSingleState();
}

class _ConfirmBoxSingleState extends State<ConfirmBoxSingle> {
  final ConfirmBoxReading _reading = ConfirmBoxReading();

  @override
  Widget build(BuildContext context) {
    final ConfirmBoxSingle(:item, :width, :slots) = widget;
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final style = box.style.single;
    final settle = box.style.group.settle.withSpeed(
      ChromeMotionScope.of(context).speed,
    );
    return ListenableBuilder(
      listenable: box.pictures,
      builder: (context, _) {
        final pixels = box.pictures.sizeOf(item);
        final isRead = _reading.reads({item.id: pixels});
        final size = style.fit(
          pixels,
          width,
          fills: item.kind != AttachKind.photo,
        );
        return TweenAnimationBuilder<Size?>(
          tween: SizeTween(end: size),
          duration: isRead ? Duration.zero : settle.duration,
          curve: settle.curve,
          child: ConfirmBoxMedia(item: item, size: size, slots: slots),
          builder: (context, at, child) {
            final picture = at ?? size;
            final place = Size(
              width,
              math.max(picture.height, style.minHeight),
            );
            return ConfirmBoxItemFrame(
              item: item,
              size: place,
              slots: slots,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(style.radius),
                child: ColoredBox(
                  color: colors.strip,
                  child: SizedBox.fromSize(
                    key: ValueKey('confirm-box-single-${item.id}'),
                    size: place,
                    child: Center(
                      child: SizedBox.fromSize(
                        key: ValueKey('confirm-box-picture-${item.id}'),
                        size: picture,
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Tells a picture whose size is read for the first time, which takes its place
/// at once, from one that got another size and settles.
final class ConfirmBoxReading {
  Set<AttachItemId> _unread = const {};

  /// Whether one of [sizes] was not known the last time and is now.
  bool reads(Map<AttachItemId, Size?> sizes) {
    final isRead = _unread.any((id) => sizes[id] != null);
    _unread = {
      for (final MapEntry(key: id, value: size) in sizes.entries)
        if (size == null) id,
    };
    return isRead;
  }
}
