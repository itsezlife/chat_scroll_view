import 'dart:async';
import 'dart:math' as math;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_album.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The hand on a [ConfirmBoxAlbum]: it gives the album its time, scrolls the
/// list around the group while a picture is held near its edge, and puts a
/// dropped picture in its place in the selection.
///
/// It draws nothing. What shows the group tells it the pointer, on the screen
/// ([lift], [carry], [drop], [cancel]), and to [run] after it gave the album
/// another layout.
///
/// ```dart
/// late final _drag = ConfirmBoxAlbumDrag(
///   album: _album,
///   selection: box.selection,
///   vsync: this,
///   toGroup: (global) => switch (context.findRenderObject()) {
///     final RenderBox group => group.globalToLocal(global),
///     _ => global,
///   },
/// );
/// ```
final class ConfirmBoxAlbumDrag {
  /// A hand on [album], whose pictures are a part of [selection].
  ConfirmBoxAlbumDrag({
    required this.album,
    required this.selection,
    required this.toGroup,
    required TickerProvider vsync,
  }) {
    _$ticker = vsync.createTicker(_tick);
  }

  /// The pictures.
  final ConfirmBoxAlbum album;

  /// The items, whose order a drop changes.
  final AttachSelection selection;

  /// Where a point of the screen is in the group.
  final Offset Function(Offset global) toGroup;

  late final Ticker _$ticker;
  Duration _started = Duration.zero;

  // The list around the group while a picture of it is held.
  ScrollPosition? _list;
  EdgeDraggingAutoScroller? _edge;
  Offset _pointer = Offset.zero;

  /// Takes the picture [id] at [pointer]; [list] is what the group scrolls in.
  void lift(AttachItemId id, Offset pointer, {ScrollableState? list}) {
    if (album.held != null) return;
    album.grab(id, toGroup(pointer));
    _pointer = pointer;
    if (list != null) _takeList(list);
    run();
  }

  /// The pointer is at [pointer].
  void carry(Offset pointer) {
    _pointer = pointer;
    _follow();
    _pushEdge();
  }

  /// Lets the picture go into the gap, and moves its item there.
  void drop() {
    _letListGo();
    final ids = album.ids;
    final moved = album.drop();
    run();
    if (moved == null) return;
    // The group is a part of the selection: move by the items' places in it.
    final all = [for (final item in selection.items) item.id];
    final from = all.indexOf(ids[moved.from]);
    final to = all.indexOf(ids[moved.to]);
    if (from >= 0 && to >= 0) selection.reorder(from, to);
  }

  /// Lets the picture go back to where it was.
  void cancel() {
    _letListGo();
    album.release();
    run();
  }

  /// Gives the album its time for as long as it moves.
  void run() {
    if (_$ticker.isActive || !album.isMoving) return;
    _started = album.now;
    unawaited(_$ticker.start());
  }

  void _tick(Duration elapsed) {
    album.advance(_started + elapsed);
    if (!album.isMoving) _$ticker.stop();
  }

  void _takeList(ScrollableState list) {
    _list = list.position..addListener(_follow);
    final speed = album.style.scrollSpeed;
    if (speed <= 0) return;
    _edge = EdgeDraggingAutoScroller(
      list,
      // It goes 20 a step at the most.
      velocityScalar: speed / 20,
      onScrollViewScrolled: _pushEdge,
    );
  }

  void _letListGo() {
    _list?.removeListener(_follow);
    _edge?.stopAutoScroll();
    _list = null;
    _edge = null;
  }

  // The list scrolled under the pointer, by the edge or by the wheel.
  void _follow() {
    album.move(toGroup(_pointer));
    run();
  }

  void _pushEdge() {
    final edge = _edge;
    if (edge == null) return;
    // Taken out of the box while it was held.
    if (album.held == null) return _letListGo();
    // No more than the list itself, or it would scroll both ways.
    final reach = math.min(
      album.style.scrollEdge,
      (_list?.viewportDimension ?? 0) / 3,
    );
    edge.startAutoScrollIfNecessary(
      Rect.fromCenter(center: _pointer, width: 0, height: 2 * reach),
    );
  }

  /// Lets go of the list and the clock. The album is its owner's.
  void dispose() {
    _letListGo();
    _$ticker.dispose();
  }
}
