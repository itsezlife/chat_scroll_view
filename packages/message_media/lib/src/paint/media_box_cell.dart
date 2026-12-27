import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/chrome/media_baked_blur.dart';
import 'package:message_media/src/chrome/media_cell_chrome.dart';
import 'package:message_media/src/chrome/media_chrome_slots.dart';
import 'package:message_media/src/chrome/media_countdown_ring.dart';
import 'package:message_media/src/chrome/media_spoiler_cover.dart';
import 'package:message_media/src/chrome/media_spoiler_reveal.dart';
import 'package:message_media/src/chrome/media_veil.dart';
import 'package:message_media/src/diagnostics/media_build_guard.dart';
import 'package:message_media/src/diagnostics/media_op.dart';
import 'package:message_media/src/layout/media_corner_radii.dart';
import 'package:message_media/src/layout/media_layout.dart';
import 'package:message_media/src/outgoing/media_send_state.dart';
import 'package:message_media/src/outgoing/media_sent_check.dart';
import 'package:message_media/src/paint/media_cell_builders.dart';
import 'package:message_media/src/paint/media_stillness_view.dart';
import 'package:message_media/src/policy/row/media_round_row_policy.dart';
import 'package:mpx_core/mpx_core.dart';

/// The default box cell: a photo, video or animation drawn through the
/// asset pipeline in its rounded rect.
///
/// The picture is a `ContentAssetView` of the item's content, so it shows the
/// loading stages (preview, thumbnail, content), the status control and the
/// badge of the media core; this package draws no placeholder of its own.
/// A failed load keeps the best stage it reached, and the status control
/// offers download again.
///
/// ## Fit
///
/// The cell's fit is decided for the picture's size ([MediaFit.drawIn]):
/// cropped to the box, or drawn whole over bars filled with a blur of the
/// same picture, which shows its preview or thumbnail stage blurred until
/// the content arrives. The bars draw the same cache entry as the picture,
/// so they cost no second decode.
///
/// ## Binding
///
/// A photo decodes only as large as the cell draws it
/// (`ContentAssetPresets.messagePicture`: covering a cropped cell, fitted
/// in one with bars, on the core's size ladder, at most [decodeExtent]),
/// so a long chat keeps many times more of them decoded for the scroll
/// back than at the photo's own size. A video or animation decodes at the
/// core's animation size, whatever the cell. A cell that moves keeps its
/// binding; one that grows past a rung of the ladder attaches the larger
/// decode, and one that shrinks draws the decode it has.
///
/// ## Chrome
///
/// The badge and the status control are the policy's chrome slots
/// (`MediaChromeSlots.infoBadge`, `statusControl`), given the stock part of
/// the loading stages through the asset view's skin ([skinOf]). The status
/// control fades with the cell's `MediaControlsScope` (a spoiler's reveal)
/// and takes no pointer: its taps are the view's body part hits.
///
/// ## Veiled
///
/// An item that goes after it is opened (`MediaItem.isVeiled`) draws the
/// spoiler slot's cover between its picture and its controls, for good: a
/// flame in the status control's place once it is here, and its corner
/// (`MediaChromeSlots.veil`). It never plays inline.
///
/// ## Uploads
///
/// The status control attaches as a surface that tracks its transfer, so
/// in a scope with tracked transfers (`ContentAssetScope.withMedia
/// (tracked:)`) an item whose content is the source of an upload shows it:
/// the ring at its least sweep and an upload's cancel while it waits to send
/// (`AssetTransfer.waitingToSend`, queued behind the message's other items or
/// still being prepared), the ring with the bytes sent while it is
/// `AssetTransfer.sending`, then, while it is `sent` and until the content
/// is published and the transfer reads `none`: in an album the sent check
/// (`MediaChromeSlots.sentCheck`, [MediaSentCheck.shownIn]), where its
/// finished items wait for the rest; a single item keeps the upload's cross
/// over a full ring while its message waits for the server, on every
/// platform. The default check is the same status control, so the cross
/// turns into it. A message whose send failed shows no control.
///
/// ## Press
///
/// The picture has no press visual; the status control's own feedback is
/// the control's.
class MediaBoxCell extends StatelessWidget {
  /// A box of [item] sized [size], rounded by [radii], drawn as [fit] says.
  const MediaBoxCell({
    required this.item,
    required this.size,
    this.radii = MediaCornerRadii.zero,
    this.fit = const MediaFit.crop(),
    this.autoplay = false,
    this.downloadContext,
    this.barsBlurSigma = 24,
    this.skin,
    this.stands = false,
    this.veil,
    this.running,
    super.key,
  });

  /// The [MediaCellBuilder] of the default box.
  static Widget builder(BuildContext context, MediaCellData data) =>
      MediaStillnessView(
        item: data.item,
        stills: data.autoplay
            ? data.rows?.round.stills ?? MediaStillness.none
            : MediaStillness.none,
        builder: (context, {required stands}) => MediaBoxCell(
          item: data.item,
          size: data.cell.rect.size,
          radii: data.cell.radii,
          fit: data.cell.fit ?? const MediaFit.crop(),
          autoplay: data.autoplay,
          downloadContext: data.downloadContext,
          skin: skinOf(data),
          stands: stands,
          veil: data.item.isVeiled && data.sendState != MediaSendState.failed
              ? data.chrome?.veil ?? const MediaVeilLook()
              : null,
          running: data.countdown,
        ),
      );

  /// The asset view skin of [data]'s chrome slots: the info badge and the
  /// status control built by the slots over the stock parts, the status
  /// control faded by the cell's `MediaControlsScope`. A sent upload shows
  /// the sent check in the control's place, and a failed send no control.
  /// A slot that throws is reported (`media` / `cellFailed`) and the stock
  /// part shows.
  ///
  /// [keepsFailed] shows the control of a failed send too: a row that plays
  /// plays what is on the device, sent or not.
  static AssetViewSkin skinOf(MediaCellData data, {bool keepsFailed = false}) {
    final chrome = MediaChromeData(
      cell: data.cell,
      item: data.item,
      family: data.family,
      downloadContext: data.downloadContext,
    );
    final slots = data.chrome;
    Widget guarded(
      MediaBuilder name,
      MediaLoadSlotBuilder? slot,
      BuildContext context,
      AssetLoadState state,
      Widget stock,
    ) => switch (slot) {
      final slot? => MediaBuildGuard.run(
        name,
        item: data.item,
        correlation: data.correlation,
        build: () => slot(context, chrome, state, stock),
        fallback: stock,
      ),
      null => stock,
    };

    final veiled = data.item.isVeiled;
    return AssetViewSkin(
      // Under the badge and the control, over the picture: what it covers is
      // never seen in the row.
      reveal: veiled
          ? (context, state, picture) => Stack(
              fit: StackFit.expand,
              children: [picture, veilOf(context, data)],
            )
          : null,
      badge: (context, state, stock) => guarded(
        MediaBuilder.infoBadge,
        slots?.infoBadge,
        context,
        state,
        stock,
      ),
      status: (context, state, stock) => switch ((
        data.sendState,
        state.transfer,
      )) {
        (MediaSendState.failed, _) when !keepsFailed => const SizedBox.shrink(),
        _ when veiled && state.status().icon == MediaStatusIcon.none =>
          _ControlsFade(child: MediaPictureRest._discOf(data)),
        (_, AssetTransfer$Sent()) when MediaSentCheck.shownIn(data.block) =>
          _ControlsFade(
            child: guarded(
              MediaBuilder.sentCheck,
              slots?.sentCheck ?? MediaSentCheck.builder,
              context,
              state,
              stock,
            ),
          ),
        _ => _ControlsFade(
          child: guarded(
            MediaBuilder.statusControl,
            slots?.statusControl,
            context,
            state,
            stock,
          ),
        ),
      },
    );
  }

  /// The cover of [data]'s item, one that goes after it is opened, over
  /// [cell], or over [data]'s own: the slots' spoiler, which nothing takes off.
  /// One that fails is opaque.
  static Widget veilOf(
    BuildContext context,
    MediaCellData data, {
    MediaCell? cell,
  }) {
    final covered = cell ?? data.cell;
    final slots = data.chrome;
    return MediaBuildGuard.run(
      MediaBuilder.spoiler,
      item: data.item,
      correlation: data.correlation,
      build: () => (slots?.spoiler ?? MediaSpoilerCover.builder)(
        context,
        MediaSpoilerData(
          chrome: MediaChromeData(
            cell: covered,
            item: data.item,
            family: data.family,
            downloadContext: data.downloadContext,
          ),
          reveal: kAlwaysDismissedAnimation,
          origin: covered.rect.size.center(Offset.zero),
          form: slots?.reveal ?? const MediaSpoilerReveal.circle(),
        ),
      ),
      fallback: const ColoredBox(color: Color(0xFF000000)),
    );
  }

  /// The preset the default box of [data] attaches its picture with: a
  /// binding the view takes for the item's status uses the same, so the two
  /// share one cache entry.
  static AssetPreset presetFor(
    MediaCellData data, {
    required double devicePixelRatio,
  }) {
    final cell = MediaBoxCell(
      item: data.item,
      size: data.cell.rect.size,
      fit: data.cell.fit ?? const MediaFit.crop(),
      autoplay: data.autoplay,
    );
    return cell.presetOf(
      cell._assetFit,
      animate: cell._animates,
      devicePixelRatio: devicePixelRatio,
    );
  }

  /// The longest side, in pixels, a photo is decoded at, however large its
  /// cell.
  static const int decodeExtent = ContentAssetPresets.messagePictureMaxExtent;

  /// The item drawn.
  final MediaItem item;

  /// The box's size.
  final Size size;

  /// The box's corners.
  final MediaCornerRadii radii;

  /// How a picture of another aspect is drawn.
  final MediaFit fit;

  /// Whether a video or animation plays inline, muted.
  final bool autoplay;

  /// The class of conversation the media is shown in.
  final AutoDownloadContext? downloadContext;

  /// The blur of the bars of a whole fit, in logical pixels.
  final double barsBlurSigma;

  /// The look of the picture's badge and status control; null keeps the
  /// closest loading style's.
  final AssetViewSkin? skin;

  /// Whether a video that plays by itself stands on its frame for now.
  final bool stands;

  /// The look of the corner of an item that goes after it is opened, or null
  /// for no corner.
  final MediaVeilLook? veil;

  /// The time such an item has left once it was opened; null before.
  final MediaRunningCountdown? running;

  /// The picture's own size, when its descriptor knows it.
  Size? get pictureSize => switch (item.descriptor.size) {
    ContentSize(:final width, :final height) => Size(
      width.toDouble(),
      height.toDouble(),
    ),
    null => null,
  };

  bool get _plays => item.kind.plays;

  bool get _animates => autoplay && _plays;

  AssetFit get _assetFit => switch (fit.drawIn(size, pictureSize)) {
    MediaFitDraw.crop => AssetFit.cover,
    MediaFitDraw.blurredBars => AssetFit.contain,
  };

  /// The preset the picture attaches with at [devicePixelRatio], drawn as
  /// [assetFit].
  ///
  /// The decode is the one the cell's own fit needs, whatever [assetFit]
  /// asks: the bars behind a picture drawn whole cover the cell with the
  /// picture's own decode, blurred, so the two are one cache entry.
  AssetPreset presetOf(
    AssetFit assetFit, {
    required bool animate,
    required double devicePixelRatio,
  }) {
    final profile = AssetProfile(animate: animate, fit: assetFit);
    if (_plays) return AssetPresets.animation(size: size, profile: profile);
    final decode = ContentAssetPresets.messagePicture(
      size: size,
      pictureSize: pictureSize,
      devicePixelRatio: devicePixelRatio,
      fit: _assetFit,
    );
    return AssetPreset(size: size, spec: decode.spec, profile: profile);
  }

  @override
  Widget build(BuildContext context) {
    final draw = fit.drawIn(size, pictureSize);
    final key = item.descriptor.key;
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final picture = TickerMode(
      enabled: !stands,
      child: ContentAssetView(
        content: key,
        preset: presetOf(
          _assetFit,
          animate: _animates,
          devicePixelRatio: devicePixelRatio,
        ),
        status: MediaStatusMode.control(
          playAction:
              item.kind == MediaItemKind.video && !autoplay && !item.isVeiled,
        ),
        badge: _plays && !item.isVeiled,
        downloadContext: downloadContext,
        holdsWhileTickersOff: stands,
        skin: skin,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(radii.topLeft),
        topRight: Radius.circular(radii.topRight),
        bottomLeft: Radius.circular(radii.bottomLeft),
        bottomRight: Radius.circular(radii.bottomRight),
      ),
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Keyed, so the picture keeps its element (and binding) when
            // the bars come or go.
            if (draw == MediaFitDraw.blurredBars)
              KeyedSubtree(
                key: const ValueKey('bars'),
                child: MediaBakedBlur(
                  sigma: barsBlurSigma,
                  child: ContentAssetView(
                    content: key,
                    preset: presetOf(
                      AssetFit.cover,
                      animate: false,
                      devicePixelRatio: devicePixelRatio,
                    ),
                    downloadContext: downloadContext,
                  ),
                ),
              ),
            KeyedSubtree(key: const ValueKey('picture'), child: picture),
            if (veil case final look?)
              _ControlsFade(
                child: _VeilCorner(
                  lifetime: item.lifetime,
                  look: look,
                  running: running,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The parts of a veiled item's cell as it stands at rest, each alone in a box
/// as large as the cell: for a surface that takes the item out of its row and
/// gives it back, so that it leaves with, and lands in, what the row draws.
@immutable
final class MediaPictureRest {
  const MediaPictureRest._(this._data);

  /// The parts of the cell of [data]; null for an item that is not veiled, or
  /// no picture.
  static MediaPictureRest? of(MediaCellData? data) => switch (data) {
    final data? when data.item.isVeiled && data.cell.kind.isPicture =>
      MediaPictureRest._(data),
    _ => null,
  };

  final MediaCellData _data;

  /// How large the cell is.
  Size get size => _data.cell.rect.size;

  /// The cover over its picture, without the cell's corners: the surface has
  /// its own.
  Widget get veil => Builder(
    builder: (context) => switch (MediaBoxCell.veilOf(
      context,
      _data,
      cell: _data.cell.copyWith(radii: MediaCornerRadii.zero),
    )) {
      final MediaSpoilerCover cover => MediaSpoilerCover.fading(cover),
      // One of the host's is the surface's to fade.
      final cover => cover,
    },
  );

  /// The flame, or the time it has left, in the middle. It takes no touch.
  Widget get control => IgnorePointer(child: _discOf(_data));

  /// The mark in the corner. It takes no touch.
  Widget get corner => IgnorePointer(
    child: _VeilCorner(
      lifetime: _data.item.lifetime,
      look: _data.chrome?.veil ?? const MediaVeilLook(),
      running: _data.countdown,
    ),
  );

  static Widget _discOf(MediaCellData data) => Center(
    child: MediaVeilDisc(
      lifetime: data.item.lifetime,
      look: data.chrome?.veil ?? const MediaVeilLook(),
      running: data.countdown,
    ),
  );
}

/// The corner of a veiled item, where the badge of another would be.
class _VeilCorner extends StatelessWidget {
  const _VeilCorner({
    required this.lifetime,
    required this.look,
    required this.running,
  });

  final MediaLifetime lifetime;
  final MediaVeilLook look;
  final MediaRunningCountdown? running;

  @override
  Widget build(BuildContext context) {
    final offset = MediaLoadingStyleScope.resolve(context).badge.offset;
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: EdgeInsets.only(left: offset.dx, top: offset.dy),
        child: MediaVeilCorner(
          lifetime: lifetime,
          look: look,
          running: running,
        ),
      ),
    );
  }
}

// The status control at the cell's controls opacity, never taking a pointer:
// the viewport owns every tap on the media and reports it as a body part
// hit, which the view turns into the download, cancel or retry. A detector of
// the control's own would win the tap from the viewport, in message selection
// too, where the tap must toggle the message.
class _ControlsFade extends StatelessWidget {
  const _ControlsFade({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final controls = MediaControlsScope.of(context);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: controls,
        builder: (context, child) =>
            Opacity(opacity: controls.value.clamp(0, 1), child: child),
        child: child,
      ),
    );
  }
}
