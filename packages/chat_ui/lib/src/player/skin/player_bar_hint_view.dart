import 'dart:async';
import 'dart:math' as math;

import 'package:chat_ui/src/player/player_bar_notice.dart';
import 'package:chat_ui/src/player/player_controls.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Shows under [child], the speed button, that a hold on it leads to more
/// speeds, when the player tells
/// `PlayerBarNotice.holdForSpeeds`. The hint goes by
/// itself, and at any touch.
class PlayerBarHint extends StatefulWidget {
  /// A hint of [player] under [child].
  const PlayerBarHint({
    required this.player,
    required this.spec,
    required this.child,
    this.builder,
    super.key,
  });

  /// Tells when it is due.
  final PlayerControls player;

  /// How it looks and moves.
  final PlayerBarHintSpec spec;

  /// The host's own hint, null for the stock one.
  final Widget Function(BuildContext context, Widget stock)? builder;

  /// The button.
  final Widget child;

  @override
  State<PlayerBarHint> createState() => _PlayerBarHintState();
}

class _PlayerBarHintState extends State<PlayerBarHint>
    with SingleTickerProviderStateMixin {
  final OverlayPortalController _portal = OverlayPortalController();
  late final AnimationController _shown;
  Timer? _stay;

  PlayerBarHintSpec get _spec => widget.spec;

  @override
  void initState() {
    super.initState();
    _shown = AnimationController(vsync: this)..addStatusListener(_onStatus);
    widget.player.addNoticeListener(_onNotice);
  }

  @override
  void didUpdateWidget(PlayerBarHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.player == widget.player) return;
    oldWidget.player.removeNoticeListener(_onNotice);
    widget.player.addNoticeListener(_onNotice);
  }

  @override
  void dispose() {
    widget.player.removeNoticeListener(_onNotice);
    if (_stay != null) {
      _stay!.cancel();
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    }
    _shown.dispose();
    super.dispose();
  }

  void _onNotice(PlayerBarNotice notice) {
    if (notice is! PlayerBarNotice$HoldForSpeeds || _stay != null) return;
    final speed = ChromeMotionScope.of(context).speed;
    _shown.duration = speed.scale(_spec.enter.duration);
    _portal.show();
    _shown.forward();
    _stay = Timer(_spec.stays, _leave);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
  }

  void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent) _leave();
  }

  void _leave() {
    if (_stay == null) return;
    _stay!.cancel();
    _stay = null;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    _shown.reverse();
  }

  void _onStatus(AnimationStatus status) {
    if (status.isDismissed) _portal.hide();
  }

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _portal,
    overlayChildBuilder: _overlay,
    child: widget.child,
  );

  Widget _overlay(BuildContext overlay) {
    final button = context.findRenderObject();
    final page = Overlay.of(context).context.findRenderObject();
    if (button is! RenderBox || page is! RenderBox || !button.hasSize) {
      return const SizedBox.shrink();
    }
    final rect =
        button.localToGlobal(Offset.zero, ancestor: page) & button.size;
    final spec = _spec;
    final arrow = spec.arrow;
    final direction = Directionality.of(context);
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final room = switch (direction) {
            TextDirection.ltr => constraints.maxWidth - rect.center.dx,
            TextDirection.rtl => rect.center.dx,
          };
          // Past the button as far as the screen lets the box go.
          final past = math.max<double>(0, room - spec.side);
          return Padding(
            padding: EdgeInsetsDirectional.only(
              start: spec.side,
              end: room - past,
              top: math.max(0, rect.bottom + spec.gap),
            ),
            child: Align(
              alignment: AlignmentDirectional.topEnd,
              child: IgnorePointer(
                child: FadeTransition(
                  opacity: CurvedAnimation(
                    parent: _shown,
                    curve: spec.enter.curve,
                  ),
                  child: ChromeTextRoot(
                    child: _content(
                      context,
                      ChromeTooltipArrow(
                        fromEnd: past,
                        width: arrow.width,
                        height: arrow.height,
                        tip: arrow.tip,
                        pointsUp: arrow.pointsUp,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _content(BuildContext context, ChromeTooltipArrow arrow) {
    final stock = ChromeTooltip(
      text: const PlayerBarNotice.holdForSpeeds().say(
        ChromeStringsScope.playerOf(context),
      ),
      metrics: _spec.box,
      liveRegion: true,
      arrow: arrow,
    );
    return widget.builder?.call(context, stock) ?? stock;
  }
}
