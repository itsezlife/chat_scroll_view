import 'dart:ui' as ui;

import 'package:content_model/content_model.dart' show Waveform;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/widgets.dart';
import 'package:message_media/src/motion/media_waveform_frame.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/row/media_voice_row_policy.dart';

/// The bars of a recording, those played in one colour and the rest in
/// another.
///
/// The bars are recorded once for a width and a pair of colours; a position
/// tick paints the two recordings again under another edge and builds
/// nothing. Without a waveform every bar has the least height.
///
/// It takes no pointer: where a tap or a drag moves the position is the
/// media view's to say.
class MediaWaveformView extends StatefulWidget {
  /// The waveform of the item in [state], [total] long by its descriptor.
  const MediaWaveformView({
    required this.bars,
    required this.state,
    required this.played,
    required this.rest,
    this.waveform,
    this.total,
    this.unlistened = false,
    this.working = false,
    this.appears = false,
    this.mirrored = false,
    this.motion = const MediaWaveformMotion(),
    super.key,
  });

  /// The bars' sizes and how peaks are gathered into them.
  final MediaWaveformBars bars;

  /// The peaks, or null for a recording that has none.
  final Waveform? waveform;

  /// The item's playback.
  final ValueListenable<MediaPlaybackState> state;

  /// How long the item is when its state does not say.
  final Duration? total;

  /// The colour of the bars that were played.
  final Color played;

  /// The colour of the others.
  final Color rest;

  /// Whether nobody heard the item yet: until it moves, all of it has the
  /// colour of what was played.
  final bool unlistened;

  /// Whether something is made of the item (its transcript): a band of
  /// [played] runs over the bars.
  final bool working;

  /// Whether the bars come in from the start when the view is first built.
  final bool appears;

  /// Whether the recording starts at the right.
  final bool mirrored;

  /// How the bars come in and the band runs.
  final MediaWaveformMotion motion;

  @override
  State<MediaWaveformView> createState() => _MediaWaveformViewState();
}

class _MediaWaveformViewState extends State<MediaWaveformView>
    with TickerProviderStateMixin {
  late final AnimationController _appear = AnimationController(
    vsync: this,
    value: 1,
  );
  late final AnimationController _working = AnimationController(
    vsync: this,
    duration: widget.motion.sweepIn,
    value: widget.working ? 1 : 0,
  );
  late final Ticker _sweep = createTicker((time) => _elapsed.value = time);
  final ValueNotifier<Duration> _elapsed = ValueNotifier(Duration.zero);
  final _Recorded _recorded = _Recorded();
  bool _begun = false;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    _working.addStatusListener(_onWorking);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!_begun) {
      _begun = true;
      final MediaWaveformMotion(:appear, :appearDelay, :appearCurve) =
          widget.motion;
      if (widget.appears && !_still && appear > Duration.zero) {
        final whole = appearDelay + appear;
        _appear
          ..value = 0
          ..animateTo(
            1,
            duration: whole,
            curve: Interval(
              appearDelay.inMicroseconds / whole.inMicroseconds,
              1,
              curve: appearCurve,
            ),
          );
      }
    }
    _syncSweep();
  }

  @override
  void didUpdateWidget(MediaWaveformView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _working.duration = widget.motion.sweepIn;
    if (oldWidget.working != widget.working) {
      if (_still) {
        _working.value = widget.working ? 1 : 0;
      } else if (widget.working) {
        _working.forward();
      } else {
        _working.reverse();
      }
    }
    _syncSweep();
  }

  @override
  void dispose() {
    _sweep.dispose();
    _appear.dispose();
    _working.dispose();
    _elapsed.dispose();
    _recorded.dispose();
    super.dispose();
  }

  void _onWorking(AnimationStatus status) => _syncSweep();

  // The band runs while it shows at all.
  void _syncSweep() {
    final runs = !_still && (widget.working || _working.value > 0);
    if (runs == _sweep.isActive) return;
    if (runs) {
      _sweep.start();
    } else {
      _sweep.stop();
    }
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _WaveformPainter(
        widget,
        recorded: _recorded,
        appear: _appear,
        working: _working,
        elapsed: _elapsed,
      ),
      size: Size.infinite,
    ),
  );
}

/// The bars recorded in both colours, for one look of the view.
class _Recorded {
  (double, Waveform?, MediaWaveformBars, Color, Color)? _of;
  MediaWaveformHeights? heights;
  Path path = Path();
  ui.Picture? played;
  ui.Picture? rest;

  void update(MediaWaveformView view, Size size) {
    final next = (size.width, view.waveform, view.bars, view.played, view.rest);
    if (next == _of) return;
    _of = next;
    final heights = this.heights = MediaWaveformHeights.of(
      view.waveform,
      bars: view.bars,
      width: size.width,
    );
    path = Path();
    for (final (index, height) in heights.values.indexed) {
      path.addRRect(barAt(view.bars, index, height, size.height));
    }
    dispose();
    played = _record(view.played);
    rest = _record(view.rest);
  }

  ui.Picture _record(Color color) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawPath(path, Paint()..color = color);
    return recorder.endRecording();
  }

  static RRect barAt(
    MediaWaveformBars bars,
    int index,
    double height,
    double box,
  ) => RRect.fromRectAndRadius(
    Rect.fromLTWH(
      index * bars.step,
      bars.standsOnBase ? box - height : (box - height) / 2,
      bars.width,
      height,
    ),
    Radius.circular(bars.radius),
  );

  void dispose() {
    played?.dispose();
    rest?.dispose();
    played = rest = null;
  }
}

class _WaveformPainter extends CustomPainter {
  _WaveformPainter(
    this.view, {
    required this.recorded,
    required this.appear,
    required this.working,
    required this.elapsed,
  }) : super(repaint: Listenable.merge([view.state, appear, working, elapsed]));

  final MediaWaveformView view;
  final _Recorded recorded;
  final Animation<double> appear;
  final Animation<double> working;
  final ValueListenable<Duration> elapsed;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    recorded.update(view, size);
    canvas.save();
    if (view.mirrored) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final state = view.state.value;
    final frame = MediaWaveformFrame.at(
      bars: view.bars,
      width: size.width,
      played: state.fractionOf(view.total),
      unlistened: view.unlistened,
    );
    if (appear.value < 1) {
      _paintAppearing(canvas, size, frame);
    } else {
      _paintRecorded(canvas, size, frame, 1 - working.value);
    }
    if (working.value > 0) _paintBand(canvas, size);
    canvas.restore();
  }

  // The played part gives way to the band as it comes in.
  void _paintRecorded(
    Canvas canvas,
    Size size,
    MediaWaveformFrame frame,
    double share,
  ) {
    final whole = Rect.fromLTWH(0, 0, size.width, size.height).inflate(1);
    final cut = frame.cut * share;
    final next = switch (frame.blended) {
      final bar? when share == 1 => (bar + 1) * view.bars.step,
      _ => cut,
    };
    void part(double from, double to, ui.Picture? picture) {
      if (picture == null || to <= from) return;
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(from, whole.top, to, whole.bottom))
        ..drawPicture(picture)
        ..restore();
    }

    if (cut > 0) part(whole.left, cut, recorded.played);
    part(next > 0 ? next : whole.left, whole.right, recorded.rest);
    if (frame.blended case final bar? when share == 1) {
      canvas.drawRRect(
        _Recorded.barAt(
          view.bars,
          bar,
          recorded.heights!.values[bar],
          size.height,
        ),
        Paint()..color = Color.lerp(view.rest, view.played, frame.blend)!,
      );
    }
  }

  void _paintAppearing(Canvas canvas, Size size, MediaWaveformFrame frame) {
    final heights = recorded.heights!.values;
    for (final (index, height) in heights.indexed) {
      final now = MediaWaveformFrame.appearing(
        height,
        index: index,
        count: heights.length,
        appear: appear.value,
      );
      if (now <= 0) break;
      canvas.drawRRect(
        _Recorded.barAt(view.bars, index, now, size.height),
        Paint()
          ..color = index * view.bars.step < frame.cut
              ? view.played
              : view.rest,
      );
    }
  }

  void _paintBand(Canvas canvas, Size size) {
    final from = view.motion.sweepAt(elapsed.value) * size.width;
    final clear = view.played.withValues(alpha: 0);
    canvas.drawPath(
      recorded.path,
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, working.value)
        ..shader = ui.Gradient.linear(
          Offset(from, 0),
          Offset(from + size.width, 0),
          [clear, view.played, clear],
          const [0, 0.2, 0.4],
        ),
    );
  }

  @override
  bool shouldRepaint(_WaveformPainter oldDelegate) =>
      oldDelegate.view.bars != view.bars ||
      oldDelegate.view.waveform != view.waveform ||
      !identical(oldDelegate.view.state, view.state) ||
      oldDelegate.view.total != view.total ||
      oldDelegate.view.played != view.played ||
      oldDelegate.view.rest != view.rest ||
      oldDelegate.view.unlistened != view.unlistened ||
      oldDelegate.view.mirrored != view.mirrored ||
      oldDelegate.view.motion != view.motion;
}
