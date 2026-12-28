import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart' show AssetBinding, AssetFit;

import 'former_cover.dart';

/// One variant of the cover: the shipped one, or one with a cost crudely
/// removed.
enum VeilArm {
  /// The cover as the package has it.
  shipped,

  /// The same on a slow device's budget.
  low,

  /// The same, faded by a layer on a flight.
  layerFade,

  /// The cover as it was: see [FormerCover]. The arms below are cut from it.
  former,

  /// A plain fill: what everything around the cover costs.
  none,

  /// The former cover standing still.
  frozen,

  /// The picture unblurred under the former particles.
  noBlur,

  /// The blur, live every frame, with no particles.
  noDust,

  /// Half and a quarter of the particles.
  halfDust,
  quarterDust,

  /// The blurred picture made once, small; the particles one circle each.
  baked,

  /// The blurred picture made once; the particles in one draw.
  bakedAtlas,

  /// The same, thirty times a second.
  bakedAtlas30;

  /// The spoiler slot of this arm.
  Widget cover(BuildContext context, MediaSpoilerData data) {
    final look = data.chrome.family.spoilerLook;
    final size = data.chrome.cell.rect.size;
    final count = (size.width * size.height / look.areaPerParticle).clamp(
      1,
      900,
    );
    Widget formerAs(MediaSpoilerLook look) => FormerCover(
      item: data.chrome.item,
      size: size,
      radii: data.chrome.cell.radii,
      reveal: data.reveal,
      origin: data.origin,
      form: data.form,
      look: look,
      downloadContext: data.chrome.downloadContext,
    );
    MediaSpoilerLook thinned(double share) => MediaSpoilerLook(
      blurSigma: look.blurSigma,
      areaPerParticle: size.width * size.height / (count * share),
      minParticleRadius: look.minParticleRadius,
      maxParticleRadius: look.maxParticleRadius,
      speed: look.speed,
    );
    return switch (this) {
      shipped => MediaSpoilerCover.builder(context, data),
      low => MediaSpoilerCover.builderOf(const MediaSpoilerQuality.low())(
        context,
        data,
      ),
      // Not the cover alone: the flight fades it itself.
      layerFade => KeyedSubtree(
        child: MediaSpoilerCover.builder(context, data),
      ),
      former => formerAs(look),
      none => const ColoredBox(color: Color(0xFF4A5A6A)),
      frozen => TickerMode(enabled: false, child: formerAs(look)),
      noBlur => formerAs(
        MediaSpoilerLook(
          blurSigma: 0,
          areaPerParticle: look.areaPerParticle,
          minParticleRadius: look.minParticleRadius,
          maxParticleRadius: look.maxParticleRadius,
          speed: look.speed,
        ),
      ),
      noDust => formerAs(
        MediaSpoilerLook(
          blurSigma: look.blurSigma,
          areaPerParticle: 1000000000000,
          minParticleRadius: 0,
          maxParticleRadius: 0,
          speed: 0,
        ),
      ),
      halfDust => formerAs(thinned(1 / 2)),
      quarterDust => formerAs(thinned(1 / 4)),
      baked => _BakedCover(data: data, look: look, inOneDraw: false),
      bakedAtlas => _BakedCover(data: data, look: look),
      bakedAtlas30 => _BakedCover(data: data, look: look, fps: 30),
    };
  }
}

/// A prototype: the blurred picture baked small once, the particles over it.
class _BakedCover extends StatefulWidget {
  const _BakedCover({
    required this.data,
    required this.look,
    this.inOneDraw = true,
    this.fps,
  });

  final MediaSpoilerData data;
  final MediaSpoilerLook look;
  final bool inOneDraw;
  final int? fps;

  @override
  State<_BakedCover> createState() => _BakedCoverState();
}

class _BakedCoverState extends State<_BakedCover>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<Duration> _time = ValueNotifier(Duration.zero);
  late final Ticker _ticker = createTicker((_) => _now());
  Timer? _timer;
  AssetBinding? _binding;
  ui.Image? _image;

  void _now() => _time.value = SchedulerBinding.instance.currentFrameTimeStamp;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_binding == null) {
      final chrome = widget.data.chrome;
      final preset =
          MediaBoxCell(item: chrome.item, size: chrome.cell.rect.size).presetOf(
            AssetFit.cover,
            animate: false,
            devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
          );
      _binding =
          ContentAssetProvider.of(context).attach(
              chrome.item.descriptor.key,
              preset.spec,
              preset.profile,
              downloadContext: chrome.downloadContext,
            )
            ..visible = true
            ..addListener(_bake);
      _bake();
    }
    final fps = widget.fps;
    if (fps == null) {
      if (!_ticker.isActive) unawaited(_ticker.start());
    } else {
      _timer ??= Timer.periodic(
        Duration(microseconds: 1000000 ~/ fps),
        (_) => _time.value = Duration(
          microseconds: DateTime.now().microsecondsSinceEpoch % 1000000000,
        ),
      );
    }
  }

  void _bake() {
    final size = widget.data.chrome.cell.rect.size;
    final scale = 4 / widget.look.blurSigma;
    final width = (size.width * scale).ceil();
    final height = (size.height * scale).ceil();
    final box = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..saveLayer(
        box,
        Paint()
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: 4,
            sigmaY: 4,
            tileMode: TileMode.mirror,
          ),
      );
    _binding!.paint(canvas, box);
    canvas.restore();
    final picture = recorder.endRecording();
    _image?.dispose();
    _image = picture.toImageSync(width, height);
    picture.dispose();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    _timer?.cancel();
    _time.dispose();
    _binding
      ?..removeListener(_bake)
      ..detach();
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(widget.data.chrome.cell.radii.topLeft),
    child: Stack(
      fit: StackFit.expand,
      children: [
        RawImage(
          image: _image,
          fit: BoxFit.fill,
          filterQuality: FilterQuality.low,
        ),
        if (widget.inOneDraw)
          CustomPaint(
            painter: _AtlasDust(
              look: widget.look,
              seed: widget.data.chrome.item.id.hashCode,
              time: _time,
            ),
          )
        else
          MediaSpoilerParticles(
            look: widget.look,
            seed: widget.data.chrome.item.id.hashCode,
            elapsed: _time,
          ),
      ],
    ),
  );
}

class _AtlasDust extends CustomPainter {
  _AtlasDust({required this.look, required this.seed, required this.time})
    : super(repaint: time);

  final MediaSpoilerLook look;
  final int seed;
  final ValueNotifier<Duration> time;

  static const double _radius = 8;
  static final ui.Image _dot = () {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawCircle(
      const Offset(_radius, _radius),
      _radius - 1,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    return recorder.endRecording().toImageSync(16, 16);
  }();

  Size _size = Size.zero;
  Float32List _seeds = Float32List(0);
  Float32List _places = Float32List(0);
  Float32List _rects = Float32List(0);
  Int32List _colors = Int32List(0);

  void _layout(Size size) {
    if (size == _size) return;
    _size = size;
    final count = (size.width * size.height / look.areaPerParticle)
        .round()
        .clamp(1, 900);
    final random = math.Random(seed);
    _seeds = Float32List(count * 6);
    _places = Float32List(count * 4);
    _rects = Float32List(count * 4);
    _colors = Int32List(count);
    for (var i = 0; i < count; i++) {
      final angle = random.nextDouble() * 2 * math.pi;
      final speed = look.speed * (0.5 + random.nextDouble());
      _seeds[i * 6] = random.nextDouble() * size.width;
      _seeds[i * 6 + 1] = random.nextDouble() * size.height;
      _seeds[i * 6 + 2] = math.cos(angle) * speed;
      _seeds[i * 6 + 3] = math.sin(angle) * speed;
      _seeds[i * 6 + 4] =
          look.minParticleRadius +
          random.nextDouble() *
              (look.maxParticleRadius - look.minParticleRadius);
      _seeds[i * 6 + 5] = random.nextDouble() * 2 * math.pi;
      _rects[i * 4 + 2] = _rects[i * 4 + 3] = _radius * 2;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    _layout(size);
    final seconds = time.value.inMicroseconds / 1e6;
    for (var i = 0; i < _colors.length; i++) {
      final at = i * 6;
      final scale = _seeds[at + 4] / (_radius - 1);
      _places[i * 4] = scale;
      _places[i * 4 + 2] =
          (_seeds[at] + _seeds[at + 2] * seconds) % size.width -
          scale * _radius;
      _places[i * 4 + 3] =
          (_seeds[at + 1] + _seeds[at + 3] * seconds) % size.height -
          scale * _radius;
      final alpha = 0.675 + 0.325 * math.sin(_seeds[at + 5] + seconds * 2);
      _colors[i] = (alpha * 255).round() << 24 | 0xFFFFFF;
    }
    canvas.drawRawAtlas(
      _dot,
      _places,
      _rects,
      _colors,
      BlendMode.modulate,
      null,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  @override
  bool shouldRepaint(_AtlasDust oldDelegate) => false;
}
