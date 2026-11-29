import 'package:flutter/widgets.dart';
import 'package:message_media/src/chrome/media_chrome_slots.dart';
import 'package:mpx_core/mpx_core.dart';

/// The per-item sent check: the status control showing its check
/// ([MediaStatusIcon.check]) while the item's upload has finished and its
/// album is not yet published (`AssetTransfer.sent`).
///
/// It is the same status control the upload's ring was, given a plain
/// [status], so the control keeps its state: the upload's cross turns into
/// the check and the ring goes, as the platform's style morphs them
/// (`MediaStatusStyle.checkDuration`). Once the album is published under
/// its server identity the transfer reads `none`, the cell's control reads
/// its binding again and the check goes (or turns into a video's play);
/// the picture stays the local one until the cache holds the server's.
abstract final class MediaSentCheck {
  /// What the control shows: the check, with no arc and no action.
  static const MediaStatus status = MediaStatus.icon(MediaStatusIcon.check);

  /// The default `MediaChromeSlots.sentCheck` slot: the status control
  /// showing [status] in place of the stock control (which shows nothing
  /// for a sent upload).
  static Widget builder(
    BuildContext context,
    MediaChromeData data,
    AssetLoadState state,
    Widget stock,
  ) => const MediaStatusControl(status: status);
}
