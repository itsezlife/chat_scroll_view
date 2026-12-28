import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ReactionChipPolicy$Desktop;
import 'package:chat_ui/src/reactions/quick_reaction_controller.dart';
import 'package:chat_ui/src/reactions/reaction_chips_geometry.dart';
import 'package:chat_ui/src/reactions/reaction_picture.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Draws a chat's quick reaction control over its messages ([child]), each
/// in a [QuickReactionArea].
///
/// Only where the chat is a desktop's: there, and on the web in a wide
/// window under a pointer. A drag over the chat takes the control away.
class QuickReactionLayer extends StatefulWidget {
  /// The layer of [controller]; none while not [enabled].
  const QuickReactionLayer({
    required this.controller,
    required this.set,
    required this.child,
    this.enabled = true,
    this.covered,
    super.key,
  });

  /// The chat's control; the host's, which disposes it.
  final QuickReactionController controller;

  /// Pictures the reactions.
  final ReactionSet set;

  /// Whether the user has the control on.
  final bool enabled;

  /// How far other chrome covers [child] now, read as the pointer moves.
  final EdgeInsets Function()? covered;

  /// The chat.
  final Widget child;

  @override
  State<QuickReactionLayer> createState() => _QuickReactionLayerState();
}

class _QuickReactionLayerState extends State<QuickReactionLayer> {
  final GlobalKey _box = GlobalKey();

  // The part of the chat that is seen, on the screen.
  Rect _seen() => switch (_box.currentContext?.findRenderObject()) {
    final RenderBox box when box.hasSize =>
      (widget.covered?.call() ?? EdgeInsets.zero).deflateRect(
        box.localToGlobal(Offset.zero) & box.size,
      ),
    _ => Rect.zero,
  };

  @override
  void didUpdateWidget(QuickReactionLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled && !widget.enabled) {
      final controller = oldWidget.controller;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) controller.hide();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final offered = switch (ReactionChipsGeometry.policyOf(context)) {
      ReactionChipPolicy$Desktop() => widget.enabled,
      _ => false,
    };
    return _QuickReactionScope(
      controller: offered ? widget.controller : null,
      seen: _seen,
      child: Stack(
        key: _box,
        fit: StackFit.expand,
        children: [
          Listener(
            onPointerMove: (_) => widget.controller.hide(),
            child: widget.child,
          ),
          if (offered)
            Positioned(
              left: 0,
              top: 0,
              child: _Control(controller: widget.controller, set: widget.set),
            ),
        ],
      ),
    );
  }
}

class _QuickReactionScope extends InheritedWidget {
  const _QuickReactionScope({
    required this.controller,
    required this.seen,
    required super.child,
  });

  final QuickReactionController? controller;
  final Rect Function() seen;

  @override
  bool updateShouldNotify(_QuickReactionScope oldWidget) =>
      !identical(oldWidget.controller, controller);
}

/// A message's bubble ([child]), whose pointer brings the quick reaction
/// control of the [QuickReactionLayer] above it. [child] alone without one.
class QuickReactionArea extends StatefulWidget {
  /// The bubble of [message].
  const QuickReactionArea({
    required this.message,
    required this.onLeft,
    required this.reactionsOf,
    required this.child,
    super.key,
  });

  /// The message, as the host knows it.
  final Object message;

  /// Whether the control is at the bubble's left edge: a bubble laid at the
  /// right.
  final bool onLeft;

  /// What the control offers now, the quick reaction first; empty for no
  /// control (a message not sent, a selection).
  final List<Reaction> Function() reactionsOf;

  /// The bubble.
  final Widget child;

  @override
  State<QuickReactionArea> createState() => _QuickReactionAreaState();
}

class _QuickReactionAreaState extends State<QuickReactionArea> {
  final LayerLink _link = LayerLink();
  _QuickReactionScope? _scope;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope = context.dependOnInheritedWidgetOfExactType<_QuickReactionScope>();
  }

  @override
  void didUpdateWidget(QuickReactionArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message != widget.message) _forget(oldWidget.message);
  }

  @override
  void dispose() {
    _forget(widget.message);
    super.dispose();
  }

  // The tree is being built or taken down: the control hears of it after.
  void _forget(Object message) {
    final controller = _scope?.controller;
    if (controller == null || !controller.holds(message)) return;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => controller.forget(message),
    );
  }

  void _onHover(PointerHoverEvent event) {
    final scope = _scope;
    final box = context.findRenderObject()! as RenderBox;
    if (scope?.controller case final controller?) {
      final seen = scope!.seen();
      controller.pointerAt(
        QuickReactionSpot(
          message: widget.message,
          bubble: box.size,
          bounds: Rect.fromPoints(
            box.globalToLocal(seen.topLeft),
            box.globalToLocal(seen.bottomRight),
          ),
          reactions: widget.reactionsOf(),
          onLeft: widget.onLeft,
          link: _link,
        ),
        box.globalToLocal(event.position),
      );
    }
  }

  @override
  Widget build(BuildContext context) => switch (_scope?.controller) {
    final controller? => MouseRegion(
      onHover: _onHover,
      onExit: (_) => controller.pointerGone(widget.message),
      hitTestBehavior: HitTestBehavior.deferToChild,
      child: CompositedTransformTarget(link: _link, child: widget.child),
    ),
    null => widget.child,
  };
}

/// The control as it is drawn: a pill that comes and goes, grows and
/// shrinks, at the message the controller names.
class _Control extends StatefulWidget {
  const _Control({required this.controller, required this.set});

  final QuickReactionController controller;
  final ReactionSet set;

  @override
  State<_Control> createState() => _ControlState();
}

class _ControlState extends State<_Control> {
  static const Duration _toggle = Duration(milliseconds: 120);
  static const Duration _activate = Duration(milliseconds: 150);
  static const Duration _grow = Duration(milliseconds: 300);
  static const Duration _shrink = Duration(milliseconds: 250);

  // How far from an end of the list what is scrolled past fades.
  static const double _fade = 24;

  QuickReactionStage _stage = QuickReactionStage.hidden;
  bool _drawn = false;
  bool _open = false;
  // Tells one showing's motion from the next one's.
  int _showing = 0;
  Duration _time = _toggle;

  @override
  void initState() {
    super.initState();
    _listen(widget.controller);
  }

  @override
  void didUpdateWidget(_Control oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, widget.controller)) return;
    _unlisten(oldWidget.controller);
    _listen(widget.controller);
    _drawn = false;
    _stage = QuickReactionStage.hidden;
  }

  @override
  void dispose() {
    _unlisten(widget.controller);
    super.dispose();
  }

  void _listen(QuickReactionController controller) => controller
    ..addStageListener(_onStage)
    ..addScrollListener(_onScroll);

  void _unlisten(QuickReactionController controller) => controller
    ..removeStageListener(_onStage)
    ..removeScrollListener(_onScroll);

  void _onStage(QuickReactionStage stage) => setState(() {
    const hidden = QuickReactionStage.hidden;
    _time = stage == hidden || _stage == hidden ? _toggle : _activate;
    if (_stage == hidden) {
      _showing++;
      _drawn = true;
      _open = false;
    }
    // Going, it keeps the height it has.
    if (stage != hidden) _open = stage == QuickReactionStage.open;
    _stage = stage;
  });

  void _onScroll(double _) => setState(() {});

  void _onScaled() {
    if (_stage == QuickReactionStage.hidden) setState(() => _drawn = false);
  }

  void _onWheel(PointerSignalEvent event) {
    if (event case PointerScrollEvent(:final scrollDelta)) {
      GestureBinding.instance.pointerSignalResolver.register(
        event,
        (_) => _turn(scrollDelta.dy),
      );
    }
  }

  // A wheel with nothing to turn here is the chat's: the control goes, and
  // the next turn reaches it.
  void _turn(double delta) {
    if (!widget.controller.turn(delta)) widget.controller.hide();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final spot = controller.spot;
    final link = spot?.link;
    if (!_drawn || spot == null || link == null) return const SizedBox.shrink();
    final speed = ChromeMotionScope.of(context).speed;
    final zone = controller.rect.inflate(QuickReactionController.reach);
    return CompositedTransformFollower(
      key: ValueKey(_showing),
      link: link,
      showWhenUnlinked: false,
      offset: zone.topLeft,
      child: IgnorePointer(
        ignoring: _stage == QuickReactionStage.hidden,
        child: SizedBox.fromSize(
          size: zone.size,
          // The room around the control reports the pointer and leaves its
          // presses to what is under it.
          child: MouseRegion(
            hitTestBehavior: HitTestBehavior.translucent,
            onHover: (event) => controller.pointerAt(
              spot,
              controller.rect.inflate(QuickReactionController.reach).topLeft +
                  event.localPosition,
              onControl: true,
            ),
            onExit: (_) =>
                controller.pointerGone(spot.message, onControl: true),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: _open ? 1 : 0),
              duration: speed.scale(_open ? _grow : _shrink),
              curve: Curves.easeOutCirc,
              builder: (context, grown, _) => _pill(context, spot, grown),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(BuildContext context, QuickReactionSpot spot, double grown) {
    final controller = widget.controller;
    const reach = QuickReactionController.reach;
    const rest = QuickReactionController.size;
    final added = controller.grown.height - rest.height;
    final height = rest.height + added * grown;
    final up = controller.up;
    final palette = ChromeThemeScope.paletteOf(context);
    final centre = rest.height / height - 1;
    final speed = ChromeMotionScope.of(context).speed;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: reach,
          top: up ? null : reach,
          bottom: up ? reach : null,
          width: rest.width,
          height: height,
          child: TweenAnimationBuilder<double>(
            tween: Tween(
              begin: QuickReactionStage.hidden.scale,
              end: _stage.scale,
            ),
            duration: speed.scale(_time),
            curve: Curves.easeInOutSine,
            onEnd: _onScaled,
            builder: (context, scale, pill) => Opacity(
              opacity: _opacityAt(scale),
              child: Transform.scale(
                scale: scale,
                // About the round button, whichever way the list grows.
                alignment: Alignment(0, up ? -centre : centre),
                child: pill,
              ),
            ),
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerSignal: _onWheel,
              onPointerPanZoomUpdate: (event) => _turn(-event.localPanDelta.dy),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(rest.height / 2),
                  boxShadow: [
                    BoxShadow(
                      color: palette.shadow.withValues(alpha: 0.24),
                      blurRadius: 6,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(rest.height / 2),
                  child: _faded(
                    grown,
                    Stack(
                      children: [
                        for (final (i, reaction) in spot.reactions.indexed)
                          _slot(reaction, _placeOf(i, grown), up: up),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static double _opacityAt(double scale) {
    final from = QuickReactionStage.hidden.scale;
    return ((scale - from) / (QuickReactionStage.shown.scale - from)).clamp(
      0,
      1,
    );
  }

  // From the round button's edge the list grows from.
  double _placeOf(int index, double grown) {
    final controller = widget.controller;
    final end = controller.spot!.reactions.length > 1
        ? QuickReactionController.endRoom
        : 0;
    return index * QuickReactionController.step +
        (end - controller.scroll) * grown;
  }

  Widget _slot(Reaction reaction, double place, {required bool up}) =>
      Positioned(
        key: ValueKey(reaction),
        left: 0,
        right: 0,
        top: up ? null : place,
        bottom: up ? place : null,
        height: QuickReactionController.size.height,
        child: _Slot(
          reaction: reaction,
          set: widget.set,
          onChosen: widget.controller.choose,
        ),
      );

  // Pictures scrolled past an end of the list fade towards it.
  Widget _faded(double grown, Widget list) {
    final controller = widget.controller;
    if (controller.maxScroll == 0 || grown == 0) return list;
    final near = (controller.scroll / _fade).clamp(0.0, 1.0) * grown;
    final far =
        ((controller.maxScroll - controller.scroll) / _fade).clamp(0.0, 1.0) *
        grown;
    Color at(double hidden) => Color.fromRGBO(0, 0, 0, 1 - hidden);
    const solid = Color(0xFF000000);
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: controller.up ? Alignment.bottomCenter : Alignment.topCenter,
        end: controller.up ? Alignment.topCenter : Alignment.bottomCenter,
        colors: [at(near), solid, solid, at(far)],
        stops: [0, _fade / bounds.height, 1 - _fade / bounds.height, 1],
      ).createShader(bounds),
      child: list,
    );
  }
}

/// One reaction of the control, larger under the pointer.
class _Slot extends StatefulWidget {
  const _Slot({
    required this.reaction,
    required this.set,
    required this.onChosen,
  });

  final Reaction reaction;
  final ReactionSet set;
  final void Function(Reaction reaction, Rect picture) onChosen;

  @override
  State<_Slot> createState() => _SlotState();
}

class _SlotState extends State<_Slot> {
  static const double _hoverScale = 1.24;
  static const Duration _hoverTime = Duration(milliseconds: 200);

  final GlobalKey _picture = GlobalKey();
  bool _hovered = false;

  void _hover({required bool on}) => setState(() => _hovered = on);

  void _choose() {
    final box = _picture.currentContext!.findRenderObject()! as RenderBox;
    widget.onChosen(
      widget.reaction,
      MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    onEnter: (_) => _hover(on: true),
    onExit: (_) => _hover(on: false),
    child: ChromeInk(
      color: ChromeThemeScope.paletteOf(context).onSurface.withAlpha(0x14),
      borderRadius: BorderRadius.circular(
        QuickReactionController.size.height / 2,
      ),
      onTap: _choose,
      child: Center(
        child: AnimatedScale(
          scale: _hovered ? _hoverScale : 1,
          duration: ChromeMotionScope.of(context).speed.scale(_hoverTime),
          curve: Curves.easeInOutSine,
          child: ReactionPicture(
            key: _picture,
            reaction: widget.reaction,
            set: widget.set,
            extent: QuickReactionController.picture,
          ),
        ),
      ),
    ),
  );
}
