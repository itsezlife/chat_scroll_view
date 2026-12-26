import 'dart:math' as math;

import 'package:chat_ui/src/record/skin/chat_record_button.dart';
import 'package:chat_ui/src/record/skin/chat_record_skin.dart';
import 'package:chat_ui/src/record/skin/record_round_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show RecordKind;

/// The hint over the record button after a tap: what holding it records, and
/// what a tap switches to. It points at [child], stays a while and goes at
/// any touch.
///
/// `ChatRecordButton` has one inside; a host with a button of its own puts it
/// around that. The words are `RecordStrings`, the box is a [ChromeTooltip]
/// with the measures of [RecordHintSpec].
class ChatRecordKindHint extends StatefulWidget {
  /// The hint of [skin] over [child].
  const ChatRecordKindHint({
    required this.skin,
    required this.child,
    this.builder,
    super.key,
  });

  /// When it shows, and its look.
  final ChatRecordSkin skin;

  /// The record button.
  final Widget child;

  /// The hint itself, placed and moved as the stock one is; null for the
  /// stock box.
  final ChatRecordPartBuilder? builder;

  @override
  State<ChatRecordKindHint> createState() => _ChatRecordKindHintState();
}

class _ChatRecordKindHintState extends State<ChatRecordKindHint>
    with SingleTickerProviderStateMixin {
  final OverlayPortalController _portal = OverlayPortalController();
  late final AnimationController _shown;
  bool _listens = false;

  ChatRecordSkin get _skin => widget.skin;
  RecordHintSpec get _spec => _skin.style.hint;

  @override
  void initState() {
    super.initState();
    _shown = AnimationController(vsync: this)..addStatusListener(_onStatus);
    _skin.kindHint.addListener(_onHint);
  }

  @override
  void didUpdateWidget(ChatRecordKindHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.skin, widget.skin)) return;
    oldWidget.skin.kindHint.removeListener(_onHint);
    _skin.kindHint.addListener(_onHint);
  }

  @override
  void dispose() {
    _skin.kindHint.removeListener(_onHint);
    _hearTouches(on: false);
    _shown.dispose();
    super.dispose();
  }

  void _hearTouches({required bool on}) {
    if (on == _listens) return;
    _listens = on;
    final router = GestureBinding.instance.pointerRouter;
    on ? router.addGlobalRoute(_onTouch) : router.removeGlobalRoute(_onTouch);
  }

  void _onTouch(PointerEvent event) {
    if (event is PointerDownEvent) _skin.hideHint();
  }

  void _onHint() {
    final isShown = _skin.kindHint.value != null;
    _hearTouches(on: isShown);
    _shown.duration = ChromeMotionScope.of(
      context,
    ).speed.scale(_spec.enter.duration);
    if (isShown) {
      _portal.show();
      _shown.forward();
    } else {
      _shown.reverse();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) _portal.hide();
  }

  Rect? _button() {
    final button = context.findRenderObject();
    final page = Overlay.of(context).context.findRenderObject();
    if (button is! RenderBox || page is! RenderBox || !button.hasSize) {
      return null;
    }
    return button.localToGlobal(Offset.zero, ancestor: page) & button.size;
  }

  Widget _overlay(BuildContext context) {
    final button = _button();
    if (button == null) return const SizedBox.shrink();
    final spec = _spec;
    final direction = Directionality.of(context);
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final room = switch (direction) {
            TextDirection.ltr => constraints.maxWidth - button.center.dx,
            TextDirection.rtl => button.center.dx,
          };
          // The box goes on past the button as far as the screen lets it, and
          // no further than reads as pointing at it.
          final past = math.min(room - spec.side, _mostPast);
          return Padding(
            padding: EdgeInsetsDirectional.only(
              start: spec.side,
              end: math.max(0, room - past),
              bottom: math.max(
                0,
                constraints.maxHeight - button.top + spec.gap,
              ),
            ),
            child: Align(
              alignment: AlignmentDirectional.bottomEnd,
              child: AnimatedBuilder(
                animation: _shown,
                builder: (context, child) => _moved(past, direction, child!),
                child:
                    widget.builder?.call(context, _skin) ??
                    ListenableBuilder(
                      listenable: _skin.record,
                      builder: (context, _) => ChromeTooltip(
                        text: _words(context),
                        metrics: spec.box,
                        liveRegion: true,
                        arrow: spec.arrow.isEmpty
                            ? null
                            : ChromeTooltipArrow(
                                fromEnd: past,
                                width: spec.arrow.width,
                                height: spec.arrow.height,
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

  static const double _mostPast = 40;

  Widget _moved(double past, TextDirection direction, Widget child) {
    // It goes as quickly as it came: the curve starts anew on the way out.
    final curve = _shown.status == AnimationStatus.reverse
        ? _spec.enter.curve.flipped
        : _spec.enter.curve;
    final t = curve.transform(_shown.value);
    final scale = _spec.enterScale + (1 - _spec.enterScale) * t;
    return IgnorePointer(
      child: Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.scale(
          scale: scale,
          alignment: switch (direction) {
            TextDirection.ltr => Alignment.bottomRight,
            TextDirection.rtl => Alignment.bottomLeft,
          },
          origin: Offset(direction == TextDirection.ltr ? -past : past, 0),
          child: child,
        ),
      ),
    );
  }

  String _words(BuildContext context) {
    final strings = ChromeStringsScope.recordOf(context);
    final state = _skin.record.value;
    return switch ((state.kind, state.canSwitchKind)) {
      (RecordKind.voice, true) => strings.holdForVoice,
      (RecordKind.voice, false) => strings.holdForVoiceOnly,
      (RecordKind.round, true) => strings.holdForRound,
      (RecordKind.round, false) => strings.holdForRoundOnly,
    };
  }

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _portal,
    overlayChildBuilder: _overlay,
    child: widget.child,
  );
}
