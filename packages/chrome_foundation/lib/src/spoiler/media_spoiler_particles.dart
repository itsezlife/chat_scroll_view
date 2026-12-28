import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:chrome_foundation/src/spoiler/media_spoiler_look.dart';
import 'package:chrome_foundation/src/spoiler/media_spoiler_quality.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The particles of a spoiler cover, alone: [look]'s particles at places
/// and drifts seeded by [seed], moved to [elapsed], filling the box they are
/// given.
///
/// `MediaSpoilerVeil` lays them over its blurred picture; a surface that draws
/// one of its own (a small thumb of a hidden item) lays them over that, so
/// every hidden picture moves alike. The time is the caller's:
/// one clock feeds any number of them. They repaint on [elapsed], never
/// rebuild; a time that stands still keeps them still.
///
/// All of them are one draw, whatever their number.
class MediaSpoilerParticles extends LeafRenderObjectWidget {
  /// [look]'s particles seeded by [seed] at [elapsed].
  const MediaSpoilerParticles({
    required this.look,
    required this.seed,
    required this.elapsed,
    this.quality = const MediaSpoilerQuality.high(),
    this.opacity = kAlwaysCompleteAnimation,
    super.key,
  });

  /// The particles' count, sizes, speed and colour.
  final MediaSpoilerLook look;

  /// Where the particles start and which way they drift: the same seed
  /// draws the same particles.
  final int seed;

  /// The time the particles have drifted for.
  final ValueListenable<Duration> elapsed;

  /// How many there may be. How often they move is the giver of [elapsed]'s.
  final MediaSpoilerQuality quality;

  /// How opaque they are drawn. It costs no layer.
  final Animation<double> opacity;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderParticles(
    look: look,
    seed: seed,
    quality: quality,
    elapsed: elapsed,
    opacity: opacity,
    devicePixelRatio: MediaQuery.maybeDevicePixelRatioOf(context) ?? 1,
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderParticles)
        ..look = look
        ..seed = seed
        ..quality = quality
        ..elapsed = elapsed
        ..opacity = opacity
        ..devicePixelRatio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
}

// Particles at seeded places drifting in seeded directions, wrapping at the
// edges, twinkling. Where they start is worked out once a size; a frame only
// moves them.
class _RenderParticles extends RenderBox {
  _RenderParticles({
    required MediaSpoilerLook look,
    required int seed,
    required MediaSpoilerQuality quality,
    required ValueListenable<Duration> elapsed,
    required Animation<double> opacity,
    required double devicePixelRatio,
  }) : _look = look,
       _seed = seed,
       _quality = quality,
       _elapsed = elapsed,
       _opacity = opacity,
       _devicePixelRatio = devicePixelRatio;

  // Fields of one particle in [_starts]: x, y, their drifts, radius, phase.
  static const int _fields = 6;

  _Dot? _dot;
  Float64List _starts = Float64List(0);
  Float32List _transforms = Float32List(0);
  Float32List _rects = Float32List(0);
  Int32List _colors = Int32List(0);

  MediaSpoilerLook _look;
  set look(MediaSpoilerLook value) {
    if (value == _look) return;
    _look = value;
    _scatter();
  }

  int _seed;
  set seed(int value) {
    if (value == _seed) return;
    _seed = value;
    _scatter();
  }

  MediaSpoilerQuality _quality;
  set quality(MediaSpoilerQuality value) {
    if (value == _quality) return;
    _quality = value;
    _scatter();
  }

  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) return;
    _devicePixelRatio = value;
    _scatter();
  }

  ValueListenable<Duration> _elapsed;
  set elapsed(ValueListenable<Duration> value) {
    if (value == _elapsed) return;
    if (attached) _elapsed.removeListener(markNeedsPaint);
    _elapsed = value;
    if (attached) _elapsed.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  Animation<double> _opacity;
  set opacity(Animation<double> value) {
    if (value == _opacity) return;
    if (attached) _opacity.removeListener(markNeedsPaint);
    _opacity = value;
    if (attached) _opacity.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  // The next paint places them anew.
  void _scatter() {
    _starts = Float64List(0);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _elapsed.addListener(markNeedsPaint);
    _opacity.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _elapsed.removeListener(markNeedsPaint);
    _opacity.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _dot?.release();
    _dot = null;
    super.dispose();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performResize() {
    super.performResize();
    _scatter();
  }

  void _place() {
    final count = math.max(
      1,
      math.min(
        (size.width * size.height / _look.areaPerParticle * _quality.density)
            .round(),
        _quality.maxParticles,
      ),
    );
    final pixels = math.max(
      1,
      (_look.maxParticleRadius * _devicePixelRatio).ceil(),
    );
    if (_dot?.radius != pixels) {
      _dot?.release();
      _dot = _Dot.hold(pixels);
    }
    final side = _dot!.image.width.toDouble();
    final random = math.Random(_seed);
    _starts = Float64List(count * _fields);
    _transforms = Float32List(count * 4);
    _rects = Float32List(count * 4);
    _colors = Int32List(count);
    for (var i = 0; i < count; i++) {
      final angle = random.nextDouble() * 2 * math.pi;
      final speed = _look.speed * (0.5 + random.nextDouble());
      final at = i * _fields;
      _starts[at] = random.nextDouble() * size.width;
      _starts[at + 1] = random.nextDouble() * size.height;
      _starts[at + 2] = math.cos(angle) * speed;
      _starts[at + 3] = math.sin(angle) * speed;
      _starts[at + 4] =
          _look.minParticleRadius +
          random.nextDouble() *
              (_look.maxParticleRadius - _look.minParticleRadius);
      _starts[at + 5] = random.nextDouble() * 2 * math.pi;
      _rects[i * 4 + 2] = side;
      _rects[i * 4 + 3] = side;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final opacity = _opacity.value.clamp(0.0, 1.0);
    if (size.isEmpty || opacity == 0) return;
    if (_starts.isEmpty) _place();
    final dot = _dot!;
    final centre = dot.image.width / 2;
    final seconds =
        _elapsed.value.inMicroseconds / Duration.microsecondsPerSecond;
    final color = _look.particleColor;
    final rgb = color.toARGB32() & 0x00FFFFFF;
    final full = color.a * opacity * 255;
    for (var i = 0; i < _colors.length; i++) {
      final at = i * _fields;
      final scale = _starts[at + 4] / dot.radius;
      final x = (_starts[at] + _starts[at + 2] * seconds) % size.width;
      final y = (_starts[at + 1] + _starts[at + 3] * seconds) % size.height;
      final twinkle =
          0.35 + 0.65 * (0.5 + 0.5 * math.sin(_starts[at + 5] + seconds * 2));
      _transforms[i * 4] = scale;
      _transforms[i * 4 + 2] = offset.dx + x - scale * centre;
      _transforms[i * 4 + 3] = offset.dy + y - scale * centre;
      _colors[i] = (full * twinkle).round() << 24 | rgb;
    }
    context.canvas.drawRawAtlas(
      dot.image,
      _transforms,
      _rects,
      _colors,
      BlendMode.modulate,
      null,
      Paint()..filterQuality = FilterQuality.low,
    );
  }
}

// A white disc to draw particles with, as sharp as the largest of them: one
// for all covers, gone with the last.
class _Dot {
  _Dot._(this.radius) : image = _draw(radius);

  factory _Dot.hold(int radius) =>
      (_shared[radius] ??= _Dot._(radius)).._holders += 1;

  static final Map<int, _Dot> _shared = {};

  final int radius;
  final ui.Image image;
  int _holders = 0;

  void release() {
    _holders -= 1;
    if (_holders > 0) return;
    _shared.remove(radius);
    image.dispose();
  }

  // A clear pixel around it, so that its edge is soft at any place.
  static ui.Image _draw(int radius) {
    final side = radius * 2 + 2;
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawCircle(
      Offset(side / 2, side / 2),
      radius.toDouble(),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(side, side);
    picture.dispose();
    return image;
  }
}
