import 'package:flutter/widgets.dart';
import 'package:message_media/src/chrome/media_chrome_slots.dart';
import 'package:message_media/src/layout/media_layout.dart';
import 'package:mpx_core/mpx_core.dart';

/// The per-item sent check: the status control showing its check
/// ([MediaStatusIcon.check]) while the item's upload has finished and its
/// album is not yet published (`AssetTransfer.sent`).
///
/// Only an album's items show it ([shownIn]), on every platform: they wait
/// there for the rest of the album. A single item that is sent keeps the
/// stock control, the upload's cross over a full ring, until the server
/// answers and it is published; its cross still cancels the send.
///
/// It is the same status control the upload's ring was, given a plain
/// [status], so the control keeps its state: the upload's cross turns into
/// the check and the ring goes, as the platform's style morphs them
/// (`MediaStatusStyle.checkDuration`). Once the album is published under
/// its server identity the transfer reads `none`, the cell's control reads
/// its binding again and the check goes (or turns into a video's play);
/// the picture stays the local one until the cache holds the server's.
abstract final class MediaSentCheck {
  /// Whether a sent item of [block] shows the check in place of its status
  /// control: an album's item does (more than one cell), a single item does
  /// not. The cell, its status part and its taps read this one rule.
  static bool shownIn(MediaBlock block) => block.cells.length > 1;

  /// What the control shows: the check, with no arc and no action.
  static const MediaStatus status = MediaStatus.icon(MediaStatusIcon.check);

  /// The default `MediaChromeSlots.sentCheck` slot: the status control
  /// showing [status] in place of the stock control (which shows the
  /// upload's cross over a full ring for a sent upload).
  static Widget builder(
    BuildContext context,
    MediaChromeData data,
    AssetLoadState state,
    Widget stock,
  ) => const MediaStatusControl(status: status);
}
