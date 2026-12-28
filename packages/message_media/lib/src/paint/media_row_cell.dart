import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/chrome/media_viewer_fade.dart';
import 'package:message_media/src/layout/media_corner_radii.dart';
import 'package:message_media/src/layout/media_file_row.dart';
import 'package:message_media/src/layout/media_layout.dart';
import 'package:message_media/src/layout/media_layout_input.dart';
import 'package:message_media/src/layout/media_layout_text.dart';
import 'package:message_media/src/paint/media_box_cell.dart';
import 'package:message_media/src/paint/media_cell_builders.dart';
import 'package:message_media/src/paint/media_file_disc.dart';
import 'package:message_media/src/paint/middle_elided_text.dart';
import 'package:message_media/src/policy/media_file_stack_policy.dart';
import 'package:mpx_core/mpx_core.dart';

/// The default file row cell: its box (the file disc ([MediaFileDisc])
/// under the status control, or the thumbnail with the control centred on
/// it), the name, the info line and, where the platform draws one, the link
/// line, each where the file stack laid it out ([MediaFileRow]).
///
/// ## The box
///
/// Every row draws its box, whatever its file is and wherever it stands:
///
/// | Row | Picture drawn | Box |
/// | --- | --- | --- |
/// | not boxed | — | the disc, the control over it in the disc's colours |
/// | boxed | not yet, never (no decoder for its form), or none to draw (a type that is no picture) | the box fill in the thumbnail's corners where the policy fills an empty box, the disc centred on it, the control in the disc's colours |
/// | boxed, a picture | a preview or more | the picture, the stock control over it |
///
/// Which rows are boxed is the policy's (`MediaFileStackPolicy.box`):
/// every row on Android, so a file with nothing to show sits in a box as
/// large as a thumbnail; the desktop leaves an empty box unfilled, so such
/// a row shows its disc alone.
///
/// The control in the disc's colours is filled with the disc's colour and
/// draws its icon and arc in the disc's icon colour, so the disc's file
/// glyph shows only while the control shows nothing (the file is here, or
/// was sent). Without it a picture row whose picture is late or never
/// comes would draw an empty square, and the stock control's dark disc
/// would dim the file disc. The colours are the host's for the message's
/// side ([MediaFileRowColors]).
///
/// ## Under the viewer
///
/// While the media viewer stands over the row's item, the box alone is
/// hidden ([MediaViewerSourceScope]): the viewer's flight starts from the
/// box and lands on it, and the name, the info line and the caption stay
/// drawn through the open and the close. A host's own row cell reads the
/// same scope.
///
/// ## Drawing
///
/// The control and the thumbnail draw through the asset pipeline
/// (`ContentAssetView`), so they show the loading stages and the status
/// control of the media core. The name is cut in the middle to the lines the
/// layout gave it ([MiddleElidedText]), with the full name in a tooltip where
/// the policy says so. The info line shows the size at rest and the bytes
/// received of the total while they arrive, both worded by the host's media
/// strings. Text is drawn in the [MediaLayoutText] the layout measured with
/// (the chrome typography at the policy's sizes, under the platform's text
/// scaler); colours come from the ambient text colour unless given.
///
/// ## Right to left
///
/// A row whose policy mirrors it ([MediaFileRow.mirrorsInRtl]) is flipped in
/// a right-to-left list: the control at the right, the text aligned right.
/// Other rows keep their left-to-right layout in every list.
class MediaRowCell extends StatelessWidget {
  /// A row of [item] sized [size], laid out as [row].
  const MediaRowCell({
    required this.item,
    required this.size,
    required this.row,
    this.policy = const MediaFileStackPolicy.android(),
    this.radii = MediaCornerRadii.zero,
    this.neighbours = MediaNeighbours.bubble,
    this.downloadContext,
    this.nameColor,
    this.infoColor,
    this.linkColor,
    this.discColor,
    this.discIconColor,
    this.boxColor,
    this.skin,
    super.key,
  });

  /// The [MediaCellBuilder] of the default row.
  ///
  /// A layout step that reported no row geometry (a host's own step) gets
  /// the policy's row for the cell's width.
  static Widget builder(BuildContext context, MediaCellData data) =>
      MediaRowCell(
        item: data.item,
        size: data.cell.rect.size,
        row: rowOf(context, data),
        policy: data.fileStack ?? const MediaFileStackPolicy.android(),
        radii: data.cell.radii,
        neighbours: data.cell.neighbours,
        downloadContext: data.downloadContext,
        discColor: data.fileRowColors?.disc,
        discIconColor: data.fileRowColors?.discIcon,
        boxColor: data.fileRowColors?.back,
        skin: MediaBoxCell.skinOf(data),
      );

  /// The row geometry the default row of [data] draws by: the layout's, or,
  /// when the layout step reported none, the policy's row for the cell's
  /// width.
  static MediaFileRow rowOf(BuildContext context, MediaCellData data) {
    if (data.fileRow case final row?) return row;
    final policy = data.fileStack ?? const MediaFileStackPolicy.android();
    return policy
        .layout(
          [data.item],
          MediaLayoutInput(
            items: [data.item],
            availableWidth: data.cell.rect.width,
            text: MediaLayoutText.of(context),
          ),
          top: 0,
          topSide: data.cell.neighbours.top,
          bottomSide: data.cell.neighbours.bottom,
          isLastBlock: false,
        )
        .rows
        .single;
  }

  /// The item drawn.
  final MediaItem item;

  /// The row's size.
  final Size size;

  /// The row's laid-out geometry.
  final MediaFileRow row;

  /// The file rows' policy: type, thumbnail corners.
  final MediaFileStackPolicy policy;

  /// The row's corners.
  final MediaCornerRadii radii;

  /// What the row's sides touch, which a thumbnail's corners may follow.
  final MediaNeighbours neighbours;

  /// The class of conversation the file is shown in.
  final AutoDownloadContext? downloadContext;

  /// The name's colour; null is the ambient text colour.
  final Color? nameColor;

  /// The info line's colour; null is the ambient text colour at 60 %.
  final Color? infoColor;

  /// The link line's colour; null is the name's.
  final Color? linkColor;

  /// The fill of the file disc ([MediaFileDisc]) and of the status control
  /// drawn on it; null is the chrome palette's accent.
  final Color? discColor;

  /// The disc's file glyph and the control's icon and arc on the disc; null
  /// is white.
  final Color? discIconColor;

  /// The fill of a picture row's box while no picture is drawn; null is the
  /// disc's colour at 15 %.
  final Color? boxColor;

  /// The look of the row's status control (the policy's chrome slots, the
  /// sent check, none on a failed send); null keeps the loading style's.
  final AssetViewSkin? skin;

  /// The preset the row's control attaches with: the view's own binding of
  /// the item uses the same, so the two share one cache entry.
  static AssetPreset presetOf(MediaFileRow row) => AssetPreset(
    size: row.leading.size,
    spec: AssetSpec(
      pixelWidth: (row.leading.width * 3).round(),
      pixelHeight: (row.leading.height * 3).round(),
    ),
    profile: const AssetProfile(fit: AssetFit.cover),
  );

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context);
    final mirrored = row.mirrorsInRtl && direction == TextDirection.rtl;
    Rect place(Rect rect) =>
        row.placed(rect, width: size.width, direction: direction);
    final type = MediaLayoutText.of(context);
    final base = type.style;
    final strings = type.strings;
    final ambient = DefaultTextStyle.of(context).style.color;
    final nameColor = this.nameColor ?? ambient ?? const Color(0xFF000000);
    final infoColor =
        this.infoColor ?? nameColor.withValues(alpha: nameColor.a * 0.6);
    final nameStyle = policy.text.nameOver(base).copyWith(color: nameColor);
    final infoStyle = policy.text.infoOver(base).copyWith(color: infoColor);
    final linkStyle = policy.text
        .infoOver(base)
        .copyWith(color: linkColor ?? nameColor);
    final align = mirrored ? TextAlign.right : TextAlign.left;
    final preset = presetOf(row);
    return ClipRRect(
      borderRadius: _border(radii, mirrored: false),
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fromRect(
              rect: place(row.leading),
              child: ClipRRect(
                borderRadius: row.hasThumbnail
                    ? _border(
                        policy.thumbCorners.radiiOf(radii, neighbours),
                        mirrored: mirrored,
                      )
                    : BorderRadius.circular(row.leading.shortestSide / 2),
                // The viewer's copy stands over the box alone: the
                // name, the info and the link lines stay drawn beside it.
                child: Opacity(
                  key: const ValueKey('viewer-source'),
                  opacity: MediaViewerSourceScope.hiddenOf(context) ? 0 : 1,
                  child: _box(context, preset),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: place(row.name),
              child: MiddleElidedText(
                row.nameText,
                style: nameStyle,
                maxLines: row.nameLines,
                textAlign: align,
                tooltipWhenElided: policy.tooltipWhenElided,
                textScaler: type.scaler,
              ),
            ),
            Positioned.fill(
              child: AssetLoadStateBuilder(
                content: item.descriptor.key.mediaKey,
                preset: preset,
                scope: ContentAssetProvider.maybeOf(context)?.media,
                downloadContext: downloadContext,
                builder: (context, state, _) => Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fromRect(
                      rect: place(row.info),
                      child: Text(
                        _infoOf(state, strings),
                        style: infoStyle,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        textAlign: align,
                        textScaler: type.scaler,
                      ),
                    ),
                    if (row.link case final link?)
                      Positioned.fromRect(
                        rect: place(link),
                        child: Text(
                          _linkOf(state, strings),
                          style: linkStyle,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          textAlign: align,
                          textScaler: type.scaler,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The row's box: the picture with the stock control once a picture is
  /// drawn; otherwise the box fill (a picture row), the disc, and the
  /// control in the disc's colours (see the class's table).
  Widget _box(BuildContext context, AssetPreset preset) {
    final disc = discColor ?? ChromeThemeScope.paletteOf(context).accent;
    final icon = discIconColor ?? const Color(0xFFFFFFFF);
    final outer = MediaLoadingStyleScope.resolve(context);
    final outerSkin = MediaLoadingStyleScope.skinOf(context);
    final onDisc = outer.copyWith(
      status: outer.status.copyWith(
        discColor: disc,
        iconColor: icon,
        arcColor: icon,
      ),
    );
    // The control within the box: the whole box for a disc row, centred on
    // the thumbnail for a picture row.
    final control = row.control.shift(-row.leading.topLeft);
    return AssetLoadStateBuilder(
      content: item.descriptor.key.mediaKey,
      preset: preset,
      scope: ContentAssetProvider.maybeOf(context)?.media,
      downloadContext: downloadContext,
      builder: (context, state, _) {
        // A box draws a picture only for a file that has one: a type that
        // is no picture keeps its disc, however much of it is here.
        final drawn =
            row.hasThumbnail &&
            MediaFileStackPolicy.hasThumbnail(item) &&
            state.stage != AssetStage.none;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (row.hasThumbnail && !drawn && policy.box.fillsEmptyBox)
              ColoredBox(
                key: const ValueKey('file-box'),
                color: boxColor ?? disc.withValues(alpha: 0.15),
              ),
            if (!drawn)
              Positioned.fromRect(
                key: const ValueKey('file-disc'),
                rect: control,
                child: MediaFileDisc(color: disc, iconColor: icon),
              ),
            // The control takes no pointer: its taps are the view's body
            // part hits (`MediaPart.status`), arbitrated by the viewport.
            // Its scope is always there (the style changes, not the tree),
            // so the view keeps its element and binding when the picture
            // arrives.
            IgnorePointer(
              key: const ValueKey('file-view'),
              child: MediaLoadingStyleScope(
                style: (_) => drawn ? outer : onDisc,
                skin: outerSkin,
                child: ContentAssetView(
                  content: item.descriptor.key,
                  preset: preset,
                  status: const MediaStatusMode.control(),
                  downloadContext: downloadContext,
                  skin: skin,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// The info line: the bytes received of the total while they arrive, the
  /// row's resting text otherwise.
  String _infoOf(AssetLoadState state, MediaStrings strings) =>
      switch (state.transfer) {
        AssetTransfer$Receiving(:final received, total: final total?) =>
          strings.fileProgress(strings.size(received), strings.size(total)),
        _ => row.infoText,
      };

  String _linkOf(AssetLoadState state, MediaStrings strings) => switch (state) {
    AssetLoadState(:final transfer) when transfer.isActive =>
      strings.fileCancel,
    AssetLoadState(shown: true) => strings.fileOpenWith,
    _ => strings.fileDownload,
  };

  static BorderRadius _border(
    MediaCornerRadii radii, {
    required bool mirrored,
  }) => mirrored
      ? BorderRadius.only(
          topLeft: Radius.circular(radii.topRight),
          topRight: Radius.circular(radii.topLeft),
          bottomLeft: Radius.circular(radii.bottomRight),
          bottomRight: Radius.circular(radii.bottomLeft),
        )
      : BorderRadius.only(
          topLeft: Radius.circular(radii.topLeft),
          topRight: Radius.circular(radii.topRight),
          bottomLeft: Radius.circular(radii.bottomLeft),
          bottomRight: Radius.circular(radii.bottomRight),
        );
}

/// The colours of a file row's box for one side of the conversation: the
/// disc, its icon (the file glyph, and the status control's icon and arc on
/// the disc), and the box fill a picture row shows while no picture is
/// drawn.
///
/// The reference fills an incoming disc with the accent and draws its icon
/// white; on an outgoing bubble in the accent, the disc takes the bubble's
/// text colour and its icon the bubble's colour, and the box fill is the
/// disc's colour faint over the bubble. A null colour keeps the row's
/// default ([MediaRowCell.discColor], [MediaRowCell.discIconColor],
/// [MediaRowCell.boxColor]).
@immutable
final class MediaFileRowColors {
  /// Colours of the given parts.
  const MediaFileRowColors({
    this.disc,
    this.discIcon,
    this.back,
    this.seekPlayed,
    this.seekBuffered,
    this.seekTrack,
  });

  /// The disc's fill and the control's on it.
  final Color? disc;

  /// The file glyph's colour and the control's icon and arc on the disc.
  final Color? discIcon;

  /// A picture row's box fill while no picture is drawn.
  final Color? back;

  /// The played share of an audio row's seek line and its thumb; null is the
  /// disc's colour.
  final Color? seekPlayed;

  /// The share of the seek line that can play without waiting; null is
  /// [seekPlayed] at 50 %.
  final Color? seekBuffered;

  /// The rest of the seek line; null is [seekPlayed] at 30 %.
  final Color? seekTrack;

  @override
  bool operator ==(Object other) =>
      other is MediaFileRowColors &&
      other.disc == disc &&
      other.discIcon == discIcon &&
      other.back == back &&
      other.seekPlayed == seekPlayed &&
      other.seekBuffered == seekBuffered &&
      other.seekTrack == seekTrack;

  @override
  int get hashCode =>
      Object.hash(disc, discIcon, back, seekPlayed, seekBuffered, seekTrack);
}
