import 'dart:math' as math;

import 'package:chat_ui/src/sound_picker/skin/sound_picker_colors.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_frames.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_specs.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// A row that is pulled aside from an action under its end.
///
/// Which row is open is [open], shared by the rows of a list, so that one is
/// at a time.
class SoundPickerSwipe extends StatefulWidget {
  /// [child] over the action named [label], which calls [onAction].
  const SoundPickerSwipe({
    required this.id,
    required this.open,
    required this.spec,
    required this.colors,
    required this.label,
    required this.onAction,
    required this.child,
    super.key,
  });

  /// Key of the action's pill.
  static const ValueKey<String> pillKey = ValueKey('sound-picker-swipe-pill');

  /// The row, among those of [open].
  final Object id;

  /// The row that is open now.
  final ValueNotifier<Object?> open;

  /// Its sizes and motion.
  final SoundPickerSwipeSpec spec;

  /// Its colours.
  final SoundPickerColors colors;

  /// The action's word.
  final String label;

  /// Runs the action.
  final VoidCallback onAction;

  /// The row.
  final Widget child;

  @override
  State<SoundPickerSwipe> createState() => _SoundPickerSwipeState();
}

class _SoundPickerSwipeState extends State<SoundPickerSwipe>
    with SingleTickerProviderStateMixin {
  // How far the row is pulled towards its start.
  late final AnimationController _pulled = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  // Where the row stood as the finger came down.
  double _from = 0;

  SoundPickerSwipeSpec get _spec => widget.spec;
  bool get _isOpen => widget.open.value == widget.id;

  @override
  void initState() {
    super.initState();
    widget.open.addListener(_onOpen);
  }

  @override
  void didUpdateWidget(SoundPickerSwipe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.open, widget.open)) return;
    oldWidget.open.removeListener(_onOpen);
    widget.open.addListener(_onOpen);
  }

  @override
  void dispose() {
    widget.open.removeListener(_onOpen);
    _pulled.dispose();
    super.dispose();
  }

  void _onOpen() {
    if (!_isOpen && _pulled.value > 0) _settle(0);
    setState(() {});
  }

  void _settle(double to) {
    final speed = ChromeMotionScope.of(context).speed;
    if (speed.isInstant) {
      _pulled.value = to;
      return;
    }
    _pulled
        .animateWith(
          SpringSimulation(
            SpringDescription.withDurationAndBounce(
              duration: speed.scale(_spec.settle),
            ),
            _pulled.value,
            to,
            0,
            snapToEnd: true,
          ),
        )
        .ignore();
  }

  void _start() {
    _pulled.stop();
    _from = _pulled.value;
    // Another row closes as this one is taken.
    if (!_isOpen) widget.open.value = null;
  }

  void _move(double by) =>
      _pulled.value = math.max(0, _pulled.value + by * _towards);

  // 1 where the row is pulled to the right, -1 to the left.
  double get _towards =>
      Directionality.of(context) == TextDirection.rtl ? 1 : -1;

  void _end(double velocity, double place) {
    final speed = velocity * _towards;
    final pulled = _pulled.value;
    final opens = speed.abs() < _spec.flingFrom
        ? (_from == 0 && pulled > 0) || pulled > place
        : speed > 0;
    final full = _spec.fullAfter;
    final isFull = opens && full != null && pulled - place > full;
    widget.open.value = opens && !isFull ? widget.id : null;
    _settle(opens && !isFull ? place : 0);
    if (isFull) widget.onAction();
  }

  void _close() => widget.open.value = null;

  @override
  Widget build(BuildContext context) {
    final style = ChromeTypography.of(
      context,
    ).copyWith(fontSize: _spec.textSize, color: widget.colors.onDanger);
    final words = TextPainter(
      text: TextSpan(text: widget.label, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final pill = math.max(
      _spec.pill.width,
      (words.width + _spec.textInset * 2).ceilToDouble(),
    );
    words.dispose();
    final place = pill + _spec.edge * 2;
    return GestureDetector(
      excludeFromSemantics: true,
      onHorizontalDragStart: (_) => _start(),
      onHorizontalDragUpdate: (details) => _move(details.delta.dx),
      onHorizontalDragEnd: (details) =>
          _end(details.velocity.pixelsPerSecond.dx, place),
      onHorizontalDragCancel: () => _settle(_isOpen ? place : 0),
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _pulled,
          builder: (context, row) => Stack(
            children: [
              if (_pulled.value > 0)
                Positioned.fill(child: _action(pill, style)),
              Transform.translate(
                offset: Offset(_pulled.value * _towards, 0),
                child: row,
              ),
            ],
          ),
          child: GestureDetector(
            behavior: _isOpen
                ? HitTestBehavior.opaque
                : HitTestBehavior.deferToChild,
            excludeFromSemantics: true,
            onTap: _isOpen ? _close : null,
            child: IgnorePointer(ignoring: _isOpen, child: widget.child),
          ),
        ),
      ),
    );
  }

  Widget _action(double pill, TextStyle style) {
    final frame = SoundRevealFrame.at(
      _pulled.value,
      pill: pill,
      edge: _spec.edge,
    );
    return ExcludeSemantics(
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Padding(
          padding: EdgeInsetsDirectional.only(end: _spec.edge),
          child: Opacity(
            opacity: frame.opacity,
            child: Transform.scale(
              scale: frame.scale,
              child: ChromeInk(
                key: SoundPickerSwipe.pillKey,
                color: widget.colors.onDanger.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(_spec.pill.height / 2),
                onTap: () {
                  _close();
                  widget.onAction();
                },
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.colors.danger,
                    borderRadius: BorderRadius.circular(_spec.pill.height / 2),
                  ),
                  child: SizedBox(
                    width: frame.width,
                    height: _spec.pill.height,
                    child: Center(
                      child: Text(widget.label, maxLines: 1, style: style),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
