import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:chat_ui/src/record/skin/chat_record_skin.dart';
import 'package:chat_ui/src/record/skin/record_moment.dart';
import 'package:chat_ui/src/record/skin/record_preview_frames.dart';
import 'package:chat_ui/src/record/skin/record_preview_style.dart';
import 'package:chat_ui/src/record/skin/record_roll_text.dart';
import 'package:chat_ui/src/record/skin/record_strip_motion.dart';
import 'package:chat_ui/src/record/skin/record_trim_line.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// Where a trim line is on its way in, in its own box: [track] is null while
/// it is not to be seen yet, [entry] is 1 once it is there.
typedef RecordStripEntry = ({Rect? track, double entry});

/// The trim line of a voice message as it is drawn: the kept part with its
/// handles, the waveform, the grains of what was cut, and the time.
///
/// `ChatRecordTrimStrip` has it inside and hears the finger.
class ChatRecordStripWave extends StatefulWidget {
  /// Draws [line], the trim line of [take].
  const ChatRecordStripWave({
    required this.take,
    required this.line,
    required this.wave,
    this.playback,
    this.held,
    this.isPressed = false,
    this.repaint,
    this.entryOf,
    this.crumbledOf,
    this.onLook,
    super.key,
  });

  /// What was recorded.
  final RecordedTake take;

  /// Where everything on it is.
  final RecordTrimLine line;

  /// What it is made of.
  final RecordTrimWaveSpec wave;

  /// What is heard of it; null where nothing can play it: it has no glyph
  /// then.
  final RecordPlayback? playback;

  /// The handle that is dragged.
  final RecordTrimHandle? held;

  /// Whether a finger is on the time.
  final bool isPressed;

  /// Tells that [entryOf] or [crumbledOf] has changed.
  final Listenable? repaint;

  /// Where it is on its way in; null, or an answer of null, where it is
  /// simply there.
  final RecordStripEntry? Function()? entryOf;

  /// How much of it has crumbled from the start of the row on, 0 to 1.
  final ValueGetter<double>? crumbledOf;

  /// Is given what tells how it looks, and null once it is gone.
  final ValueChanged<RecordStripLook? Function()?>? onLook;

  @override
  State<ChatRecordStripWave> createState() => _ChatRecordStripWaveState();
}

class _ChatRecordStripWaveState extends State<ChatRecordStripWave>
    with SingleTickerProviderStateMixin {
  late RecordStripMotion _motion = RecordStripMotion(widget.wave);
  late final Ticker _ticker;
  final ValueNotifier<int> _tick = ValueNotifier(0);
  Duration _ticked = Duration.zero;

  List<double> _heights = const [];
  int _heightsFor = -1;

  String _text = '';
  String _from = '';
  double _textWidth = 0;
  Duration _rolledFor = const Duration(hours: 1);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    widget.onLook?.call(_look);
  }

  @override
  void didUpdateWidget(ChatRecordStripWave oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.wave != widget.wave) {
      _motion = RecordStripMotion(widget.wave);
      _heightsFor = -1;
    }
    if (oldWidget.take.waveform != widget.take.waveform) _heightsFor = -1;
  }

  @override
  void dispose() {
    widget.onLook?.call(null);
    _ticker.dispose();
    _tick.dispose();
    super.dispose();
  }

  RecordStripLook? _look() => switch (context.findRenderObject()) {
    final RenderBox box when box.attached && box.hasSize => (
      frame: _frame(),
      heights: _heights,
      origin: box.localToGlobal(Offset.zero),
    ),
    _ => null,
  };

  void _onTick(Duration elapsed) {
    final passed = elapsed - _ticked;
    _ticked = elapsed;
    final speed = ChromeMotionScope.of(context).speed;
    const second = Duration(seconds: 1);
    final scaled =
        passed * (second.inMicroseconds / speed.scale(second).inMicroseconds);
    _motion.advance(scaled);
    _rolledFor += scaled;
    _tick.value++;
    if (!_isMoving) _ticker.stop();
  }

  bool get _isMoving =>
      _motion.isMoving || _rolledFor < widget.wave.roll.duration;

  /// Where the playhead is while the take was begun and not heard to its end.
  bool get _isMidway {
    final position = widget.playback?.position;
    if (position == null) return false;
    return position > widget.line.start + const Duration(milliseconds: 30) &&
        position < widget.line.end - const Duration(milliseconds: 60);
  }

  bool get _isHeard => (widget.playback?.isPlaying ?? false) || _isMidway;

  String get _time {
    final line = widget.line;
    final int seconds;
    if (_isHeard) {
      final heard = widget.playback!.position - line.start;
      seconds = heard.isNegative ? 0 : heard.inSeconds;
    } else {
      final kept = (line.end - line.start).inMilliseconds;
      seconds = (kept < 1000 ? 1.0 : kept / 1000).round();
    }
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  TextStyle _style(BuildContext context, Color color) =>
      ChromeTypography.of(context).copyWith(
        fontSize: widget.wave.fontSize,
        fontWeight: widget.wave.fontWeight,
        color: color,
        height: 1.15,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// Reads what is to be shown, and starts what has to move for it.
  void _follow(BuildContext context, TextStyle style) {
    final isInstant = ChromeMotionScope.of(context).speed.isInstant;
    final text = _time;
    if (text != _text) {
      // A handle that is dragged changes it too fast to roll.
      final rolls = _text.isNotEmpty && widget.held == null && !isInstant;
      _from = _text;
      _text = text;
      _rolledFor = rolls ? Duration.zero : const Duration(hours: 1);
    }
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    _textWidth = painter.width;
    painter.dispose();

    _lay(_frame());
    if (isInstant) _motion.finish();
    if (_isMoving && !_ticker.isActive) {
      _ticked = Duration.zero;
      unawaited(_ticker.start());
    }
  }

  /// Gives the motion the bars of [frame].
  void _lay(RecordStripFrame frame) {
    if (_heightsFor != frame.count) {
      _heightsFor = frame.count;
      _heights = RecordStripFrame.heightsOf(widget.take.waveform, frame.count);
    }
    _motion.follow(
      frame,
      heights: _heights,
      isHeard: _isHeard,
      isPressed: widget.isPressed,
      held: widget.held,
    );
  }

  RecordStripFrame _frame() {
    final entry = widget.entryOf?.call();
    final line = widget.line;
    return RecordStripFrame.at(
      track:
          entry?.track ??
          Rect.fromLTWH(0, 0, line.width, widget.line.spec.height),
      line: line,
      wave: widget.wave,
      entry: entry?.entry ?? 1,
      textWidth: _textWidth,
      chipFull: _motion.chipFull,
      chipShown: _motion.chipShown,
      press: _motion.press,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.recordOf(context).preview;
    final style = _style(context, tokens.onChip);
    _follow(context, style);
    final position = widget.playback?.position ?? Duration.zero;
    final whole = widget.take.duration.inMicroseconds;
    return ListenableBuilder(
      listenable: Listenable.merge([_tick, widget.repaint]),
      builder: (context, _) {
        final entry = widget.entryOf?.call();
        if (entry != null && entry.track == null) {
          return const SizedBox.expand();
        }
        final frame = _frame();
        // Its place may have grown since the last build.
        if (frame.count != _heightsFor) _lay(frame);
        final wave = widget.wave;
        final isMirrored = Directionality.of(context) == TextDirection.rtl;
        final words = frame.contentAlpha * frame.chipAlpha * frame.chipFull;
        final crumbled = widget.crumbledOf?.call() ?? 0;
        final row = wave.roll.curve.transform(
          RecordMoment.shareOf(wave.roll.duration, _rolledFor),
        );
        return ClipRect(
          clipper: crumbled > 0
              ? _Crumbled(crumbled, isMirrored: isMirrored)
              : const _Crumbled(0, isMirrored: false),
          child: CustomPaint(
            painter: RecordStripPainter(
              frame: frame,
              motion: _motion,
              heights: _heights,
              wave: wave,
              tokens: tokens,
              icons: ChromeIconScope.of(context),
              heard: whole <= 0 ? 0 : position.inMicroseconds / whole,
              isPlaying: widget.playback?.isPlaying ?? false,
              hasGlyph: widget.playback != null,
              tick: _tick.value,
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (words > 0)
                  Positioned.fromRect(
                    rect: frame.chip,
                    child: ExcludeSemantics(
                      child: Opacity(
                        opacity: words.clamp(0, 1),
                        child: Transform.scale(
                          scale: frame.chipScale,
                          child: ClipRect(
                            child: OverflowBox(
                              alignment: Alignment.centerLeft,
                              maxWidth: double.infinity,
                              child: Padding(
                                padding: EdgeInsets.only(
                                  left: widget.playback == null
                                      ? (wave.chipWidth(_textWidth) -
                                                _textWidth) /
                                            2
                                      : wave.chipStart +
                                            wave.glyphSize +
                                            wave.chipGap,
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: 1,
                                  child: RecordRollText(
                                    text: _text,
                                    from: _from,
                                    progress: row,
                                    distance: wave.fontSize * 0.6,
                                    style: style,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// What is left of a line that crumbles from the start of the row on. Grains
/// and a handle may reach out of the line.
class _Crumbled extends CustomClipper<Rect> {
  const _Crumbled(this.share, {required this.isMirrored});

  final double share;
  final bool isMirrored;
  static const double _over = 40;

  @override
  Rect getClip(Size size) {
    if (share <= 0) {
      return Rect.fromLTRB(
        -_over,
        -_over,
        size.width + _over,
        size.height + _over,
      );
    }
    final gone = size.width * share;
    return isMirrored
        ? Rect.fromLTRB(0, 0, size.width - gone, size.height)
        : Rect.fromLTRB(gone, 0, size.width, size.height);
  }

  @override
  bool shouldReclip(_Crumbled oldClipper) =>
      oldClipper.share != share || oldClipper.isMirrored != isMirrored;
}

/// Draws the trim line of a voice message, without the words of its time.
final class RecordStripPainter extends CustomPainter {
  /// A painter of [frame] and what [motion] eases on it. [heard] is where the
  /// playhead is, as a share of the take; another [tick] is another picture.
  const RecordStripPainter({
    required this.frame,
    required this.motion,
    required this.heights,
    required this.wave,
    required this.tokens,
    required this.icons,
    required this.tick,
    this.heard = 0,
    this.isPlaying = false,
    this.hasGlyph = true,
  });

  /// Where everything is.
  final RecordStripFrame frame;

  /// What eases.
  final RecordStripMotion motion;

  /// How high each bar is, 0 to 1.
  final List<double> heights;

  /// What the line is made of.
  final RecordTrimWaveSpec wave;

  /// The colours.
  final RecordPreviewTokens tokens;

  /// The glyphs.
  final ChromeIconRegistry icons;

  /// Counts the pictures.
  final int tick;

  /// Where the playhead is.
  final double heard;

  /// Whether it plays.
  final bool isPlaying;

  /// Whether the time has a glyph to play it.
  final bool hasGlyph;

  static Color _dim(Color color, double alpha) =>
      color.withValues(alpha: color.a * alpha.clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    final kept = RRect.fromRectAndRadius(
      frame.kept,
      Radius.circular(frame.radius),
    );
    if (wave.cutAlpha > 0) _cutBars(canvas);
    canvas.drawRRect(kept, Paint()..color = tokens.track);
    if (frame.contentAlpha <= 0) return;
    _bars(canvas);
    _grains(canvas);
    if (frame.startHandle.width > 0) {
      _handle(canvas, RecordTrimHandle.start);
      _handle(canvas, RecordTrimHandle.end);
    }
    _chip(canvas);
  }

  /// The bars outside of the kept part, where they stay to be seen.
  void _cutBars(Canvas canvas) {
    for (var i = 0; i < frame.count; i++) {
      if (!frame.isCut(i)) continue;
      _bar(canvas, i, tokens.barCut, motion.barAt(i).alpha, 1);
    }
  }

  void _bars(Canvas canvas) {
    for (var i = 0; i < frame.count; i++) {
      if (wave.cutAlpha > 0 && frame.isCut(i)) continue;
      final (:scale, :alpha) = motion.barAt(i);
      final share = frame.shareOf(i);
      final color = share <= heard && share >= frame.from
          ? Color.lerp(tokens.bar, tokens.barPlayed, motion.played)!
          : tokens.bar;
      _bar(canvas, i, color, alpha, scale);
    }
  }

  void _bar(Canvas canvas, int i, Color color, double alpha, double scale) {
    if (alpha <= 0 || scale <= 0) return;
    final loud = i < heights.length ? heights[i] : 0.0;
    final width = frame.barWidth;
    final height = (wave.barLow + (wave.barHigh - wave.barLow) * loud) * scale;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(frame.barX(i) + width / 2, frame.kept.center.dy),
          width: width,
          height: height < width ? width : height,
        ),
        Radius.circular(width / 2),
      ),
      Paint()..color = _dim(color, alpha * frame.contentAlpha),
    );
  }

  void _grains(Canvas canvas) {
    if (!wave.cutsToDust) return;
    _points(canvas, motion.grains(frame), 1.6);
    _points(canvas, motion.sparks(frame), 1);
  }

  void _points(
    Canvas canvas,
    List<({Offset at, double alpha})> grains,
    double strength,
  ) {
    if (grains.isEmpty) return;
    const steps = 5;
    final byAlpha = List.generate(steps, (_) => <Offset>[]);
    for (final (:at, :alpha) in grains) {
      final shown = (alpha * strength * frame.contentAlpha).clamp(0.0, 1.0);
      byAlpha[(shown * steps).floor().clamp(0, steps - 1)].add(at);
    }
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1;
    for (var step = 0; step < steps; step++) {
      final places = byAlpha[step];
      if (places.isEmpty) continue;
      final raw = Float32List(places.length * 2);
      for (var i = 0; i < places.length; i++) {
        raw[2 * i] = places[i].dx;
        raw[2 * i + 1] = places[i].dy;
      }
      canvas.drawRawPoints(
        PointMode.points,
        raw,
        paint..color = _dim(tokens.barCut, (step + 0.5) / steps),
      );
    }
  }

  void _handle(Canvas canvas, RecordTrimHandle handle) {
    final isStart = handle == RecordTrimHandle.start;
    final box = isStart ? frame.startHandle : frame.endHandle;
    canvas
      ..save()
      // The corners are the line's, however narrow the handle is.
      ..clipRRect(
        RRect.fromRectAndRadius(frame.kept, Radius.circular(frame.radius)),
      )
      ..drawRect(box, Paint()..color = _dim(tokens.handle, frame.contentAlpha))
      ..restore()
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: box.center,
            width: wave.gripWidth,
            height:
                wave.gripHeight * (1 + wave.gripGrowth * motion.gripOf(handle)),
          ),
          const Radius.circular(1),
        ),
        Paint()..color = _dim(tokens.grip, frame.contentAlpha),
      );
  }

  void _chip(Canvas canvas) {
    final alpha = frame.contentAlpha * frame.chipAlpha;
    if (alpha <= 0.01) return;
    final chip = frame.chip;
    canvas
      ..save()
      ..translate(chip.center.dx, chip.center.dy)
      ..scale(frame.chipScale)
      ..translate(-chip.center.dx, -chip.center.dy)
      ..drawRRect(
        RRect.fromRectAndRadius(chip, Radius.circular(chip.height / 2)),
        Paint()..color = _dim(tokens.chip, alpha),
      );
    if (hasGlyph) {
      final size = wave.glyphSize;
      final small = chip.center.dx - size / 2;
      final full = chip.left + wave.chipStart;
      canvas.translate(
        small + (full - small) * frame.chipFull,
        chip.center.dy - size / 2,
      );
      icons
          .painterFor(isPlaying ? wave.pauseIcon : wave.playIcon)
          .draw(canvas, Size.square(size), _dim(tokens.onChip, alpha));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(RecordStripPainter oldDelegate) => true;
}
