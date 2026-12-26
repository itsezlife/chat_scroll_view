import 'package:chat_ui/src/record/skin/chat_record_round_skin.dart';
import 'package:chat_ui/src/record/skin/record_round_style.dart';
import 'package:chat_ui/src/record/skin/record_trim_line.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// Builds the picture of the recorded video at [time], in the [index]th place
/// of the trim line.
typedef ChatRecordTrimFrameBuilder =
    Widget Function(BuildContext context, Duration time, int index);

/// The composer's panel while a recorded round video waits to be sent: a
/// button that throws it away and the trim line. The picture itself stays over
/// the chat (`ChatRecordRound`), and the composer's own button sends.
///
/// The host shows it while the control's panel is the preview and
/// `skin.take` is not null.
class ChatRecordRoundPreview extends StatefulWidget {
  /// The row of [skin]'s take.
  const ChatRecordRoundPreview({
    required this.skin,
    this.canTrim = true,
    this.frameBuilder,
    this.deleteBuilder,
    this.trimBuilder,
    super.key,
  });

  /// What is drawn.
  final ChatRecordRoundSkin skin;

  /// Whether the take can be cut: where the session cuts no round video the
  /// line has no handles.
  final bool canTrim;

  /// The pictures of the video along the line; null for a plain colour.
  final ChatRecordTrimFrameBuilder? frameBuilder;

  /// The button that throws the take away, which calls `skin.discard`; null
  /// for the stock one.
  final WidgetBuilder? deleteBuilder;

  /// The trim line; null for a [ChatRecordTrimStrip].
  final WidgetBuilder? trimBuilder;

  @override
  State<ChatRecordRoundPreview> createState() => _ChatRecordRoundPreviewState();
}

class _ChatRecordRoundPreviewState extends State<ChatRecordRoundPreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(vsync: this);
  Animation<double> _shown = kAlwaysCompleteAnimation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_enter.isAnimating || _enter.isCompleted) return;
    final spec = widget.skin.spec.trim;
    // A take kept from before has no control to wait for.
    final delay = widget.skin.wasRecorded ? spec.enterDelay : Duration.zero;
    final whole = delay + spec.enter.duration;
    final speed = ChromeMotionScope.of(context).speed;
    if (speed.isInstant || whole <= Duration.zero) {
      _enter.value = 1;
      return;
    }
    _enter.duration = speed.scale(whole);
    _shown = _enter.drive(
      CurveTween(
        curve: Interval(
          delay.inMicroseconds / whole.inMicroseconds,
          1,
          curve: spec.enter.curve,
        ),
      ),
    );
    _enter.forward();
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.skin.record,
    builder: (context, _) {
      final skin = widget.skin;
      final take = skin.take;
      final spec = skin.spec.trim;
      if (take == null) return SizedBox(height: spec.buttonSize);
      return SizedBox(
        height: spec.buttonSize,
        child: Stack(
          children: [
            PositionedDirectional(
              start: 0,
              top: 0,
              width: spec.buttonSize,
              height: spec.buttonSize,
              child: widget.deleteBuilder?.call(context) ?? _delete(context),
            ),
            PositionedDirectional(
              start: spec.start,
              end: spec.end,
              top: (spec.buttonSize - spec.height) / 2,
              height: spec.height,
              child: FadeTransition(
                opacity: _shown,
                child:
                    widget.trimBuilder?.call(context) ??
                    ChatRecordTrimStrip(
                      take: take,
                      spec: spec,
                      onTrim: widget.canTrim ? skin.record.trim : null,
                      frameBuilder: widget.frameBuilder,
                    ),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _delete(BuildContext context) {
    final spec = widget.skin.spec.trim;
    final color = ChromeThemeScope.recordOf(context).bin;
    return Semantics(
      container: true,
      button: true,
      label: ChromeStringsScope.recordOf(context).delete,
      child: ChromeInk(
        color: color.withValues(alpha: 0.12),
        circleRadius: spec.buttonSize / 2,
        onTap: widget.skin.discard,
        child: Center(
          child: ChromeIcon(spec.deleteIcon, size: spec.iconSize, color: color),
        ),
      ),
    );
  }
}

/// The trim line of a recorded video: its pictures from the first to the last,
/// the cut parts shaded, and a handle at each end of the kept part.
///
/// A handle moves with the finger and [onTrim] hears of it once it is let go.
/// Until [take] has the new part the line shows the old one.
class ChatRecordTrimStrip extends StatefulWidget {
  /// The line of [take].
  const ChatRecordTrimStrip({
    required this.take,
    required this.onTrim,
    this.spec = const RecordTrimSpec(),
    this.frameBuilder,
    super.key,
  });

  /// What is cut.
  final RecordedTake take;

  /// Hears which part is kept, null for all of it. Null where nothing can be
  /// cut: the line has no handles then.
  final ValueChanged<RecordTrim?>? onTrim;

  /// The look.
  final RecordTrimSpec spec;

  /// The pictures along the line; null for a plain colour.
  final ChatRecordTrimFrameBuilder? frameBuilder;

  @override
  State<ChatRecordTrimStrip> createState() => _ChatRecordTrimStripState();
}

class _ChatRecordTrimStripState extends State<ChatRecordTrimStrip> {
  final OverlayPortalController _time = OverlayPortalController();
  final LayerLink _link = LayerLink();

  int? _pointer;
  RecordTrimHandle? _held;
  double _heldBy = 0;
  RecordTrim? _dragged;
  double _width = 0;

  RecordTrimSpec get _spec => widget.spec;

  RecordTrimLine get _line => RecordTrimLine(
    width: _width,
    duration: widget.take.duration,
    spec: _spec,
    trim: _held == null ? widget.take.trim : _dragged,
  );

  bool get _canTrim => widget.onTrim != null && _line.canTrim;

  void _down(PointerDownEvent event) {
    if (_pointer != null || !_canTrim) return;
    final line = _line;
    final x = event.localPosition.dx;
    final handle = line.handleAt(x);
    if (handle == null) return;
    setState(() {
      _pointer = event.pointer;
      _dragged = widget.take.trim;
      _held = handle;
      _heldBy = x - line.placeOf(handle);
    });
    _time.show();
  }

  void _move(PointerMoveEvent event) {
    final handle = _held;
    if (event.pointer != _pointer || handle == null) return;
    final line = _line;
    setState(
      () => _dragged = line.moved(
        handle,
        line.timeAt(event.localPosition.dx - _heldBy),
      ),
    );
  }

  void _up(PointerEvent event) {
    if (event.pointer != _pointer) return;
    final kept = _dragged;
    setState(() {
      _pointer = null;
      _held = null;
    });
    _time.hide();
    if (event is PointerUpEvent && kept != widget.take.trim) {
      widget.onTrim?.call(kept);
    }
  }

  /// What is kept with [handle] a step on, or back.
  RecordTrim? _kept(RecordTrimHandle handle, int way) {
    final line = _line;
    final now = handle == RecordTrimHandle.start ? line.start : line.end;
    return line.moved(handle, now + _spec.shortest * way);
  }

  Duration _stepped(RecordTrimHandle handle, int way) {
    final kept = _kept(handle, way);
    return switch (handle) {
      RecordTrimHandle.start => kept?.start ?? Duration.zero,
      RecordTrimHandle.end => kept?.end ?? widget.take.duration,
    };
  }

  void _step(RecordTrimHandle handle, int way) {
    final kept = _kept(handle, way);
    if (kept != widget.take.trim) widget.onTrim?.call(kept);
  }

  static String _clock(Duration time) {
    final seconds = time.inSeconds;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _width = constraints.maxWidth;
      final tokens = ChromeThemeScope.recordOf(context).round;
      final line = _line;
      return OverlayPortal(
        controller: _time,
        overlayChildBuilder: _timeBox,
        child: CompositedTransformTarget(
          link: _link,
          child: RawGestureDetector(
            // A page that swipes leaves the handles alone.
            gestures: {
              if (_canTrim)
                EagerGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      EagerGestureRecognizer
                    >(EagerGestureRecognizer.new, (_) {}),
            },
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _down,
              onPointerMove: _move,
              onPointerUp: _up,
              onPointerCancel: _up,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(_spec.radius),
                      child: CustomPaint(
                        foregroundPainter: _TrimPainter(
                          start: line.placeOf(RecordTrimHandle.start),
                          end: line.placeOf(RecordTrimHandle.end),
                          hasHandles: _canTrim,
                          spec: _spec,
                          tokens: tokens,
                        ),
                        child: ColoredBox(
                          color: tokens.trimStand,
                          child: _frames(context),
                        ),
                      ),
                    ),
                  ),
                  if (_canTrim)
                    for (final handle in RecordTrimHandle.values)
                      _spoken(context, handle, line),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget? _frames(BuildContext context) {
    final builder = widget.frameBuilder;
    if (builder == null || _width <= 0 || _spec.frameWidth <= 0) return null;
    final count = (_width / _spec.frameWidth).ceil();
    return OverflowBox(
      alignment: Alignment.centerLeft,
      minWidth: count * _spec.frameWidth,
      maxWidth: count * _spec.frameWidth,
      child: Row(
        textDirection: TextDirection.ltr,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < count; i++)
            SizedBox(
              width: _spec.frameWidth,
              child: builder(context, widget.take.duration * (i / count), i),
            ),
        ],
      ),
    );
  }

  Widget _spoken(
    BuildContext context,
    RecordTrimHandle handle,
    RecordTrimLine line,
  ) {
    final strings = ChromeStringsScope.recordOf(context);
    final isStart = handle == RecordTrimHandle.start;
    return Positioned(
      left: line.placeOf(handle) - _spec.grab / 2,
      top: 0,
      bottom: 0,
      width: _spec.grab,
      child: Semantics(
        container: true,
        slider: true,
        label: isStart ? strings.trimStart : strings.trimEnd,
        value: _clock(isStart ? line.start : line.end),
        increasedValue: _clock(_stepped(handle, 1)),
        decreasedValue: _clock(_stepped(handle, -1)),
        onIncrease: () => _step(handle, 1),
        onDecrease: () => _step(handle, -1),
        child: const SizedBox.expand(),
      ),
    );
  }

  Widget _timeBox(BuildContext context) {
    final handle = _held;
    if (handle == null) return const SizedBox.shrink();
    final line = _line;
    final outside = handle == RecordTrimHandle.start ? -1 : 1;
    return Positioned(
      left: 0,
      top: 0,
      child: CompositedTransformFollower(
        link: _link,
        showWhenUnlinked: false,
        offset: Offset(
          line.placeOf(handle) + outside * _spec.handleShift,
          -(_spec.start - _spec.buttonSize) / 2,
        ),
        followerAnchor: Alignment.bottomCenter,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: ChromeMotionScope.of(context).speed.scale(_spec.timeFade),
          builder: (context, shown, child) => Transform.scale(
            scale: shown,
            alignment: Alignment.bottomCenter,
            child: Opacity(opacity: (shown * 2).clamp(0, 1), child: child),
          ),
          child: ChromeTooltip(
            text: _clock(
              handle == RecordTrimHandle.start ? line.start : line.end,
            ),
            metrics: _spec.time,
          ),
        ),
      ),
    );
  }
}

final class _TrimPainter extends CustomPainter {
  const _TrimPainter({
    required this.start,
    required this.end,
    required this.hasHandles,
    required this.spec,
    required this.tokens,
  });

  final double start;
  final double end;
  final bool hasHandles;
  final RecordTrimSpec spec;
  final RecordRoundTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    if (!hasHandles) return;
    final veil = Paint()..color = tokens.trimVeil;
    canvas
      ..drawRect(Rect.fromLTRB(0, 0, start, size.height), veil)
      ..drawRect(Rect.fromLTRB(end, 0, size.width, size.height), veil);
    final handle = Paint()
      ..color = tokens.trimHandle
      ..strokeWidth = spec.handleWidth
      ..strokeCap = StrokeCap.round;
    for (final x in [start - spec.handleShift, end + spec.handleShift]) {
      canvas.drawLine(
        Offset(x, spec.handleInset),
        Offset(x, size.height - spec.handleInset),
        handle,
      );
    }
  }

  @override
  bool shouldRepaint(_TrimPainter oldDelegate) =>
      oldDelegate.start != start ||
      oldDelegate.end != end ||
      oldDelegate.hasHandles != hasHandles ||
      oldDelegate.spec != spec ||
      oldDelegate.tokens != tokens;
}
