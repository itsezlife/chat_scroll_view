import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view_example/src/feature/message/model/message_sounds.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';

/// Opens what is played once from its row.
abstract final class OnceOpening {
  /// Whether a tap on [item] is one for its surface.
  static bool takes(MediaItem item) =>
      item.lifetime == MediaLifetime.once &&
      (item.kind == MediaItemKind.voice || item.kind == MediaItemKind.round);

  /// Opens [item] of the row at [context], which gives it to [anchor]'s place
  /// back. A voice's bubble is built by [bubble], by the surface's policy over
  /// [policy]. Why it did not open is said by [sounds].
  static void open(
    BuildContext context, {
    required MessageSounds sounds,
    required MediaItem item,
    required MessageMediaPolicy policy,
    required ValueGetter<ViewOnceAnchor?> anchor,
    required Widget Function(BuildContext context, MessageMediaPolicy policy)
    bubble,
  }) {
    final request = sounds.onceOf(item.id);
    if (request == null) return;
    final once = sounds.once;
    if (once == null) {
      return sounds.onceRefused(request, ViewOnceRefusal.unplayable);
    }
    unawaited(
      ViewOnceSurface.open(
        context,
        once: once,
        request: request,
        style: ViewOnceStyle.of(sounds.platform),
        anchor: anchor,
        onRefused: (refusal) => sounds.onceRefused(request, refusal),
        message: (context, surface) => request.isRound
            ? _RoundStill(item)
            : bubble(context, ViewOnceMedia.over(policy, surface.style)),
      ),
    );
  }
}

/// The still picture of a round video.
class _RoundStill extends StatelessWidget {
  const _RoundStill(this.item);

  final MediaItem item;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => ContentAssetView(
      content: item.descriptor.key,
      preset: ContentAssetPresets.roundVideo(
        diameter: math.max(1, constraints.maxWidth),
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
        autoplay: false,
      ),
    ),
  );
}
