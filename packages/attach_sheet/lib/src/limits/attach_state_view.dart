import 'dart:math' as math;

import 'package:attach_sheet/src/sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A page's place while it has nothing to list: [content], and over it a
/// [picture] where there is room for one.
///
/// The sheet lays a page out at the height it has raised to its top and only
/// moves it down to rest, so what stands in the middle of the page stands low
/// in the sheet, under its bar. The content here stands in the part the sheet
/// at rest shows above the bar: at its top, or [centred] in it.
///
/// It scrolls on [controller] (the page's), so a drag on it moves the sheet
/// as one on a list does, whether or not it overflows; content taller than
/// the sheet shows scrolls up clear of the bar.
@internal
class AttachStateView extends StatelessWidget {
  /// The place of [content].
  const AttachStateView({
    required this.content,
    this.centred = true,
    this.picture,
    this.leading,
    this.tile,
    this.padding = const EdgeInsets.all(24),
    this.controller,
    super.key,
  });

  /// The words and buttons, as wide as the page less [padding] at most.
  final Widget content;

  /// Whether the content stands in the middle of the room, rather than at
  /// its top.
  final bool centred;

  /// Over the content, [pictureExtent] square; smaller where the sheet at
  /// rest has no room for it, and gone under [pictureLeast]. A screen reader
  /// passes over it.
  final Widget? picture;

  /// First in the page, from side to side (a banner).
  final Widget? leading;

  /// In the page's top-start corner, over the content's room (a camera
  /// tile).
  final Widget? tile;

  /// The room around everything but [leading].
  final EdgeInsets padding;

  /// The page's scroll controller.
  final ScrollController? controller;

  /// The picture's side where there is room.
  static const double pictureExtent = 110;

  /// The smallest a picture is shown.
  static const double pictureLeast = 48;

  /// The room between the picture and the content.
  static const double pictureGap = 16;

  /// The room under the tile.
  static const double tileGap = 24;

  @override
  Widget build(BuildContext context) {
    final bar = MediaQuery.paddingOf(context).bottom;
    // What of the page's height the sheet at rest leaves under the screen.
    final hidden = switch (AttachSheetController.maybeOf(context)) {
      final sheet? => math.max<double>(
        0,
        sheet.topOf(expanded: false) - sheet.topOf(expanded: true),
      ),
      null => 0.0,
    };
    return ColoredBox(
      color: ChromeThemeScope.attachOf(context).background,
      child: LayoutBuilder(
        builder: (context, viewport) => SingleChildScrollView(
          controller: controller,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(bottom: bar),
          child: _StateLayout(
            room: math.max(0, viewport.maxHeight - hidden - bar),
            centred: centred,
            padding: padding,
            textDirection: Directionality.of(context),
            leading: leading,
            tile: tile,
            picture: switch (picture) {
              final picture? => ExcludeSemantics(child: picture),
              null => null,
            },
            content: content,
          ),
        ),
      ),
    );
  }
}

enum _StateSlot { leading, tile, picture, content }

class _StateLayout
    extends SlottedMultiChildRenderObjectWidget<_StateSlot, RenderBox> {
  const _StateLayout({
    required this.room,
    required this.centred,
    required this.padding,
    required this.textDirection,
    required this.content,
    this.leading,
    this.tile,
    this.picture,
  });

  final double room;
  final bool centred;
  final EdgeInsets padding;
  final TextDirection textDirection;
  final Widget? leading;
  final Widget? tile;
  final Widget? picture;
  final Widget content;

  @override
  Iterable<_StateSlot> get slots => _StateSlot.values;

  @override
  Widget? childForSlot(_StateSlot slot) => switch (slot) {
    _StateSlot.leading => leading,
    _StateSlot.tile => tile,
    _StateSlot.picture => picture,
    _StateSlot.content => content,
  };

  @override
  _RenderStateLayout createRenderObject(BuildContext context) =>
      _RenderStateLayout(
        room: room,
        centred: centred,
        padding: padding,
        textDirection: textDirection,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderStateLayout renderObject,
  ) => renderObject
    ..room = room
    ..centred = centred
    ..padding = padding
    ..textDirection = textDirection;
}

/// Lays the slots under one another in a scroll view: the leading one, the
/// tile, then the picture and the content as one block in what is left of
/// the room. The picture takes what the content leaves it.
class _RenderStateLayout extends RenderBox
    with SlottedContainerRenderObjectMixin<_StateSlot, RenderBox> {
  _RenderStateLayout({
    required double room,
    required bool centred,
    required EdgeInsets padding,
    required TextDirection textDirection,
  }) : _room = room,
       _centred = centred,
       _padding = padding,
       _textDirection = textDirection;

  double _room;
  set room(double value) {
    if (value == _room) return;
    _room = value;
    markNeedsLayout();
  }

  bool _centred;
  set centred(bool value) {
    if (value == _centred) return;
    _centred = value;
    markNeedsLayout();
  }

  EdgeInsets _padding;
  set padding(EdgeInsets value) {
    if (value == _padding) return;
    _padding = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  bool _showsPicture = false;

  // In reading order: top to bottom.
  Iterable<RenderBox> get _shown => [
    for (final slot in _StateSlot.values)
      if (slot != _StateSlot.picture || _showsPicture) ?childForSlot(slot),
  ];

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final inner = BoxConstraints(
      maxWidth: math.max(0, width - _padding.horizontal),
    );
    void place(RenderBox child, double x, double y) =>
        (child.parentData! as BoxParentData).offset = Offset(x, y);

    var y = 0.0;
    if (childForSlot(_StateSlot.leading) case final leading?) {
      leading.layout(
        BoxConstraints.tightFor(width: width),
        parentUsesSize: true,
      );
      place(leading, 0, y);
      y += leading.size.height;
    }
    y += _padding.top;
    if (childForSlot(_StateSlot.tile) case final tile?) {
      tile.layout(inner, parentUsesSize: true);
      place(tile, switch (_textDirection) {
        TextDirection.ltr => _padding.left,
        TextDirection.rtl => width - _padding.right - tile.size.width,
      }, y);
      y += tile.size.height + AttachStateView.tileGap;
    }

    final content = childForSlot(_StateSlot.content)!
      ..layout(inner, parentUsesSize: true);
    var free = math.max<double>(
      0,
      _room - y - _padding.bottom - content.size.height,
    );
    final picture = childForSlot(_StateSlot.picture);
    final side = math.min(
      AttachStateView.pictureExtent,
      free - AttachStateView.pictureGap,
    );
    _showsPicture = picture != null && side >= AttachStateView.pictureLeast;
    // One that is not shown keeps a size it can be built at.
    picture?.layout(
      BoxConstraints.tight(
        Size.square(math.max(side, AttachStateView.pictureLeast)),
      ),
    );
    if (_showsPicture) free -= side + AttachStateView.pictureGap;
    if (_centred) y += free / 2;
    if (picture != null && _showsPicture) {
      place(picture, (width - side) / 2, y);
      y += side + AttachStateView.pictureGap;
    }
    place(
      content,
      _padding.left + (inner.maxWidth - content.size.width) / 2,
      y,
    );
    y += content.size.height;
    size = constraints.constrain(Size(width, y + _padding.bottom));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in _shown) {
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in _shown) {
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, position) =>
            child.hitTest(result, position: position),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) =>
      _shown.forEach(visitor);
}
