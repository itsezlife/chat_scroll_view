import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/panel/attach_panel.dart';
import 'package:attach_sheet/src/panel/attach_send_controller.dart';
import 'package:attach_sheet/src/panel/attach_timer_menu.dart';
import 'package:attach_sheet/src/policy/attach_timer_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The control that says how long [item] stays after it is opened: a ring
/// with a one while it is kept, a disc with the one or the seconds once it is
/// not. A tap opens [AttachTimerMenu]; a choice is told in words over the
/// control, and selects an item that was not selected.
class AttachTimerButton extends StatefulWidget {
  /// The control of [item] in the selection of [controller].
  const AttachTimerButton({
    required this.controller,
    required this.item,
    this.isShown = true,
    super.key,
  });

  /// The panel's state.
  final AttachSendController controller;

  /// The photo or the video.
  final AttachItem item;

  /// Whether it is there: it gives way while the keyboard is up.
  final bool isShown;

  /// Whether [item] can have a timer: a photo or a video, where the chat takes
  /// timers and the platform has the control here.
  static bool serves(AttachSendController controller, AttachItem item) =>
      controller.policy.panel.timer != null &&
      controller.selection.limits.timerAllowed &&
      switch (item.kind) {
        AttachKind.photo || AttachKind.video => true,
        AttachKind.animation || AttachKind.audio || AttachKind.file => false,
      };

  @override
  State<AttachTimerButton> createState() => _AttachTimerButtonState();
}

class _AttachTimerButtonState extends State<AttachTimerButton>
    with SingleTickerProviderStateMixin {
  final LayerLink _$link = LayerLink();
  final OverlayPortalController _$hint = OverlayPortalController();
  late final AnimationController _$hintShown;
  Timer? _hold;
  String _words = '';
  bool _menuOpen = false;

  AttachSelection get _selection => widget.controller.selection;
  AttachTimerStyle get _style =>
      widget.controller.policy.panel.timer ?? const AttachTimerStyle();

  AttachTimer? get _timer {
    for (final item in _selection.items) {
      if (item.id == widget.item.id) return item.timer;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _$hintShown = AnimationController(vsync: this);
  }

  @override
  void didUpdateWidget(AttachTimerButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Words about another item, or over a control that goes, go at once.
    if (oldWidget.item.id != widget.item.id || !widget.isShown) _hideHint();
  }

  @override
  void dispose() {
    _hold?.cancel();
    _$hintShown.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_menuOpen) return;
    _menuOpen = true;
    _hideHint();
    final item = widget.item;
    final box = context.findRenderObject()! as RenderBox;
    try {
      await AttachMenu.show(
        context,
        anchor: box.localToGlobal(Offset.zero) & box.size,
        look: AttachTimerMenu.lookOf(context),
        heading: AttachTimerMenu.aboutOf(
          ChromeStringsScope.attachOf(context).timer,
          _style,
        ),
        entries: AttachTimerMenu.entriesOf(
          context,
          timers: widget.controller.host.timers,
          current: _timer,
          onChosen: (timer) => _choose(item, timer),
        ),
      );
    } finally {
      _menuOpen = false;
    }
  }

  void _choose(AttachItem item, AttachTimer? timer) {
    if (!mounted) return;
    if (!_selection.contains(item.id)) {
      if (_selection.toggle(item) case AttachToggle$Refused(:final reason)) {
        return widget.controller.refused(item, reason);
      }
    }
    AttachTimerMenu.set(_selection, item, timer);
    if (item.id != widget.item.id) return;
    _tell(
      AttachTimerMenu.toldOf(
        ChromeStringsScope.attachOf(context).timer,
        item.kind,
        timer,
      ),
    );
  }

  void _tell(String words) {
    setState(() => _words = words);
    _$hint.show();
    final reveal = _style.reveal.withSpeed(ChromeMotionScope.of(context).speed);
    unawaited(_$hintShown.animateTo(1, duration: reveal.duration));
    _hold?.cancel();
    _hold = Timer(_style.hintHold, _hideHint);
  }

  void _hideHint() {
    _hold?.cancel();
    _hold = null;
    if (!_$hint.isShowing) return;
    final reveal = _style.reveal.withSpeed(ChromeMotionScope.of(context).speed);
    unawaited(
      _$hintShown
          .animateTo(0, duration: reveal.duration)
          .orCancel
          .then((_) => _$hint.hide(), onError: (Object _) {}),
    );
  }

  Widget _hintOf(BuildContext context) {
    final metrics = _style.hintMetrics;
    return Positioned(
      top: 0,
      left: 0,
      child: CompositedTransformFollower(
        link: _$link,
        targetAnchor: AlignmentDirectional.topEnd.resolve(
          Directionality.of(context),
        ),
        followerAnchor: AlignmentDirectional.bottomEnd.resolve(
          Directionality.of(context),
        ),
        offset: Offset(0, -_style.hintGap),
        child: FadeTransition(
          opacity: _$hintShown,
          child: ChromeTooltip(
            key: const ValueKey('attach-timer-hint'),
            text: _words,
            metrics: metrics,
            liveRegion: true,
            arrow: ChromeTooltipArrow(fromEnd: _style.extent / 2),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = _style;
    final palette = ChromeThemeScope.paletteOf(context);
    final strings = ChromeStringsScope.attachOf(context);
    final speed = ChromeMotionScope.of(context).speed;
    final reveal = style.reveal.withSpeed(speed);
    return OverlayPortal(
      controller: _$hint,
      overlayChildBuilder: _hintOf,
      child: CompositedTransformTarget(
        link: _$link,
        child: ListenableBuilder(
          listenable: ListenableBridge(_selection.changes),
          builder: (context, _) {
            final timer = _timer;
            return TweenAnimationBuilder<double>(
              tween: Tween(end: widget.isShown ? 1 : 0),
              duration: reveal.duration,
              curve: reveal.curve,
              builder: (context, shown, button) => shown == 0
                  ? const SizedBox.shrink()
                  : IgnorePointer(
                      ignoring: !widget.isShown,
                      child: Align(
                        widthFactor: shown,
                        heightFactor: 1,
                        child: Opacity(opacity: shown, child: button),
                      ),
                    ),
              child: Semantics(
                button: true,
                label: strings.setTimer,
                value: AttachTimerMenu.labelOf(strings.timer, timer),
                child: ChromeInk(
                  key: const ValueKey('attach-timer'),
                  color: ChromeButtonInks.pressOf(palette),
                  hoverColor: ChromeButtonInks.hoverOf(palette),
                  circleRadius: 18,
                  onTap: () => unawaited(_open()),
                  child: SizedBox.square(
                    dimension: style.extent,
                    child: Center(
                      child: _Mark(timer: timer, style: style),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// The ring with a one, or the disc with the one or the seconds; each fades
// into the other.
class _Mark extends StatelessWidget {
  const _Mark({required this.timer, required this.style});

  final AttachTimer? timer;
  final AttachTimerStyle style;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final change = style.change.withSpeed(ChromeMotionScope.of(context).speed);
    return AnimatedSwitcher(
      duration: change.duration,
      switchInCurve: change.curve,
      switchOutCurve: change.curve.flipped,
      child: switch (timer) {
        null => ChromeIcon(
          ChromeIconId.viewOnce,
          key: const ValueKey('attach-timer-off'),
          size: style.markSize + 3,
          color: palette.iconIdle,
        ),
        final timer => Container(
          key: ValueKey(timer),
          width: style.markSize,
          height: style.markSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: palette.accent,
            shape: BoxShape.circle,
          ),
          child: Text(
            '${timer.after?.inSeconds ?? 1}',
            textScaler: TextScaler.noScaling,
            style: ChromeTypography.of(context).copyWith(
              fontSize: style.fontSize,
              height: 1,
              fontWeight: FontWeight.w700,
              color: palette.onAccent,
            ),
          ),
        ),
      },
    );
  }
}
