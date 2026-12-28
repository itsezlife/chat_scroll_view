import 'dart:math' as math;

import 'package:chat_ui/src/record/skin/chat_record_skin.dart';
import 'package:chat_ui/src/record/skin/chat_record_strip_wave.dart';
import 'package:chat_ui/src/record/skin/record_preview_frames.dart';
import 'package:chat_ui/src/record/skin/record_preview_style.dart';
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

/// The trim line of a recorded take, with a handle at each end of the kept
/// part: the pictures of a round video, or with a [wave] the waveform of a
/// voice message, which it plays too.
///
/// A handle moves with the finger and [onTrim] hears of it once it is let go.
/// Until [take] has the new part the line shows the old one.
class ChatRecordTrimStrip extends StatefulWidget {
  /// The line of [take].
  const ChatRecordTrimStrip({
    required this.take,
    required this.onTrim,
    this.onTrimming,
    this.rules = RecordTrimRules.android,
    this.spec = const RecordTrimSpec(),
    this.frameBuilder,
    this.wave,
    this.bubble,
    this.playback,
    this.onPlay,
    this.onPause,
    this.onSeek,
    this.replay,
    this.repaint,
    this.entryOf,
    this.crumbledOf,
    this.onLook,
    super.key,
  });

  /// What is cut.
  final RecordedTake take;

  /// Hears which part is kept, null for all of it. Null where nothing can be
  /// cut: the line has no handles then.
  final ValueChanged<RecordTrim?>? onTrim;

  /// Hears what a handle held by a finger would keep as it moves, and null
  /// once it is let go.
  final ValueChanged<({RecordTrim? range})?>? onTrimming;

  /// How it may be cut; null where it may not.
  final RecordTrimRules? rules;

  /// The look.
  final RecordTrimSpec spec;

  /// The pictures along the line; null for a plain colour.
  final ChatRecordTrimFrameBuilder? frameBuilder;

  /// What the line of a voice message is made of; null for one of pictures.
  final RecordTrimWaveSpec? wave;

  /// The bubble with both ends of the kept part over a dragged handle; null
  /// for the time of the one that is dragged.
  final RecordTrimBubbleSpec? bubble;

  /// What is heard of the take; null where nothing can play it, and then no
  /// finger plays or seeks.
  final RecordPlayback? playback;

  /// Plays it.
  final VoidCallback? onPlay;

  /// Holds it.
  final VoidCallback? onPause;

  /// Moves the playhead; not settled while the finger is still on the line.
  final void Function(Duration position, {required bool settled})? onSeek;

  /// How long before the end it plays once the last handle is let go; null not
  /// to.
  final Duration? replay;

  /// See [ChatRecordStripWave.repaint].
  final Listenable? repaint;

  /// See [ChatRecordStripWave.entryOf].
  final RecordStripEntry? Function()? entryOf;

  /// See [ChatRecordStripWave.crumbledOf].
  final ValueGetter<double>? crumbledOf;

  /// See [ChatRecordStripWave.onLook].
  final ValueChanged<RecordStripLook? Function()?>? onLook;

  @override
  State<ChatRecordTrimStrip> createState() => _ChatRecordTrimStripState();
}

/// What a finger on the line does.
enum _Touch { none, trims, presses, seeks }

class _ChatRecordTrimStripState extends State<ChatRecordTrimStrip>
    with SingleTickerProviderStateMixin {
  final OverlayPortalController _over = OverlayPortalController();
  final LayerLink _link = LayerLink();
  late final AnimationController _bubble;

  _Touch _touch = _Touch.none;
  int? _pointer;
  RecordTrimHandle? _held;
  RecordTrimHandle _lastHeld = RecordTrimHandle.start;
  double _heldBy = 0;
  double _downAt = 0;
  bool _wasPlaying = false;
  RecordTrim? _dragged;
  double _width = 0;

  RecordTrimSpec get _spec => widget.spec;
  bool get _isPlaying => widget.playback?.isPlaying ?? false;

  RecordTrimLine get _line => RecordTrimLine(
    width: _width,
    duration: widget.take.duration,
    spec: _spec,
    rules: widget.onTrim == null ? null : widget.rules,
    trim: _held == null ? widget.take.trim : _dragged,
  );

  bool get _canTrim => _line.canTrim;

  @override
  void initState() {
    super.initState();
    _bubble = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.dismissed && _held == null) _over.hide();
      });
  }

  @override
  void dispose() {
    _bubble.dispose();
    super.dispose();
  }

  // --- The finger ------------------------------------------------------------

  void _down(PointerDownEvent event) {
    if (_pointer != null) return;
    final line = _line;
    final x = event.localPosition.dx;
    final handle = line.handleAt(x);
    final isOnTime = widget.wave != null && _chip().contains(x);
    if (handle != null && !isOnTime) {
      _wasPlaying = _isPlaying;
      if (_wasPlaying) widget.onPause?.call();
      ChromeCues.play(ChromeMoment.trimHandleGrabbed);
      setState(() {
        _touch = _Touch.trims;
        _pointer = event.pointer;
        _dragged = widget.take.trim;
        _held = handle;
        _lastHeld = handle;
        _heldBy = x - line.placeOf(handle);
      });
      _over.show();
      if (widget.bubble case final bubble?) {
        _bubble
          ..duration = ChromeMotionScope.of(
            context,
          ).speed.scale(bubble.enter.duration)
          ..forward();
      }
      return;
    }
    final wave = widget.wave;
    if (wave == null || widget.playback == null) return;
    if (!wave.isTapTarget && !isOnTime) return;
    setState(() {
      _touch = _Touch.presses;
      _pointer = event.pointer;
      _downAt = x;
      _wasPlaying = _isPlaying;
    });
  }

  /// The time, along the line, as far as a finger is concerned.
  _Span _chip() {
    final wave = widget.wave!;
    final line = _line;
    final frame = RecordStripFrame.at(
      track: Rect.fromLTWH(0, 0, line.width, _spec.height),
      line: line,
      wave: wave,
      textWidth: wave.fontSize * 2,
    );
    if (!frame.fitsChip) return const _Span(0, -1);
    final half = (frame.fitsTime ? frame.chip.width : wave.chipSmall) / 2;
    return _Span(frame.chip.center.dx - half, frame.chip.center.dx + half);
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    final line = _line;
    final x = event.localPosition.dx;
    switch (_touch) {
      case _Touch.trims:
        setState(() => _dragged = line.moved(_held!, line.timeAt(x - _heldBy)));
        widget.onTrimming?.call((range: _dragged));
      case _Touch.presses:
        if ((x - _downAt).abs() <= kTouchSlop / 2) return;
        if (_wasPlaying) widget.onPause?.call();
        setState(() => _touch = _Touch.seeks);
        _seek(x, settled: false);
      case _Touch.seeks:
        _seek(x, settled: false);
      case _Touch.none:
        break;
    }
  }

  void _seek(double x, {required bool settled}) {
    final line = _line;
    var to = line.timeAt(x);
    if (to < line.start) to = line.start;
    if (to > line.end) to = line.end;
    widget.onSeek?.call(to, settled: settled);
  }

  void _up(PointerEvent event) {
    if (event.pointer != _pointer) return;
    final touch = _touch;
    final kept = _dragged;
    final handle = _held;
    final isDone = event is PointerUpEvent;
    setState(() {
      _touch = _Touch.none;
      _pointer = null;
      _held = null;
    });
    switch (touch) {
      case _Touch.trims:
        widget.bubble == null ? _over.hide() : _bubble.reverse();
        if (isDone && kept != widget.take.trim) widget.onTrim?.call(kept);
        widget.onTrimming?.call(null);
        _afterTrim(isDone ? kept : widget.take.trim, handle!, isDone: isDone);
      case _Touch.presses:
        if (!isDone) return;
        _wasPlaying ? widget.onPause?.call() : widget.onPlay?.call();
      case _Touch.seeks:
        if (isDone) _seek(event.localPosition.dx, settled: true);
        if (_wasPlaying) widget.onPlay?.call();
      case _Touch.none:
        break;
    }
  }

  /// The part that is kept now is heard from its start, or from shortly before
  /// its end.
  void _afterTrim(
    RecordTrim? kept,
    RecordTrimHandle handle, {
    required bool isDone,
  }) {
    if (widget.playback == null) return;
    final start = kept?.start ?? Duration.zero;
    final end = kept?.end ?? widget.take.duration;
    if (widget.replay case final replay?
        when isDone && handle == RecordTrimHandle.end) {
      final from = end - replay;
      widget.onSeek?.call(from < start ? start : from, settled: true);
      widget.onPlay?.call();
      return;
    }
    widget.onSeek?.call(start, settled: true);
    if (_wasPlaying) widget.onPlay?.call();
  }

  // --- The screen reader -----------------------------------------------------

  /// What is kept with [handle] a step on, or back.
  RecordTrim? _kept(RecordTrimHandle handle, int way) {
    final line = _line;
    final now = handle == RecordTrimHandle.start ? line.start : line.end;
    return line.moved(handle, now + _spec.step * way);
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

  static String _clock(Duration time) => _seconds(time.inSeconds);

  static String _seconds(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

  // --- What is drawn ---------------------------------------------------------

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _width = constraints.maxWidth;
      final line = _line;
      return OverlayPortal(
        controller: _over,
        overlayChildBuilder: widget.bubble == null ? _timeBox : _rangeBox,
        child: CompositedTransformTarget(
          link: _link,
          child: RawGestureDetector(
            // A page that swipes leaves the line alone.
            gestures: {
              if (_canTrim || widget.playback != null)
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
                  Positioned.fill(child: _body(context, line)),
                  if (widget.wave != null && widget.playback != null)
                    _spokenPlay(context),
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

  Widget _body(BuildContext context, RecordTrimLine line) {
    if (widget.wave case final wave?) {
      return RepaintBoundary(
        child: ChatRecordStripWave(
          take: widget.take,
          line: line,
          wave: wave,
          playback: widget.playback,
          held: _held,
          isPressed: _touch == _Touch.presses,
          repaint: widget.repaint,
          entryOf: widget.entryOf,
          crumbledOf: widget.crumbledOf,
          onLook: widget.onLook,
        ),
      );
    }
    final tokens = ChromeThemeScope.recordOf(context).round;
    return ClipRRect(
      borderRadius: BorderRadius.circular(_spec.radius),
      child: CustomPaint(
        foregroundPainter: _TrimPainter(
          start: line.placeOf(RecordTrimHandle.start),
          end: line.placeOf(RecordTrimHandle.end),
          hasHandles: _canTrim,
          spec: _spec,
          tokens: tokens,
        ),
        child: ColoredBox(color: tokens.trimStand, child: _frames(context)),
      ),
    );
  }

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

  Widget _spokenPlay(BuildContext context) {
    final strings = ChromeStringsScope.recordOf(context);
    return Positioned.fill(
      child: Semantics(
        container: true,
        button: true,
        label: _isPlaying ? strings.pause : strings.play,
        value: _clock(widget.take.keptDuration),
        onTap: _isPlaying ? widget.onPause : widget.onPlay,
        child: const SizedBox.expand(),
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
      left: line.centreOf(handle) - _spec.grab / 2,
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

  Widget _rangeBox(BuildContext context) {
    final bubble = widget.bubble!;
    final line = _line;
    final box = this.context.findRenderObject();
    final page = Overlay.of(context).context.findRenderObject();
    final room = page is RenderBox && page.hasSize ? page.size.width : _width;
    final left = box is RenderBox && box.hasSize && page is RenderBox
        ? box.localToGlobal(Offset.zero, ancestor: page).dx
        : 0.0;
    final tokens = ChromeThemeScope.recordOf(context).preview;
    final ends =
        '${_clock(line.start)} - '
        '${_seconds((line.end.inMilliseconds / 1000).round())}';
    return Positioned(
      left: 0,
      top: 0,
      child: CompositedTransformFollower(
        link: _link,
        showWhenUnlinked: false,
        followerAnchor: Alignment.bottomLeft,
        offset: Offset(-left, -bubble.gap),
        child: IgnorePointer(
          child: SizedBox(
            width: room,
            height: bubble.height + bubble.tail.height,
            child: ChromeTextRoot(
              child: AnimatedBuilder(
                animation: _bubble,
                builder: (context, child) {
                  final shown = switch (_bubble.status) {
                    AnimationStatus.reverse => bubble.enter.curve.flipped,
                    _ => bubble.enter.curve,
                  }.transform(_bubble.value);
                  final tip = left + line.centreOf(_lastHeld);
                  return Opacity(
                    opacity: shown.clamp(0, 1),
                    child: Transform.translate(
                      offset: Offset(0, bubble.enterDrop * (1 - shown)),
                      child: Transform.scale(
                        scale:
                            bubble.enterScale + (1 - bubble.enterScale) * shown,
                        alignment: Alignment(2 * tip / room - 1, 1),
                        child: CustomSingleChildLayout(
                          delegate: _BubblePlace(spec: bubble, tip: tip),
                          child: CustomPaint(
                            painter: _BubblePainter(
                              spec: bubble,
                              tip: tip,
                              room: room,
                              tokens: tokens,
                            ),
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  );
                },
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    bubble.padding,
                    0,
                    bubble.padding,
                    bubble.tail.height,
                  ),
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      ends,
                      textDirection: TextDirection.ltr,
                      maxLines: 1,
                      softWrap: false,
                      style: ChromeTypography.of(this.context).copyWith(
                        fontSize: bubble.fontSize,
                        fontWeight: FontWeight.w500,
                        color: tokens.onBubble,
                      ),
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

/// A piece of the line.
final class _Span {
  const _Span(this.left, this.right);

  final double left;
  final double right;

  bool contains(double x) => x >= left && x <= right;
}

/// Puts the bubble over its tip, within the screen.
class _BubblePlace extends SingleChildLayoutDelegate {
  const _BubblePlace({required this.spec, required this.tip});

  final RecordTrimBubbleSpec spec;
  final double tip;

  static double leftOf(
    RecordTrimBubbleSpec spec,
    double tip,
    double width,
    double room,
  ) => math.max(spec.side, math.min(room - spec.side - width, tip - width / 2));

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: math.max(0, constraints.maxWidth - 2 * spec.side),
        minHeight: constraints.maxHeight,
        maxHeight: constraints.maxHeight,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      Offset(leftOf(spec, tip, childSize.width, size.width), 0);

  @override
  bool shouldRelayout(_BubblePlace oldDelegate) =>
      oldDelegate.tip != tip || oldDelegate.spec != spec;
}

final class _BubblePainter extends CustomPainter {
  const _BubblePainter({
    required this.spec,
    required this.tip,
    required this.room,
    required this.tokens,
  });

  final RecordTrimBubbleSpec spec;
  final double tip;
  final double room;
  final RecordPreviewTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    final left = _BubblePlace.leftOf(spec, tip, size.width, room);
    final low = spec.height;
    final x = (tip - left)
        .clamp(
          math.min(spec.tailInset, size.width / 2),
          math.max(size.width - spec.tailInset, size.width / 2),
        )
        .toDouble();
    final Size(width: tail, height: drop) = spec.tail;
    final half = tail / 2;
    final path = Path.combine(
      PathOperation.union,
      Path()..addRRect(
        RRect.fromLTRBR(0, 0, size.width, low, Radius.circular(low / 2)),
      ),
      Path()
        ..moveTo(x - half, low - 2)
        ..lineTo(x - half, low)
        ..cubicTo(
          x - half * 0.59,
          low,
          x - half * 0.29,
          low + drop,
          x,
          low + drop,
        )
        ..cubicTo(
          x + half * 0.29,
          low + drop,
          x + half * 0.59,
          low,
          x + half,
          low,
        )
        ..lineTo(x + half, low - 2)
        ..close(),
    );
    canvas
      ..drawPath(path, Paint()..color = tokens.bubble)
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = spec.rim
          ..color = tokens.bubbleRim,
      );
  }

  @override
  bool shouldRepaint(_BubblePainter oldDelegate) =>
      oldDelegate.tip != tip ||
      oldDelegate.room != room ||
      oldDelegate.spec != spec ||
      oldDelegate.tokens != tokens;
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
