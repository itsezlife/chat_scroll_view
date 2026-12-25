import 'package:chat_scroll_view/chat_scroll_view.dart';

/// Where a chat opens: at a message with an alignment, or at a saved
/// Center Band.
sealed class ChatOpenPosition {
  const ChatOpenPosition();

  /// Opens with [ChatScrollController.jumpTo] on [anchor] at [alignment];
  /// [unreadBoundary] is the row that carries the unread separator, if any,
  /// [tailFitFraction] the jump's tail-or-target fraction, if any, and
  /// [pixelOffset] the additive inset after the alignment seat.
  const factory ChatOpenPosition.message({
    required int anchor,
    required double alignment,
    required int? unreadBoundary,
    double? tailFitFraction,
    double pixelOffset,
  }) = ChatOpenPosition$Message;

  /// Opens with [ChatScrollController.jumpToCenterBand] on [centerBand];
  /// [pendingBoundaryFrom] is the id a pending unread boundary searches
  /// from, if any.
  const factory ChatOpenPosition.centerBand({
    required ChatCenterBand centerBand,
    required int? pendingBoundaryFrom,
  }) = ChatOpenPosition$CenterBand;

  /// Alignment for an open at the last-read message: low in the band, so the
  /// messages after it show below.
  static const double lastReadAlignment = 0.8;

  /// Band alignment of the unread boundary row when the chat opens at it,
  /// page-down navigates to it, or the app resumes onto a boundary moved in
  /// the background: alignment `0` plus [unreadBoundaryPixelOffset].
  static const double unreadBoundaryAlignment = 0;

  /// Inset of the boundary row from the scroll-band top. Negative, so the
  /// row starts slightly above the band.
  static const double unreadBoundaryInsetFromListTop = -11;

  /// Room left above the boundary row for a pinned panel over the list top.
  /// Always added, whether or not a panel is showing.
  static const double unreadBoundaryPinnedPanelAllowance = 50;

  /// Additive [ChatScrollController.jumpTo] / [ChatScrollController.animateTo]
  /// `pixelOffset` for every open-at-bar placement: inset plus pinned-panel
  /// allowance (`−11 + 50 = 39`). Shared by open, resume-to-boundary, and
  /// page-down to the bar.
  static const double unreadBoundaryPixelOffset =
      unreadBoundaryInsetFromListTop + unreadBoundaryPinnedPanelAllowance;

  /// Tail-or-target fraction of an open at the unread boundary: unread
  /// content that fits in half the viewport opens at the tail instead.
  static const double unreadBoundaryTailFitFraction = 0.5;
}

/// An open at a message: the unread boundary at the unread alignment, the
/// tail, or the last-read message.
final class ChatOpenPosition$Message extends ChatOpenPosition {
  /// Opens at [anchor] with [alignment], the separator on [unreadBoundary].
  const ChatOpenPosition$Message({
    required this.anchor,
    required this.alignment,
    required this.unreadBoundary,
    this.tailFitFraction,
    this.pixelOffset = 0,
  });

  /// Message id handed to [ChatScrollController.jumpTo].
  final int anchor;

  /// Band alignment of [anchor] (`0` = band top, `1` = band bottom).
  final double alignment;

  /// Boundary row of the open, or `null` for no unread separator.
  final int? unreadBoundary;

  /// `tailFitFraction` handed to [ChatScrollController.jumpTo]: the open
  /// lands at the tail instead of [anchor] when the span from [anchor]'s
  /// body to the newest message fits in this fraction of the viewport.
  /// `null` for a plain jump.
  final double? tailFitFraction;

  /// Additive `pixelOffset` handed to [ChatScrollController.jumpTo] after
  /// the alignment seat. Open-at-bar uses
  /// [ChatOpenPosition.unreadBoundaryPixelOffset]; other opens leave `0`.
  final double pixelOffset;
}

/// An open that restores the reading position the reader left.
final class ChatOpenPosition$CenterBand extends ChatOpenPosition {
  /// Restores [centerBand]; the boundary is pending from
  /// [pendingBoundaryFrom].
  const ChatOpenPosition$CenterBand({
    required this.centerBand,
    required this.pendingBoundaryFrom,
  });

  /// Saved Center Band, applied as one layout navigation.
  final ChatCenterBand centerBand;

  /// First unread id: the pending boundary resolves to the first loaded
  /// incoming message at or after it. `null` when nothing is unread.
  final int? pendingBoundaryFrom;
}
