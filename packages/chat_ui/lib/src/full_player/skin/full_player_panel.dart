import 'dart:async';

import 'package:chat_ui/src/full_player/full_player_controller.dart';
import 'package:chat_ui/src/full_player/full_player_policy.dart';
import 'package:chat_ui/src/full_player/full_player_state.dart';
import 'package:chat_ui/src/full_player/skin/full_player_buttons.dart';
import 'package:chat_ui/src/full_player/skin/full_player_slots.dart';
import 'package:chat_ui/src/full_player/skin/full_player_specs.dart';
import 'package:chat_ui/src/full_player/skin/full_player_style.dart';
import 'package:chat_ui/src/full_player/skin/full_player_tracks.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart' show PointerHoverEvent;
import 'package:flutter/widgets.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackSide;

/// The full player in a panel: the order of the queue and its list.
class FullPlayerPanel extends StatefulWidget {
  /// The panel of [full] in [style].
  const FullPlayerPanel({
    required this.full,
    required this.style,
    this.slots = const FullPlayerSlots(),
    super.key,
  });

  /// What it shows.
  final FullPlayerController full;

  /// How it looks.
  final FullPlayerStyle style;

  /// The parts the host draws.
  final FullPlayerSlots slots;

  /// Whether [full] has enough for a panel in [style].
  static bool isWorthwhile(FullPlayerController full, FullPlayerStyle style) =>
      switch (full.value) {
        FullPlayerState$Open(:final list?) =>
          list.rows.length >= style.panel.leastRows,
        _ => false,
      };

  @override
  State<FullPlayerPanel> createState() => _FullPlayerPanelState();
}

class _FullPlayerPanelState extends State<FullPlayerPanel> {
  final FullPlayerScroll _scroll = FullPlayerScroll();
  FullPlayerState$Open? _shown;

  @override
  void initState() {
    super.initState();
    widget.full.addListener(_onFull);
    _read();
  }

  @override
  void didUpdateWidget(FullPlayerPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.full == widget.full) return;
    oldWidget.full.removeListener(_onFull);
    widget.full.addListener(_onFull);
    _read();
  }

  @override
  void dispose() {
    widget.full.removeListener(_onFull);
    _scroll.dispose();
    super.dispose();
  }

  void _onFull() => setState(_read);

  // What it showed last stays while it leaves.
  void _read() {
    if (widget.full.value case final FullPlayerState$Open shown
        when shown.list != null) {
      _shown = shown;
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    final list = shown?.list;
    if (shown == null || list == null) return const SizedBox();
    final style = widget.style;
    final FullPlayerStyle(panel: spec, :row) = style;
    final view = FullPlayerView(full: widget.full, shown: shown, style: style);
    final tokens = ChromeThemeScope.fullPlayerOf(context);
    final ends = [
      list.above,
      list.below,
    ].where((side) => side != PlaybackSide.end).length;
    return Container(
      width: spec.width,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tokens.sheet,
        borderRadius: BorderRadius.circular(spec.radius),
        boxShadow: [
          if (spec.elevation > 0)
            BoxShadow(
              color: tokens.panelShadow,
              blurRadius: spec.elevation,
              offset: Offset(0, spec.elevation / 4),
            ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (spec.head > 0) _head(context, view),
          Padding(
            padding: spec.padding,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: spec.listHeight),
              child: SizedBox(
                height: list.rows.length * row.extent + ends * row.endExtent,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    _scroll.lay(
                      list,
                      item: shown.item,
                      row: row,
                      lead: 0,
                      viewport: constraints.maxHeight,
                    );
                    return FullPlayerTracks(
                      view: view,
                      list: list,
                      scroll: _scroll,
                      lead: 0,
                      slots: widget.slots,
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _head(BuildContext context, FullPlayerView view) {
    final spec = view.style.panel;
    final part = widget.slots.parts[spec.order.part];
    final button = FullPlayerModeButton(
      view: view,
      spec: spec.order,
      slots: widget.slots,
      opensMenu: true,
    );
    final stock = Padding(
      padding: EdgeInsetsDirectional.only(
        start: spec.headInset,
        end: spec.headInset - (spec.order.size - spec.order.glyph) / 2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              ChromeStringsScope.fullPlayerOf(context).title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ChromeTypography.of(context).copyWith(
                fontSize: spec.headSize,
                fontWeight: view.style.row.titleWeight,
                color: ChromeThemeScope.fullPlayerOf(context).title,
              ),
            ),
          ),
          if (view.shown.controls.contains(FullPlayerControl.order))
            SizedBox.square(
              key: ValueKey(spec.order.part),
              dimension: spec.order.size,
              child: part?.call(context, view, button) ?? button,
            ),
        ],
      ),
    );
    return SizedBox(
      height: spec.head,
      child: widget.slots.panelHead?.call(context, view, stock) ?? stock,
    );
  }
}

/// Puts a [FullPlayerPanel] under what it opened from, and takes it away once
/// the pointer has left both.
class FullPlayerPanelLayer extends StatefulWidget {
  /// The [panel] at [anchor], in the layer's own coordinates.
  const FullPlayerPanelLayer({
    required this.panel,
    required this.anchor,
    required this.isLeaving,
    required this.onLeave,
    required this.onGone,
    super.key,
  });

  /// The panel.
  final FullPlayerPanel panel;

  /// What it opened from.
  final Rect anchor;

  /// Whether it goes.
  final bool isLeaving;

  /// It is to go: the player says so, or the window has no room for it.
  final VoidCallback onLeave;

  /// It has gone.
  final VoidCallback onGone;

  @override
  State<FullPlayerPanelLayer> createState() => _FullPlayerPanelLayerState();
}

class _FullPlayerPanelLayerState extends State<FullPlayerPanelLayer>
    with SingleTickerProviderStateMixin {
  final GlobalKey _panel = GlobalKey();
  late final AnimationController _seen = AnimationController(vsync: this);
  bool? _isOver;

  // Where the fade leads. It is built again while it runs, and one started
  // anew each time would never keep its time.
  double? _to;

  FullPlayerController get _full => widget.panel.full;

  @override
  void initState() {
    super.initState();
    _full
      ..addListener(_onFull)
      ..addCloseListener(widget.onLeave);
    WidgetsBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    _seen.addStatusListener((status) {
      if (status.isDismissed && widget.isLeaving) widget.onGone();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final form = _full.policy.form.of(
      ChromeWidthClass.of(context),
      ChromeInputClass.of(context),
    );
    if (form != FullPlayerForm.panel && !widget.isLeaving) {
      scheduleMicrotask(widget.onLeave);
    }
    _follow();
  }

  @override
  void didUpdateWidget(FullPlayerPanelLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _follow();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    if (!_full.isDisposed) _full.removeListener(_onFull);
    _full.removeCloseListener(widget.onLeave);
    _seen.dispose();
    super.dispose();
  }

  void _follow() {
    final fade = widget.panel.style.panel.fade;
    final to = widget.isLeaving ? 0.0 : 1.0;
    if (_to == to) return;
    _to = to;
    if (_seen.value == to) {
      if (widget.isLeaving) scheduleMicrotask(widget.onGone);
      return;
    }
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : ChromeMotionScope.of(context).speed.scale(fade.duration);
    unawaited(
      widget.isLeaving
          ? _seen.animateBack(to, duration: duration, curve: fade.curve)
          : _seen.animateTo(to, duration: duration, curve: fade.curve),
    );
  }

  void _onFull() {
    if (_full.value is FullPlayerState$Closed) widget.onLeave();
  }

  void _onPointer(PointerEvent event) {
    if (event is! PointerHoverEvent && event is! PointerMoveEvent) return;
    final layer = context.findRenderObject();
    final panel = _panel.currentContext?.findRenderObject();
    if (layer is! RenderBox || panel is! RenderBox || !panel.hasSize) return;
    final isOver =
        widget.anchor.contains(layer.globalToLocal(event.position)) ||
        panel.size.contains(panel.globalToLocal(event.position));
    if (isOver == _isOver) return;
    _isOver = isOver;
    _full.hoverPanel(isOver: isOver);
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: widget.isLeaving,
    child: ChromeTextRoot(
      child: CustomSingleChildLayout(
        delegate: _PanelPlace(widget.anchor, widget.panel.style),
        child: FadeTransition(
          opacity: _seen,
          child: KeyedSubtree(key: _panel, child: widget.panel),
        ),
      ),
    ),
  );
}

/// Under the anchor, the middle of the pictures at its start, within the
/// window.
class _PanelPlace extends SingleChildLayoutDelegate {
  const _PanelPlace(this.anchor, this.style);

  final Rect anchor;
  final FullPlayerStyle style;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final FullPlayerPanelSpec(:margin) = style.panel;
    final row = style.row;
    final most = size.width - margin - childSize.width;
    final left = anchor.left - row.coverInset - row.cover / 2;
    return Offset(
      most <= margin
          ? (size.width - childSize.width) / 2
          : left.clamp(margin, most),
      anchor.bottom,
    );
  }

  @override
  bool shouldRelayout(_PanelPlace oldDelegate) =>
      oldDelegate.anchor != anchor || oldDelegate.style != style;
}
