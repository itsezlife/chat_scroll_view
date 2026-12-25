import 'dart:math' as math;

import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_spoiler_dust.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';

/// An album in the send box as the chat draws it once it is sent: the mosaic
/// of the message, and the particles over what is hidden.
abstract final class ChatBoxAlbum {
  /// The parts of the box of [family] for a chat whose messages are laid out by
  /// [media]. The web's box keeps its strip.
  static ConfirmBoxSlots slotsOf(
    BuildContext context,
    MessageMediaPolicy media, {
    required AttachSheetPolicy family,
  }) {
    if (family is AttachSheetPolicy$Web) return const ConfirmBoxSlots();
    final text = MediaLayoutText.of(context);
    final look = MediaSpoilerLook.of(media.family);
    return ConfirmBoxSlots(
      groupLayout: switch (media.layoutStep) {
        MediaLayoutPolicy(:final mosaicAlgorithm) => (sizes, width) => _arrange(
          mosaicAlgorithm,
          sizes,
          width,
          text,
        ),
        _ => null,
      },
      spoiler: (context, item) =>
          ChatSpoilerDust(look: look, seed: item.id.hashCode),
    );
  }

  static ConfirmBoxGroup _arrange(
    MosaicAlgorithm mosaic,
    List<Size?> sizes,
    double width,
    MediaLayoutText text,
  ) {
    if (sizes.length < 2) return ConfirmBoxGroup.squares(sizes, width);
    final items = [
      for (final (index, size) in sizes.indexed)
        MediaItem(
          id: MediaItemId('$index'),
          descriptor: ContentDescriptor(
            key: ContentKey.document('$index'),
            size: switch (size) {
              final size? => ContentSize(size.width.ceil(), size.height.ceil()),
              null => null,
            },
          ),
        ),
    ];
    final arranged = mosaic.arrange(
      items: items,
      width: width,
      input: MediaLayoutInput(items: items, availableWidth: width, text: text),
    );
    // A mosaic of narrow pictures stands in the middle.
    final side = math.max<double>(0, (width - arranged.size.width) / 2);
    return ConfirmBoxGroup(
      places: [
        for (final placement in arranged.placements)
          placement.rect.translate(side, 0),
      ],
      height: arranged.size.height,
    );
  }
}
