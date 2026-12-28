import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/message/model/message_sounds.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';

/// A round video as its row draws it: its still picture, and what lies over
/// that.
typedef OnceRound = ({Widget still, ViewOnceRoundRow row});

/// Opens what is played once from its row.
abstract final class OnceOpening {
  /// Whether a tap on [item] is one for its surface.
  static bool takes(MediaItem item) =>
      item.lifetime == MediaLifetime.once &&
      (item.kind == MediaItemKind.voice || item.kind == MediaItemKind.round);

  /// Opens [item] of the row at [context], which gives it to [anchor]'s place
  /// back. A voice's bubble is built by [bubble], by the surface's policy over
  /// [policy]; a round video is drawn by its [round]. Why it did not open is
  /// said by [sounds].
  static void open(
    BuildContext context, {
    required MessageSounds sounds,
    required MediaItem item,
    required MessageMediaPolicy policy,
    required ValueGetter<ViewOnceAnchor?> anchor,
    required Widget Function(BuildContext context, MessageMediaPolicy policy)
    bubble,
    OnceRound? round,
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
        round: round?.row,
        message: (context, surface) => switch (round) {
          final round? => round.still,
          null => bubble(context, ViewOnceMedia.over(policy, surface.style)),
        },
      ),
    );
  }
}
