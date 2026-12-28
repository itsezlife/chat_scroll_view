import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_item.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Which page of one message menu is shown over its rows, and how far it is
/// in. The session's back and Escape ask it first.
///
/// While a page turns, a press that opens or closes one does nothing.
final class ChatMessageMenuPages extends ChangeNotifier
    implements ChatMessageMenuPageHandle {
  /// The pages of a menu; [onClose] closes it whole.
  ChatMessageMenuPages({
    required TickerProvider vsync,
    required VoidCallback onClose,
  }) : _onClose = onClose,
       _turn = AnimationController(vsync: vsync);

  /// A swipe back released faster than this, in logical pixels a second,
  /// goes back wherever it is.
  static const double flingVelocity = 600;

  final VoidCallback _onClose;
  final AnimationController _turn;
  ChatMessageMenuPageItem? _shown;
  var _dragged = false;

  /// The page shown, or turning in or out; null on the rows.
  ChatMessageMenuPageItem? get shown => _shown;

  /// How far the page is in: 0 on the rows, 1 on the page.
  Animation<double> get progress => _turn;

  /// Opens [item]'s page.
  void open(ChatMessageMenuPageItem item) {
    if (_shown != null) return;
    _shown = item;
    notifyListeners();
    _go(1);
  }

  /// Returns to the rows. False when they are shown already.
  bool stepBack() {
    if (_shown == null) return false;
    if (!_turn.isAnimating && !_dragged) _go(0);
    return true;
  }

  @override
  void back() => stepBack();

  @override
  void close() => _onClose();

  /// A swipe on the page began.
  void dragStart() => _dragged = _shown != null && _turn.value == 1;

  /// The swipe moved [fraction] of the page's width toward its end.
  void dragUpdate(double fraction) {
    if (_dragged) _turn.value -= fraction;
  }

  /// The swipe was released at [velocity] toward the page's end.
  void dragEnd(double velocity) {
    if (!_dragged) return;
    _dragged = false;
    final back = velocity >= flingVelocity || _turn.value < 0.5;
    if (_turn.value == 1) return;
    _go(back ? 0 : 1);
  }

  void _go(double to) {
    final duration = _shown?.duration ?? Duration.zero;
    if (duration == Duration.zero) {
      _turn.value = to;
      _landed();
      return;
    }
    unawaited(
      _turn
          .animateTo(to, duration: duration, curve: Curves.ease)
          .orCancel
          .then((_) => _landed(), onError: (Object _) {}),
    );
  }

  void _landed() {
    if (_turn.value > 0 || _shown == null) return;
    _shown = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }
}

/// The action card's [rows], or the page shown in their place: the page
/// slides in from the end as the rows leave to the start and fade, and the
/// card goes from the one's size to the other's.
class ChatMessageMenuPageTurn extends StatelessWidget {
  /// Turns between [rows] and [pages]' page.
  const ChatMessageMenuPageTurn({
    required this.pages,
    required this.rows,
    this.maxHeight = double.infinity,
    super.key,
  });

  /// The pages.
  final ChatMessageMenuPages pages;

  /// The menu's rows.
  final Widget rows;

  /// The tallest a page may be.
  final double maxHeight;

  static const Set<PointerDeviceKind> _swiped = {
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: pages,
    child: rows,
    builder: (context, rows) {
      final shown = pages.shown;
      return ClipRect(
        clipBehavior: shown == null ? Clip.none : Clip.hardEdge,
        child: _PageTurn(
          progress: pages.progress,
          maxHeight: maxHeight,
          rows: _turned(
            // Half way out, faded by the middle.
            offset: (t) => -t / 2,
            opacity: (t) => 1 - 2 * t,
            covered: shown != null,
            child: rows!,
          ),
          page: switch (shown) {
            null => null,
            final item => _turned(
              offset: (t) => 1 - t,
              opacity: (t) => 2 * t - 1,
              covered: false,
              child: Builder(
                builder: (context) => _swipeable(
                  context,
                  Builder(builder: (context) => item.page(context, pages)),
                ),
              ),
            ),
          },
        ),
      );
    },
  );

  Widget _turned({
    required double Function(double t) offset,
    required double Function(double t) opacity,
    required bool covered,
    required Widget child,
  }) => IgnorePointer(
    ignoring: covered,
    child: ExcludeSemantics(
      excluding: covered,
      child: AnimatedBuilder(
        animation: pages.progress,
        child: child,
        builder: (context, child) {
          final t = pages.progress.value;
          final rtl = Directionality.of(context) == TextDirection.rtl;
          return FractionalTranslation(
            translation: Offset(rtl ? -offset(t) : offset(t), 0),
            child: Opacity(opacity: opacity(t).clamp(0, 1), child: child),
          );
        },
      ),
    ),
  );

  Widget _swipeable(BuildContext context, Widget child) {
    final toEnd = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    return GestureDetector(
      supportedDevices: _swiped,
      onHorizontalDragStart: (_) => pages.dragStart(),
      onHorizontalDragUpdate: (details) => pages.dragUpdate(
        toEnd * details.primaryDelta! / math.max(1, context.size!.width),
      ),
      onHorizontalDragEnd: (details) =>
          pages.dragEnd(toEnd * (details.primaryVelocity ?? 0)),
      onHorizontalDragCancel: () => pages.dragEnd(0),
      child: child,
    );
  }
}

enum _TurnSlot { rows, page }

class _PageTurn
    extends SlottedMultiChildRenderObjectWidget<_TurnSlot, RenderBox> {
  const _PageTurn({
    required this.progress,
    required this.maxHeight,
    required this.rows,
    required this.page,
  });

  final Animation<double> progress;
  final double maxHeight;
  final Widget rows;
  final Widget? page;

  @override
  Iterable<_TurnSlot> get slots => _TurnSlot.values;

  @override
  Widget? childForSlot(_TurnSlot slot) => switch (slot) {
    _TurnSlot.rows => rows,
    _TurnSlot.page => page,
  };

  @override
  _RenderPageTurn createRenderObject(BuildContext context) =>
      _RenderPageTurn(progress, maxHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderPageTurn renderObject) =>
      renderObject
        ..progress = progress
        ..maxHeight = maxHeight;
}

class _RenderPageTurn extends RenderBox
    with SlottedContainerRenderObjectMixin<_TurnSlot, RenderBox> {
  _RenderPageTurn(this._progress, this._maxHeight);

  Animation<double> _progress;
  set progress(Animation<double> value) {
    if (identical(value, _progress)) return;
    if (attached) {
      _progress.removeListener(markNeedsLayout);
      value.addListener(markNeedsLayout);
    }
    _progress = value;
    markNeedsLayout();
  }

  double _maxHeight;
  set maxHeight(double value) {
    if (value == _maxHeight) return;
    _maxHeight = value;
    markNeedsLayout();
  }

  // The rows' width while they are the whole card: they keep it as it
  // turns, so no label is cut on the way.
  double? _rowsWidth;

  RenderBox get _rows => childForSlot(_TurnSlot.rows)!;
  RenderBox? get _page => childForSlot(_TurnSlot.page);
  double get _t => _page == null ? 0 : _progress.value;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _progress.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _progress.removeListener(markNeedsLayout);
    super.detach();
  }

  double _between(double rows, double Function(RenderBox page) page) =>
      switch (_page) {
        final box? => rows + (page(box) - rows) * _t,
        null => rows,
      };

  @override
  double computeMinIntrinsicWidth(double height) => _between(
    _rows.getMinIntrinsicWidth(height),
    (page) => page.getMinIntrinsicWidth(height),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => _between(
    _rows.getMaxIntrinsicWidth(height),
    (page) => page.getMaxIntrinsicWidth(height),
  );

  @override
  double computeMinIntrinsicHeight(double width) => _between(
    _rows.getMinIntrinsicHeight(width),
    (page) => math.min(_maxHeight, page.getMinIntrinsicHeight(width)),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => _between(
    _rows.getMaxIntrinsicHeight(width),
    (page) => math.min(_maxHeight, page.getMaxIntrinsicHeight(width)),
  );

  BoxConstraints _rowsIn(BoxConstraints constraints) => constraints.copyWith(
    minWidth: _t == 0 ? null : _rowsWidth,
    maxWidth: _t == 0 ? null : _rowsWidth,
    minHeight: 0,
  );

  BoxConstraints _pageIn(BoxConstraints constraints, RenderBox page) {
    final width = _t == 1 && constraints.hasTightWidth
        ? constraints.maxWidth
        : page.getMaxIntrinsicWidth(double.infinity);
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: math.min(constraints.maxHeight, _maxHeight),
    );
  }

  Size _sizeOf(BoxConstraints constraints, Size rows, Size? page) =>
      constraints.constrain(page == null ? rows : Size.lerp(rows, page, _t)!);

  @override
  Size computeDryLayout(BoxConstraints constraints) => _sizeOf(
    constraints,
    _rows.getDryLayout(_rowsIn(constraints)),
    _page?.getDryLayout(_pageIn(constraints, _page!)),
  );

  @override
  void performLayout() {
    final rows = _rows..layout(_rowsIn(constraints), parentUsesSize: true);
    if (_t == 0) _rowsWidth = rows.size.width;
    final page = _page;
    page?.layout(_pageIn(constraints, page), parentUsesSize: true);
    size = _sizeOf(constraints, rows.size, page?.size);
    // Both keep to the start edge.
    for (final child in children) {
      (child.parentData! as BoxParentData).offset = Offset.zero;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(child, offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in [?_page, _rows]) {
      if (child.hitTest(result, position: position)) return true;
    }
    return false;
  }
}
