import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/chrome/media_baked_blur.dart';
import 'package:message_media/src/chrome/media_chrome_slots.dart';
import 'package:message_media/src/chrome/media_cover_fade.dart';
import 'package:message_media/src/chrome/media_spoiler_look.dart';
import 'package:message_media/src/chrome/media_spoiler_particles.dart';
import 'package:message_media/src/chrome/media_spoiler_quality.dart';
import 'package:message_media/src/chrome/media_spoiler_reveal.dart';
import 'package:message_media/src/chrome/media_viewer_fade.dart';
import 'package:message_media/src/layout/media_corner_radii.dart';
import 'package:message_media/src/paint/media_box_cell.dart';
import 'package:mpx_core/mpx_core.dart';

/// The default spoiler cover: a blurred copy of the item's picture under
/// drifting particles, clipped to the cell's corners, uncovered as the
/// reveal says (a hole grown from the touch point, or a fade).
///
/// The copy is the same cache entry as the picture under it, at the same
/// decode, so it costs no second download or decode; it is blurred once, into a
/// small image ([MediaBakedBlur]).
///
/// The particles of every cover move by the one clock of the content scope, as
/// often as [quality] says. They stand still while that is paused (a host
/// pauses it under whatever covers the chat), under reduce motion, while
/// tickers are off, and while a viewer has the picture. Two covers of one item
/// have them in the same places.
///
/// A fade costs it no layer: neither a reveal's nor one a surface offers
/// (`MediaCoverFade`).
class MediaSpoilerCover extends StatefulWidget {
  /// A cover of [item]'s picture, [size], rounded by [radii].
  const MediaSpoilerCover({
    required this.item,
    required this.size,
    required this.reveal,
    required this.origin,
    required this.form,
    this.radii = MediaCornerRadii.zero,
    this.look = const MediaSpoilerLook.android(),
    this.quality = const MediaSpoilerQuality.high(),
    this.downloadContext,
    this.takesFade = false,
    super.key,
  });

  /// [cover] as all there is of a veil a surface may fade ([takesFade]).
  MediaSpoilerCover.fading(MediaSpoilerCover cover)
    : this(
        item: cover.item,
        size: cover.size,
        radii: cover.radii,
        reveal: cover.reveal,
        origin: cover.origin,
        form: cover.form,
        look: cover.look,
        quality: cover.quality,
        downloadContext: cover.downloadContext,
        takesFade: true,
        key: cover.key,
      );

  MediaSpoilerCover._(MediaSpoilerData data, this.quality)
    : item = data.chrome.item,
      size = data.chrome.cell.rect.size,
      radii = data.chrome.cell.radii,
      reveal = data.reveal,
      origin = data.origin,
      form = data.form,
      look = MediaSpoilerLook.of(data.chrome.family),
      downloadContext = data.chrome.downloadContext,
      takesFade = false;

  /// The [MediaSpoilerBuilder] of the default cover, in the family's look.
  static Widget builder(BuildContext context, MediaSpoilerData data) =>
      MediaSpoilerCover._(data, const MediaSpoilerQuality.high());

  /// The [builder] on a budget.
  static MediaSpoilerBuilder builderOf(MediaSpoilerQuality quality) =>
      (context, data) => MediaSpoilerCover._(data, quality);

  /// The item covered.
  final MediaItem item;

  /// The cell's size.
  final Size size;

  /// The cell's corners.
  final MediaCornerRadii radii;

  /// The reveal's progress: 0 hidden, 1 revealed.
  final Animation<double> reveal;

  /// Where the reveal starts, in the cell's coordinates.
  final Offset origin;

  /// How the reveal uncovers the cell.
  final MediaSpoilerReveal form;

  /// The blur and the particles.
  final MediaSpoilerLook look;

  /// What the particles may cost.
  final MediaSpoilerQuality quality;

  /// The class of conversation the media is shown in.
  final AutoDownloadContext? downloadContext;

  /// Whether it draws itself at the fade a surface offers ([MediaCoverFade]).
  /// Only for a cover with nothing beside it, which the surface would then not
  /// fade.
  final bool takesFade;

  @override
  State<MediaSpoilerCover> createState() => _MediaSpoilerCoverState();
}

class _MediaSpoilerCoverState extends State<MediaSpoilerCover> {
  final ValueNotifier<Duration> _elapsed = ValueNotifier(Duration.zero);
  PlaybackClock? _clock;
  PlaybackSubscription? _ticks;
  MediaCoverFade? _offered;
  late Animation<double> _opacity;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow(anew: false);
    _fade();
  }

  @override
  void didUpdateWidget(MediaSpoilerCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quality != widget.quality) _follow(anew: true);
    if (oldWidget.reveal != widget.reveal ||
        oldWidget.form != widget.form ||
        oldWidget.takesFade != widget.takesFade) {
      _fade();
    }
  }

  void _follow({required bool anew}) {
    final clock = ContentAssetProvider.of(context).clock;
    final moves =
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false) &&
        TickerMode.valuesOf(context).enabled &&
        !MediaViewerSourceScope.awayOf(context);
    if (anew || !moves || clock != _clock) {
      _ticks?.cancel();
      _ticks = null;
    }
    _clock = clock;
    if (!moves || _ticks != null) return;
    // The clock's time, not the cover's own: another cover of the item, on a
    // surface that takes over from its row, has its particles where this one
    // has them.
    _elapsed.value = clock.now;
    _ticks = clock.follow(
      (now) => _elapsed.value = now,
      frameInterval: widget.quality.frameInterval,
    );
  }

  void _fade() {
    final offered = widget.takesFade ? MediaCoverFade.maybeOf(context) : null;
    if (offered != _offered) {
      _offered?.leave();
      _offered = offered?..take();
    }
    _opacity = _Product(
      first: widget.reveal.drive(
        Animatable.fromCallback(widget.form.coverOpacityOf),
      ),
      next: offered?.opacity ?? kAlwaysCompleteAnimation,
    );
  }

  // Before the frame that no longer has it is drawn, which a dispose is not. One
  // that is put elsewhere takes the fade there, as its dependencies change.
  @override
  void deactivate() {
    _offered?.leave();
    _offered = null;
    super.deactivate();
  }

  @override
  void dispose() {
    _ticks?.cancel();
    _elapsed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final copy = MediaBoxCell(item: widget.item, size: widget.size);
    final away = MediaViewerSourceScope.awayOf(context);
    return AnimatedBuilder(
      animation: widget.reveal,
      builder: (context, child) => ClipPath(
        clipper: _RevealClipper(
          radii: widget.radii,
          origin: widget.origin,
          hole: widget.form.holeRadiusOf(
            widget.size,
            widget.origin,
            widget.reveal.value,
          ),
        ),
        child: child,
      ),
      // The particles repaint often: the rest of the row does not with them.
      child: RepaintBoundary(
        child: SizedBox.fromSize(
          size: widget.size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              MediaBakedBlur(
                sigma: look.blurSigma,
                dim: look.dim,
                opacity: _opacity,
                child: TickerMode(
                  enabled: !away,
                  child: ContentAssetView(
                    content: widget.item.descriptor.key,
                    preset: copy.presetOf(
                      AssetFit.cover,
                      animate: false,
                      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
                    ),
                    downloadContext: widget.downloadContext,
                    holdsWhileTickersOff: away,
                  ),
                ),
              ),
              MediaSpoilerParticles(
                look: look,
                seed: widget.item.id.hashCode,
                elapsed: _elapsed,
                quality: widget.quality,
                opacity: _opacity,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// One opacity over another.
class _Product extends CompoundAnimation<double> {
  _Product({required super.first, required super.next});

  @override
  double get value => first.value * next.value;
}

// The cell's rounded rect, less the reveal's hole around the origin.
class _RevealClipper extends CustomClipper<Path> {
  const _RevealClipper({
    required this.radii,
    required this.origin,
    required this.hole,
  });

  final MediaCornerRadii radii;
  final Offset origin;
  final double? hole;

  @override
  Path getClip(Size size) {
    final cover = Path()..addRRect(radii.toRRect(Offset.zero & size));
    final hole = this.hole;
    if (hole == null || hole <= 0) return cover;
    return Path.combine(
      PathOperation.difference,
      cover,
      Path()..addOval(Rect.fromCircle(center: origin, radius: hole)),
    );
  }

  @override
  bool shouldReclip(_RevealClipper oldClipper) =>
      oldClipper.radii != radii ||
      oldClipper.origin != origin ||
      oldClipper.hole != hole;
}
