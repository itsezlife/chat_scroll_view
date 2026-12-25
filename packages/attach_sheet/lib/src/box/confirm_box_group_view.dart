import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_album.dart';
import 'package:attach_sheet/src/box/confirm_box_album_drag.dart';
import 'package:attach_sheet/src/box/confirm_box_controller.dart';
import 'package:attach_sheet/src/box/confirm_box_controls.dart';
import 'package:attach_sheet/src/box/confirm_box_group.dart';
import 'package:attach_sheet/src/box/confirm_box_item_frame.dart';
import 'package:attach_sheet/src/box/confirm_box_lift.dart';
import 'package:attach_sheet/src/box/confirm_box_media.dart';
import 'package:attach_sheet/src/box/confirm_box_single.dart';
import 'package:attach_sheet/src/box/confirm_box_slots.dart';
import 'package:attach_sheet/src/policy/confirm_box_group_styles.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart' hide RichText;

/// A media group in the places its layout gives, moved by its
/// [ConfirmBoxAlbum] where the family reorders.
class ConfirmBoxGroupView extends StatefulWidget {
  /// The group of [items], [width] wide.
  const ConfirmBoxGroupView({
    required this.items,
    required this.width,
    required this.slots,
    super.key,
  });

  /// The items, in their order.
  final List<AttachItem> items;

  /// How wide it is.
  final double width;

  /// The host's parts.
  final ConfirmBoxSlots slots;

  @override
  State<ConfirmBoxGroupView> createState() => _ConfirmBoxGroupViewState();
}

class _ConfirmBoxGroupViewState extends State<ConfirmBoxGroupView>
    with SingleTickerProviderStateMixin {
  final ConfirmBoxAlbum _album = ConfirmBoxAlbum(ConfirmBoxGroupStyle.$Desktop);
  late final ConfirmBoxAlbumDrag _drag = ConfirmBoxAlbumDrag(
    album: _album,
    selection: ConfirmBoxScope.of(context).box.selection,
    vsync: this,
    toGroup: (global) => switch (context.findRenderObject()) {
      final RenderBox group => group.globalToLocal(global),
      _ => global,
    },
  );
  final ConfirmBoxReading _reading = ConfirmBoxReading();

  @override
  void dispose() {
    _drag.dispose();
    _album.dispose();
    super.dispose();
  }

  // Drawn anew: the one that is lifted goes over the others.
  void _lift(AttachItemId id, Offset pressed) => setState(
    () => _drag.lift(id, pressed, list: Scrollable.maybeOf(context)),
  );

  void _drop() => setState(_drag.drop);

  void _cancel() => setState(_drag.cancel);

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    final style = box.style.group;
    _album.style = style.withSpeed(ChromeMotionScope.of(context).speed);
    final layout = widget.slots.groupLayout ?? ConfirmBoxGroup.squares;
    return ListenableBuilder(
      listenable: box.pictures,
      builder: (context, _) {
        final sizes = {
          for (final item in widget.items) item.id: box.pictures.sizeOf(item),
        };
        final group = layout([...sizes.values], widget.width);
        _album.show([...sizes.keys], group, settles: !_reading.reads(sizes));
        _drag.run();
        final cells = [
          for (final (index, item) in widget.items.indexed)
            LayoutId(
              key: ValueKey(item.id),
              id: item.id,
              child: _cell(box, item, group, index),
            ),
        ];
        final top = widget.items.indexWhere((item) => item.id == _album.top);
        if (top >= 0) cells.add(cells.removeAt(top));
        return CustomMultiChildLayout(
          key: const ValueKey('confirm-box-strip'),
          delegate: _AlbumDelegate(_album, width: widget.width),
          children: cells,
        );
      },
    );
  }

  Widget _cell(
    ConfirmBoxController box,
    AttachItem item,
    ConfirmBoxGroup group,
    int index,
  ) {
    final style = box.style.group;
    final place = group.places[index];
    final isHeld = _album.held == item.id;
    Widget picture = ClipRRect(
      borderRadius: _cornersOf(place, group, Radius.circular(style.radius)),
      child: ListenableBuilder(
        listenable: _album,
        child: SizedBox.expand(
          key: ValueKey('confirm-box-thumb-${item.id}'),
          child: ConfirmBoxMedia(
            item: item,
            size: place.size,
            slots: widget.slots,
            album: _album,
          ),
        ),
        builder: (context, child) => Padding(
          padding: EdgeInsets.all(_album.style.shrink * _album.lift),
          child: child,
        ),
      ),
    );
    if (style.reorders) {
      picture = RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          ConfirmBoxLiftRecognizer:
              GestureRecognizerFactoryWithHandlers<ConfirmBoxLiftRecognizer>(
                () => ConfirmBoxLiftRecognizer(debugOwner: this),
                (recognizer) => recognizer
                  ..slop = style.slop
                  ..hold = style.hold
                  ..hasClick = box.canEdit(item)
                  ..onLift = ((pressed) => _lift(item.id, pressed))
                  ..onCarry = _drag.carry
                  ..onDrop = _drop
                  ..onCancel = _cancel,
              ),
        },
        child: picture,
      );
    }
    return ConfirmBoxItemFrame(
      item: item,
      size: place.size,
      slots: widget.slots,
      album: _album,
      isHeld: isHeld,
      child: picture,
    );
  }

  // Round where [place] is in a corner of the group.
  BorderRadius _cornersOf(Rect place, ConfirmBoxGroup group, Radius radius) {
    const near = 0.5;
    final bounds = group.places.reduce((a, b) => a.expandToInclude(b));
    final isLeft = place.left < bounds.left + near;
    final isTop = place.top < bounds.top + near;
    final isRight = place.right > bounds.right - near;
    final isBottom = place.bottom > bounds.bottom - near;
    return BorderRadius.only(
      topLeft: isTop && isLeft ? radius : Radius.zero,
      topRight: isTop && isRight ? radius : Radius.zero,
      bottomLeft: isBottom && isLeft ? radius : Radius.zero,
      bottomRight: isBottom && isRight ? radius : Radius.zero,
    );
  }
}

/// Puts the pictures where [album] has them.
class _AlbumDelegate extends MultiChildLayoutDelegate {
  _AlbumDelegate(this.album, {required this.width}) : super(relayout: album);

  final ConfirmBoxAlbum album;
  final double width;

  @override
  Size getSize(BoxConstraints constraints) =>
      constraints.constrain(Size(width, album.height));

  @override
  void performLayout(Size size) {
    for (final id in album.ids) {
      final rect = album.rectOf(id);
      layoutChild(id, BoxConstraints.tight(rect.size));
      positionChild(id, rect.topLeft);
    }
  }

  @override
  bool shouldRelayout(_AlbumDelegate oldDelegate) => true;
}
