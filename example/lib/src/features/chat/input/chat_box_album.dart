import 'dart:math' as math;

import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/scheduler.dart';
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
          _Particles(look: look, seed: item.id.hashCode),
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

class _Particles extends StatefulWidget {
  const _Particles({required this.look, required this.seed});

  final MediaSpoilerLook look;
  final int seed;

  @override
  State<_Particles> createState() => _ParticlesState();
}

class _ParticlesState extends State<_Particles>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<Duration> _time = ValueNotifier(Duration.zero);
  late final Ticker _ticker = createTicker((elapsed) => _time.value = elapsed);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isStill = ChromeMotionScope.of(context).speed.isInstant;
    if (isStill) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start().ignore();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: MediaSpoilerParticles(
      look: widget.look,
      seed: widget.seed,
      elapsed: _time,
    ),
  );
}
