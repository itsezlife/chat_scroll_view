import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [child] blurred, for a picture that stands still.
///
/// An `ImageFiltered` blurs again in every frame the picture is on screen. This
/// draws the child into a small image once, blurred, and shows that: again only
/// when the child paints something else (a sharper stage of the picture came),
/// not when what is around it repaints. The blur leaves no detail a small image
/// would miss, so it looks the same.
///
/// Not for content that plays, or that has a repaint boundary of its own: such
/// a child can change unnoticed.
class MediaBakedBlur extends SingleChildRenderObjectWidget {
  /// Blurs [child] by [sigma] logical pixels, its edges mirrored.
  const MediaBakedBlur({
    required this.sigma,
    required Widget super.child,
    this.dim = const Color(0x00000000),
    this.opacity = kAlwaysCompleteAnimation,
    super.key,
  }) : assert(sigma >= 0, 'A blur is not negative.');

  /// How far the blur reaches, in logical pixels.
  final double sigma;

  /// A fill over the blurred picture.
  final Color dim;

  /// How opaque it is drawn. It costs no layer.
  final Animation<double> opacity;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBakedBlur(
    sigma: sigma,
    dim: dim,
    opacity: opacity,
    devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderBakedBlur)
        ..sigma = sigma
        ..dim = dim
        ..opacity = opacity
        ..devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
}

class _RenderBakedBlur extends RenderProxyBox {
  _RenderBakedBlur({
    required double sigma,
    required Color dim,
    required Animation<double> opacity,
    required double devicePixelRatio,
  }) : _sigma = sigma,
       _dim = dim,
       _opacity = opacity,
       _devicePixelRatio = devicePixelRatio;

  // How far the blur reaches in the small image. Fewer pixels would show
  // through as the image is drawn out again.
  static const double _bakedSigma = 4;

  ui.Image? _image;
  // Whether the child draws something the image does not have.
  bool _isStale = true;

  double _sigma;
  set sigma(double value) {
    if (value == _sigma) return;
    _sigma = value;
    markNeedsPaint();
  }

  Color _dim;
  set dim(Color value) {
    if (value == _dim) return;
    _dim = value;
    markNeedsPaint();
  }

  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  Animation<double> _opacity;
  set opacity(Animation<double> value) {
    if (value == _opacity) return;
    if (attached) _opacity.removeListener(_fade);
    _opacity = value;
    if (attached) _opacity.addListener(_fade);
    _fade();
  }

  // The image stays: only how it is drawn changes.
  void _fade() => super.markNeedsPaint();

  // What a child that paints anew calls. A repaint from above, or beside, does
  // not come through here.
  @override
  void markNeedsPaint() {
    _isStale = true;
    super.markNeedsPaint();
  }

  // The child paints into the image, never into a layer around it.
  @override
  bool get alwaysNeedsCompositing => false;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _opacity.addListener(_fade);
  }

  @override
  void detach() {
    _opacity.removeListener(_fade);
    super.detach();
  }

  @override
  void dispose() {
    _image?.dispose();
    _image = null;
    super.dispose();
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final opacity = _opacity.value.clamp(0.0, 1.0);
    if (size.isEmpty || opacity == 0) return;
    if (_isStale) {
      _isStale = false;
      _bake();
    }
    final image = _image!;
    context.canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      offset & size,
      Paint()
        ..filterQuality = FilterQuality.low
        ..color = Color.fromRGBO(0, 0, 0, opacity),
    );
  }

  void _bake() {
    final scale = _sigma == 0
        ? _devicePixelRatio
        : math.min(_devicePixelRatio, _bakedSigma / _sigma);
    final width = math.max(1, (size.width * scale).round());
    final height = math.max(1, (size.height * scale).round());
    final box = Offset.zero & size;
    final baked = Offset.zero & Size(width.toDouble(), height.toDouble());
    // Whole pixels, so that no edge of the image is half covered.
    final root = TransformLayer(
      transform: Matrix4.diagonal3Values(
        width / size.width,
        height / size.height,
        1,
      ),
    );
    final layer = OffsetLayer()..append(root);
    final context = _BakingContext(root, box);
    if (_sigma == 0) {
      super.paint(context, Offset.zero);
    } else {
      context.pushLayer(
        ImageFilterLayer(
          imageFilter: ui.ImageFilter.blur(
            sigmaX: _sigma,
            sigmaY: _sigma,
            tileMode: TileMode.mirror,
          ),
        ),
        super.paint,
        Offset.zero,
      );
    }
    if (_dim.a > 0) context.canvas.drawRect(box, Paint()..color = _dim);
    context.end();
    _image?.dispose();
    _image = layer.toImageSync(baked);
    layer.dispose();
  }
}

class _BakingContext extends PaintingContext {
  _BakingContext(super.containerLayer, super.estimatedBounds);

  void end() => stopRecordingIfNeeded();
}
