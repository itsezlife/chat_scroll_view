import 'package:chat_ui/src/player/player_bar_controller.dart';
import 'package:chat_ui/src/player/player_bar_policy.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/skin/player_bar_clock.dart';
import 'package:chat_ui/src/player/skin/player_bar_controls.dart';
import 'package:chat_ui/src/player/skin/player_bar_layout.dart';
import 'package:chat_ui/src/player/skin/player_bar_line_view.dart';
import 'package:chat_ui/src/player/skin/player_bar_order_button.dart';
import 'package:chat_ui/src/player/skin/player_bar_slots.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chat_ui/src/player/skin/player_bar_speed_button.dart';
import 'package:chat_ui/src/player/skin/player_bar_style.dart';
import 'package:chat_ui/src/player/skin/player_bar_swipe.dart';
import 'package:chat_ui/src/player/skin/player_bar_text_view.dart';
import 'package:chat_ui/src/player/skin/player_bar_volume_button.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The player bar as a row: the default skin of a [PlayerBarController].
///
/// It is as wide as its place and as tall as the style's `extent`, draws no
/// card, and is a row of a header panel stack (`PlayerBarPanel`) or stands
/// anywhere else. While the bar is hidden it keeps what it showed, so that it
/// can leave; one that has shown nothing is empty.
///
/// The look is [style], the colours `PlayerBarTokens`, the words
/// `PlayerStrings` and `PlayerControlStrings`, and each part has a builder in
/// [slots]. A host with a row of its own needs the controller only.
class PlayerBarRow extends StatefulWidget {
  /// The row of [bar] in [style].
  const PlayerBarRow({
    required this.bar,
    required this.style,
    this.slots = const PlayerBarSlots(),
    this.enters = false,
    this.now,
    super.key,
  });

  /// Finds the lines of text.
  static const ValueKey<String> textKey = ValueKey('player bar text');

  /// Finds the line that tells how far the item is.
  static const ValueKey<String> lineKey = ValueKey('player bar line');

  /// What it shows and takes what the user does.
  final PlayerBarController bar;

  /// How it looks.
  final PlayerBarStyle style;

  /// The parts the host draws.
  final PlayerBarSlots slots;

  /// Whether the row comes in as it is built: its glyph then turns from play to
  /// pause.
  final bool enters;

  /// The local time a date is told against; null for the device's.
  final ValueGetter<DateTime>? now;

  @override
  State<PlayerBarRow> createState() => _PlayerBarRowState();
}

class _PlayerBarRowState extends State<PlayerBarRow>
    with TickerProviderStateMixin {
  late final PlayerBarClock _clock = PlayerBarClock(widget.bar);
  late final PlayerBarSwipe _swipe;
  late final AnimationController _over;
  final GlobalKey _text = GlobalKey();
  PlayerBarState$Shown? _shown;

  @override
  void initState() {
    super.initState();
    _swipe = PlayerBarSwipe(vsync: this);
    _over = AnimationController(vsync: this);
    widget.bar.addListener(_onBar);
    _keep();
  }

  @override
  void didUpdateWidget(PlayerBarRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bar == widget.bar) return;
    oldWidget.bar.removeListener(_onBar);
    widget.bar.addListener(_onBar);
    _clock.player = widget.bar;
    _keep();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock.isMuted = !TickerMode.valuesOf(context).enabled;
  }

  @override
  void dispose() {
    _clock.dispose();
    _swipe.dispose();
    _over.dispose();
    widget.bar.removeListener(_onBar);
    super.dispose();
  }

  void _keep() {
    if (widget.bar.value case final PlayerBarState$Shown shown) _shown = shown;
  }

  void _onBar() => setState(_keep);

  static Set<PlayerBarPart> _partsOf(PlayerBarState$Shown shown) => {
    PlayerBarPart.toggle,
    PlayerBarPart.close,
    if (shown.text.hasTimeAside) PlayerBarPart.time,
    for (final control in shown.controls)
      switch (control) {
        PlayerBarControl.previous => PlayerBarPart.previous,
        PlayerBarControl.next => PlayerBarPart.next,
        PlayerBarControl.speed => PlayerBarPart.speed,
        PlayerBarControl.order => PlayerBarPart.order,
        PlayerBarControl.repeat => PlayerBarPart.repeat,
        PlayerBarControl.volume => PlayerBarPart.volume,
      },
  };

  double _textWidth() {
    final text = _text.currentContext?.findRenderObject();
    return text is RenderBox && text.hasSize ? text.size.width : 0;
  }

  void _come(PlayerBarCollapse collapse, {required bool isOver}) {
    _over.duration = ChromeMotionScope.of(
      context,
    ).speed.scale(collapse.fade.duration);
    isOver ? _over.forward() : _over.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    final style = widget.style;
    if (shown == null) return SizedBox(height: style.extent);
    final view = PlayerBarView(bar: widget.bar, shown: shown, style: style);
    final collapse = style.collapse;
    if (collapse == null) return _row(context, view);
    return MouseRegion(
      onEnter: (_) => _come(collapse, isOver: true),
      onExit: (_) => _come(collapse, isOver: false),
      opaque: false,
      child: LayoutBuilder(
        builder: (context, constraints) =>
            constraints.maxWidth >= collapse.below
            ? _row(context, view)
            : AnimatedBuilder(
                animation: _over,
                builder: (context, _) => _row(
                  context,
                  view,
                  collapsed: collapse.parts,
                  revealed: collapse.fade.curve.transform(_over.value),
                ),
              ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    PlayerBarView view, {
    Set<PlayerBarPart> collapsed = const {},
    double revealed = 1,
  }) {
    final PlayerBarView(:shown, :style) = view;
    final present = _partsOf(shown);
    return CustomMultiChildLayout(
      delegate: PlayerBarLayout(
        style: style,
        present: present,
        direction: Directionality.of(context),
        collapsed: collapsed,
        revealed: revealed,
      ),
      children: [
        LayoutId(
          id: PlayerBarLayer.surface,
          child: PlayerBarSurface(
            view: view,
            swipe: _swipe,
            textWidth: _textWidth,
          ),
        ),
        LayoutId(
          id: PlayerBarLayer.text,
          child: KeyedSubtree(
            key: PlayerBarRow.textKey,
            child: _slot(
              context,
              view,
              widget.slots.text,
              // The surface under it takes the press.
              IgnorePointer(
                key: _text,
                child: PlayerBarSwipeText(
                  swipe: _swipe,
                  edge: style.text.edgeFade,
                  child: PlayerBarLines(
                    view: view,
                    clock: _clock,
                    now: widget.now?.call() ?? DateTime.now(),
                  ),
                ),
              ),
            ),
          ),
        ),
        for (final spec in [...style.leading, ...style.trailing])
          if (present.contains(spec.part))
            LayoutId(
              id: spec.part,
              child: KeyedSubtree(
                key: ValueKey(spec.part),
                child: _seen(
                  view,
                  spec.part,
                  collapsed.contains(spec.part) ? revealed : null,
                  _slot(
                    context,
                    view,
                    widget.slots.parts[spec.part],
                    _partOf(view, spec),
                  ),
                ),
              ),
            ),
        // Above the text and the buttons, whose lowest edge it may cover.
        if (shown.progress != PlayerBarProgress.none)
          LayoutId(
            id: PlayerBarLayer.line,
            child: KeyedSubtree(
              key: PlayerBarRow.lineKey,
              child: _slot(
                context,
                view,
                widget.slots.line,
                PlayerBarProgressLine(view: view, clock: _clock),
              ),
            ),
          ),
      ],
    );
  }

  /// A part, as much of it as is [revealed] where a narrow row hides it: the speed goes out of a swipe's way.
  Widget _seen(
    PlayerBarView view,
    PlayerBarPart part,
    double? revealed,
    Widget child,
  ) {
    final there = revealed == null
        ? child
        : IgnorePointer(
            ignoring: revealed <= 0,
            child: Opacity(opacity: revealed, child: child),
          );
    if (part != PlayerBarPart.speed || !view.shown.canSwipe) return there;
    final fade = view.style.swipe.fade;
    return ListenableBuilder(
      listenable: _swipe,
      child: there,
      builder: (context, child) => AnimatedOpacity(
        opacity: _swipe.isMoving ? 0 : 1,
        duration: ChromeMotionScope.of(context).speed.scale(fade.duration),
        curve: fade.curve,
        child: child,
      ),
    );
  }

  Widget _partOf(PlayerBarView view, PlayerBarPartSpec spec) =>
      switch (spec.part) {
        PlayerBarPart.time => PlayerBarTime(view: view, clock: _clock),
        PlayerBarPart.toggle ||
        PlayerBarPart.close ||
        PlayerBarPart.previous ||
        PlayerBarPart.next ||
        PlayerBarPart.repeat => PlayerBarGlyphButton(
          view: view,
          spec: spec,
          enters: widget.enters,
        ),
        PlayerBarPart.order => PlayerBarOrderButton(
          view: view,
          spec: spec,
          slots: widget.slots,
        ),
        PlayerBarPart.speed => PlayerBarSpeedButton(
          view: view,
          spec: spec,
          slots: widget.slots,
        ),
        PlayerBarPart.volume => PlayerBarVolumeButton(view: view, spec: spec),
      };

  static Widget _slot(
    BuildContext context,
    PlayerBarView view,
    PlayerBarPartBuilder? builder,
    Widget stock,
  ) => builder?.call(context, view, stock) ?? stock;
}
