import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_group.dart';
import 'package:attach_sheet/src/panel/attach_panel.dart';
import 'package:flutter/widgets.dart';

/// Draws one item's picture in the box; the host's (from the intake file).
typedef ItemThumbnailBuilder =
    Widget Function(BuildContext context, AttachItem item);

/// What a host hides [picture], that of [item], under.
typedef ConfirmBoxSpoilerBuilder =
    Widget Function(BuildContext context, AttachItem item, Widget picture);

/// The entries a host adds to the menu of [item], before Delete.
typedef ConfirmBoxItemEntries =
    List<AttachMenuEntry> Function(BuildContext context, AttachItem item);

/// The parts of a confirm box a host gives.
@immutable
final class ConfirmBoxSlots {
  /// The stock parts, but for those given.
  const ConfirmBoxSlots({
    this.header,
    this.groupLayout,
    this.thumbnail,
    this.itemEntries,
    this.spoiler,
  });

  /// Between the title and the previews, as wide as the box: what the send
  /// answers, for one. Null for nothing.
  final WidgetBuilder? header;

  /// Where the pictures of a media group are; null for a strip of squares
  /// ([ConfirmBoxGroup.squares]).
  final ConfirmBoxGroupLayout? groupLayout;

  /// Draws the pictures; null for the picked file's own, drawn by the asset
  /// pipeline (`IntakeItems.route`).
  final ItemThumbnailBuilder? thumbnail;

  /// More entries for the menu of an item.
  final ConfirmBoxItemEntries? itemEntries;

  /// Draws a hidden picture, as large as it is, where the box veils them
  /// (`ConfirmBoxStyle.spoiler`); null for the stock veil in that look.
  final ConfirmBoxSpoilerBuilder? spoiler;
}
