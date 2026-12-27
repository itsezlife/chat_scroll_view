import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// The cover as it was before this bench: blurred again in every frame, a draw
/// for each particle, a ticker of its own. The arm the others are held against.
class FormerCover extends StatefulWidget {
  /// A cover of [item]'s picture, [size], rounded by [radii].
  const FormerCover({
    required this.item,
    required this.size,
    required this.reveal,
    required this.origin,
    required this.form,
    this.radii = MediaCornerRadii.zero,
    this.look = const MediaSpoilerLook.android(),
    this.downloadContext,
    super.key,
  });

  /// The [MediaSpoilerBuilder] of the default cover, in the family's look.
  static Widget builder(BuildContext context, MediaSpoilerData data) =>
      FormerCover(
        item: data.chrome.item,
        size: data.chrome.cell.rect.size,
        radii: data.chrome.cell.radii,
        reveal: data.reveal,
        origin: data.origin,
        form: data.form,
        look: data.chrome.family.spoilerLook,
        downloadContext: data.chrome.downloadContext,
      );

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

  /// The class of conversation the media is shown in.
  final AutoDownloadContext? downloadContext;

  @override
  State<FormerCover> createState() => _FormerCoverState();
}

class _FormerCoverState extends State<FormerCover>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<Duration> _elapsed = ValueNotifier(Duration.zero);
  late final Ticker _ticker = createTicker((_) => _follow());

  // The time of the frames, not the cover's own: another cover of the item,
  // on a surface that takes over from its row, has its particles where this
  // one has them.
  void _follow() =>
      _elapsed.value = SchedulerBinding.instance.currentFrameTimeStamp;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still && _ticker.isActive) {
      _ticker.stop();
    } else if (!still && !_ticker.isActive) {
      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        _follow();
      }
      unawaited(_ticker.start());
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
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
      builder: (context, child) {
        final progress = widget.reveal.value;
        final opacity = widget.form.coverOpacityOf(progress);
        return Opacity(
          opacity: opacity,
          child: ClipPath(
            clipper: _RevealClipper(
              radii: widget.radii,
              origin: widget.origin,
              hole: widget.form.holeRadiusOf(
                widget.size,
                widget.origin,
                progress,
              ),
            ),
            child: child,
          ),
        );
      },
      child: SizedBox.fromSize(
        size: widget.size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ImageFiltered(
              imageFilter: ui.ImageFilter.blur(
                sigmaX: look.blurSigma,
                sigmaY: look.blurSigma,
                tileMode: TileMode.mirror,
              ),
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
            ColoredBox(color: look.dim),
            _FormerParticles(
              look: look,
              seed: widget.item.id.hashCode,
              elapsed: _elapsed,
            ),
          ],
        ),
      ),
    );
  }
}

/// The former cover over a cell of the attach gallery, scaled as its picture.
class FormerGalleryVeil extends StatelessWidget {
  const FormerGalleryVeil({required this.seed, super.key});

  final int seed;

  @override
  Widget build(BuildContext context) {
    final cell = context.findAncestorWidgetOfExactType<LibraryGridCell>()!;
    return IgnorePointer(
      child: Transform.scale(
        scale: cell.policy.selectedImageScale,
        child: FormerPictureVeil(
          seed: seed,
          child: AssetView(
            content: PickerCaptureKeys.thumbnailKeyOf(
              cell.asset!,
              cell.thumbnailPixels,
            ),
            preset: AssetPresets.square(
              extent: cell.extent,
              devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
              profile: const AssetProfile(fit: AssetFit.cover),
            ),
          ),
        ),
      ),
    );
  }
}

/// The former cover of any picture.
class FormerPictureVeil extends StatefulWidget {
  const FormerPictureVeil({
    required this.seed,
    required this.child,
    this.look = const MediaSpoilerLook.android(),
    super.key,
  });

  final int seed;
  final MediaSpoilerLook look;
  final Widget child;

  @override
  State<FormerPictureVeil> createState() => _FormerPictureVeilState();
}

class _FormerPictureVeilState extends State<FormerPictureVeil>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<Duration> _elapsed = ValueNotifier(Duration.zero);
  late final Ticker _ticker = createTicker(
    (_) => _elapsed.value = SchedulerBinding.instance.currentFrameTimeStamp,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_ticker.start());
  }

  @override
  void dispose() {
    _ticker.dispose();
    _elapsed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
    child: Stack(
      fit: StackFit.expand,
      children: [
        ImageFiltered(
          imageFilter: ui.ImageFilter.blur(
            sigmaX: widget.look.blurSigma,
            sigmaY: widget.look.blurSigma,
            tileMode: TileMode.mirror,
          ),
          child: widget.child,
        ),
        ColoredBox(color: widget.look.dim),
        _FormerParticles(
          look: widget.look,
          seed: widget.seed,
          elapsed: _elapsed,
        ),
      ],
    ),
  );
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

/// The particles of a spoiler cover, alone: [look]'s particles at places
/// and drifts seeded by [seed], moved to [elapsed], filling the box they are
/// given.
///
/// [FormerCover] lays them over its blurred copy; a surface that
/// draws its own blurred picture (a small thumb of a hidden item) lays them
/// over that, so every hidden picture moves alike. The time is the caller's:
/// a cover runs a ticker of its own, a surface with many small covers feeds
/// them all from one clock it can pause. They repaint on [elapsed], never
/// rebuild; a time that stands still keeps them still.
class _FormerParticles extends StatelessWidget {
  /// [look]'s particles seeded by [seed] at [elapsed].
  const _FormerParticles({
    required this.look,
    required this.seed,
    required this.elapsed,
  });

  /// The particles' count, sizes, speed and colour.
  final MediaSpoilerLook look;

  /// Where the particles start and which way they drift: the same seed
  /// draws the same particles.
  final int seed;

  /// The time the particles have drifted for.
  final ValueListenable<Duration> elapsed;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _ParticlesPainter(look: look, seed: seed, elapsed: elapsed),
  );
}

// Particles at seeded places drifting in seeded directions, wrapping at the
// edges, twinkling; repaints with [elapsed], never rebuilds.
class _ParticlesPainter extends CustomPainter {
  _ParticlesPainter({
    required this.look,
    required this.seed,
    required this.elapsed,
  }) : super(repaint: elapsed);

  final MediaSpoilerLook look;
  final int seed;
  final ValueListenable<Duration> elapsed;

  static const int _maxParticles = 900;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final count = (size.width * size.height / look.areaPerParticle)
        .round()
        .clamp(1, _maxParticles);
    final random = math.Random(seed);
    final seconds =
        elapsed.value.inMicroseconds / Duration.microsecondsPerSecond;
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final angle = random.nextDouble() * 2 * math.pi;
      final speed = look.speed * (0.5 + random.nextDouble());
      final x =
          (random.nextDouble() * size.width +
              math.cos(angle) * speed * seconds) %
          size.width;
      final y =
          (random.nextDouble() * size.height +
              math.sin(angle) * speed * seconds) %
          size.height;
      final radius =
          look.minParticleRadius +
          random.nextDouble() *
              (look.maxParticleRadius - look.minParticleRadius);
      final phase = random.nextDouble() * 2 * math.pi;
      final alpha = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(phase + seconds * 2));
      paint.color = look.particleColor.withValues(
        alpha: look.particleColor.a * alpha,
      );
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(_ParticlesPainter oldDelegate) =>
      oldDelegate.look != look ||
      oldDelegate.seed != seed ||
      oldDelegate.elapsed != elapsed;
}
