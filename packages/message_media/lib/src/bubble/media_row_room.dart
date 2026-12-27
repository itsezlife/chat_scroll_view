import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// The place of a message's media in its row, with the [gutter] beside it
/// that media may grow into: a round video that plays goes over the avatar's.
///
/// It is as wide as the gutter and the media together. The media stands after
/// the gutter; what it takes of it (`MediaLayout.leading`, given by the
/// `MessageMediaBubbleLayout` inside) moves it out in the same frame. Give the
/// row's content all the width media may grow to, and the media's layout the
/// `gutter` and `growthWidth` of it (`MediaLayoutInput`).
///
/// A press on what is left of the gutter goes through.
class MediaRowRoom extends SingleChildRenderObjectWidget {
  /// The place of [child] with [gutter] beside it, on the side the text
  /// starts.
  const MediaRowRoom({
    required this.gutter,
    required Widget super.child,
    super.key,
  }) : assert(gutter >= 0, 'A gutter is not negative.');

  /// The room beside the media.
  final double gutter;

  @override
  RenderMediaRowRoom createRenderObject(BuildContext context) =>
      RenderMediaRowRoom(
        gutter: gutter,
        textDirection: Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderMediaRowRoom renderObject,
  ) => renderObject
    ..gutter = gutter
    ..textDirection = Directionality.of(context);
}

/// The render object of [MediaRowRoom].
class RenderMediaRowRoom extends RenderShiftedBox {
  /// A place with [gutter] beside its child.
  RenderMediaRowRoom({
    required double gutter,
    required TextDirection textDirection,
  }) : _gutter = gutter,
       _textDirection = textDirection,
       super(null);

  /// See [MediaRowRoom.gutter].
  double get gutter => _gutter;
  double _gutter;
  set gutter(double value) {
    if (value == _gutter) return;
    _gutter = value;
    markNeedsLayout();
  }

  /// The side the gutter is on: where the text starts.
  TextDirection get textDirection => _textDirection;
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  /// What the media took of the gutter, which it tells as it is laid out.
  double taken = 0;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.constrain(_sizeOf(child?.getDryLayout(constraints.loosen())));

  Size _sizeOf(Size? child) =>
      Size((child?.width ?? 0) + _gutter - taken, child?.height ?? 0);

  @override
  void performLayout() {
    final child = this.child;
    child?.layout(constraints.loosen(), parentUsesSize: true);
    size = constraints.constrain(_sizeOf(child?.size));
    if (child == null) return;
    (child.parentData! as BoxParentData).offset = switch (_textDirection) {
      TextDirection.ltr => Offset(_gutter - taken, 0),
      TextDirection.rtl => Offset.zero,
    };
  }
}

/// A message's bubble behind its media: [decoration], as much of it as the
/// media has now (`MediaLayout.bubbleOpacity`). A round video alone has none;
/// its transcript brings it as it opens.
///
/// The `MessageMediaBubbleLayout` inside tells it, in the same frame. Around
/// anything else it is an ordinary decorated box.
class MediaBubbleBox extends SingleChildRenderObjectWidget {
  /// The bubble of [decoration] behind [child].
  const MediaBubbleBox({
    required this.decoration,
    required Widget super.child,
    super.key,
  });

  /// The bubble's fill, corners and shadow.
  final Decoration decoration;

  @override
  RenderMediaBubbleBox createRenderObject(BuildContext context) =>
      RenderMediaBubbleBox(
        decoration: decoration,
        configuration: createLocalImageConfiguration(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderMediaBubbleBox renderObject,
  ) => renderObject
    ..decoration = decoration
    ..configuration = createLocalImageConfiguration(context);
}

/// What lays a message's media out in a [MediaBubbleBox].
@internal
abstract interface class MediaBubbleContent {
  /// Where the media is in [bubble], or null before it is laid out.
  Rect? mediaRectIn(RenderBox bubble);
}

/// The render object of [MediaBubbleBox].
class RenderMediaBubbleBox extends RenderDecoratedBox {
  /// A bubble of [decoration].
  RenderMediaBubbleBox({required super.decoration, super.configuration});

  /// How much of the bubble shows, 0 to 1, which the media tells as it is
  /// laid out.
  double get opacity => _opacity;
  double _opacity = 1;
  set opacity(double value) {
    if (value == _opacity) return;
    _opacity = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_opacity >= 1) return super.paint(context, offset);
    if (_opacity > 0) {
      final canvas = context.canvas
        ..saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, _opacity));
      _painterOf().paint(canvas, offset, configuration.copyWith(size: size));
      canvas.restore();
    }
    final child = this.child;
    if (child != null) context.paintChild(child, offset);
  }

  /// The media's layout in this bubble, while there is one.
  @internal
  MediaBubbleContent? content;

  /// Where the media's layout is in the bubble now: under the name, beside the
  /// caption, inside the bubble's inset; null without a
  /// `MessageMediaBubbleLayout` inside.
  ///
  /// It is what an item leaves from as it is opened, and comes back to.
  Rect? get mediaRect => content?.mediaRectIn(this);

  Decoration? _painted;
  BoxPainter? _painter;

  BoxPainter _painterOf() {
    if (_painter case final painter? when _painted == decoration) {
      return painter;
    }
    _painter?.dispose();
    _painted = decoration;
    return _painter = decoration.createBoxPainter(markNeedsPaint);
  }

  @override
  void detach() {
    _painter?.dispose();
    _painter = null;
    super.detach();
  }
}
