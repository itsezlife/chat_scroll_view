import 'dart:io' show ProcessInfo;
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/scheduler.dart';

/// Why a frame came late, from the thread that ran over the display's frame.
enum HitchCause {
  /// The UI thread: build, layout, paint.
  build,

  /// The raster thread.
  raster,

  /// Neither ran over: the frame waited, for work between frames (a snapshot,
  /// an upload) or for the GPU.
  wait,
}

/// The frames of one scenario, told apart by their numbers.
///
/// The perceived metric is the refreshes that showed nothing new while the
/// content moved: a frame is a hitch when it began more than one and a half
/// refreshes after the one before it. Phase durations miss work the raster
/// thread does for no frame, so the span (vsync to the end of raster) is
/// reported beside them.
final class FrameLog {
  FrameLog() {
    SchedulerBinding.instance
      ..addTimingsCallback(_onTimings)
      ..addPersistentFrameCallback(_onFrame);
    // Every image the app makes or gets: a decode, a snapshot.
    Image.onCreate = (image) {
      if (!_isCounting) return;
      final size = '${image.width}x${image.height}';
      images[size] = (images[size] ?? 0) + 1;
    };
  }

  final List<FrameTiming> _timings = [];
  // The counted frames, each with the stretch of counting it fell in.
  final Map<int, int> _counted = {};
  int _stretch = 0;

  /// What the late frames of the last scenario did, and how far into its
  /// stretch each was due.
  final List<Map<String, Object?>> late = [];

  /// How many images of each size were made in the last scenario.
  final Map<String, int> images = {};
  final Stopwatch _time = Stopwatch();
  bool _isCounting = false;
  int _rssBefore = 0;
  int _rssPeak = 0;

  void _onTimings(List<FrameTiming> timings) => _timings.addAll(timings);

  void _onFrame(Duration _) {
    if (!_isCounting) return;
    _counted[PlatformDispatcher.instance.frameData.frameNumber] = _stretch;
    _rssPeak = math.max(_rssPeak, ProcessInfo.currentRss);
  }

  /// Starts a scenario.
  void begin() {
    _timings.clear();
    images.clear();
    _counted.clear();
    _time.reset();
    _rssBefore = _rssPeak = ProcessInfo.currentRss;
  }

  /// Whether the frames from now on belong to the scenario.
  set counting(bool value) {
    if (value && !_isCounting) _stretch++;
    _isCounting = value;
    value ? _time.start() : _time.stop();
  }

  /// The scenario's summary, once its last timings have come.
  Future<Map<String, Object?>> end() async {
    counting = false;
    await Future<void>.delayed(const Duration(milliseconds: 1300));
    final frames =
        _timings.where((it) => _counted.containsKey(it.frameNumber)).toList()
          ..sort((a, b) => a.frameNumber.compareTo(b.frameNumber));
    final rate = PlatformDispatcher.instance.displays.first.refreshRate;
    final budget = 1e6 / rate;
    final seconds = _time.elapsedMicroseconds / 1e6;
    var hitches = 0;
    var missed = 0;
    var worst = 0;
    late.clear();
    var start = 0;
    final causes = {for (final cause in HitchCause.values) cause.name: 0};
    if (frames.isNotEmpty) start = _at(frames.first);
    for (var i = 1; i < frames.length; i++) {
      final last = frames[i - 1];
      final frame = frames[i];
      // Only two frames of one stretch say how far apart they are. Their
      // numbers may have a hole: a refresh whose frame was dropped before it
      // began, the raster thread being behind, takes a number too.
      if (_counted[frame.frameNumber] != _counted[last.frameNumber]) {
        start = _at(frame);
        continue;
      }
      final gap = _at(frame) - _at(last);
      worst = math.max(worst, gap);
      if (gap < budget * 1.5) continue;
      hitches++;
      missed += (gap / budget).round() - 1;
      final cause = switch (last) {
        _ when last.buildDuration.inMicroseconds > budget => HitchCause.build,
        _ when last.rasterDuration.inMicroseconds > budget => HitchCause.raster,
        _ => HitchCause.wait,
      };
      causes[cause.name] = causes[cause.name]! + 1;
      if (late.length < 40) {
        double ms(FramePhase from, FramePhase to) => _round(
          (last.timestampInMicroseconds(to) -
                  last.timestampInMicroseconds(from)) /
              1000,
        );
        late.add({
          'at': (_at(last) - start) ~/ 1000,
          'gap': _round(gap / 1000),
          'begin': ms(FramePhase.vsyncStart, FramePhase.buildStart),
          'build': ms(FramePhase.buildStart, FramePhase.buildFinish),
          'queue': ms(FramePhase.buildFinish, FramePhase.rasterStart),
          'raster': ms(FramePhase.rasterStart, FramePhase.rasterFinish),
        });
      }
    }
    Map<String, double> spread(Duration Function(FrameTiming) of) {
      final all = [for (final it in frames) of(it).inMicroseconds / 1000]
        ..sort();
      double at(double p) =>
          all.isEmpty ? 0 : all[((all.length - 1) * p).round()];
      return {'p50': at(.5), 'p90': at(.9), 'p99': at(.99)};
    }

    return {
      'hz': rate.round(),
      'seconds': _round(seconds),
      'frames': frames.length,
      'fps': _round(frames.length / seconds),
      'hitches': hitches,
      'missed': missed,
      'causes': causes,
      'worstGapMs': _round(worst / 1000),
      'build': spread((it) => it.buildDuration),
      'raster': spread((it) => it.rasterDuration),
      'span': spread((it) => it.totalSpan),
      'rssMb': [
        for (final bytes in [_rssBefore, _rssPeak, ProcessInfo.currentRss])
          bytes >> 20,
      ],
    };
  }

  static int _at(FrameTiming frame) =>
      frame.timestampInMicroseconds(FramePhase.vsyncStart);

  static double _round(double value) => (value * 100).round() / 100;
}
