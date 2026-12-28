import 'dart:collection';
import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';

/// The bars of the voice beside the time of a recording that runs in a bar:
/// a new one comes in at the right with every step and the others go left.
@immutable
final class RecordLiveWaveSpec extends Equatable {
  /// Creates a spec; the defaults are the web's.
  const RecordLiveWaveSpec({
    this.height = 28,
    this.barWidth = 3,
    this.barGap = 3,
    this.barLow = 3,
    this.radius = 1.5,
    this.every = const Duration(milliseconds: 43),
    this.quietest = 0.05,
    this.most = 1024,
  }) : assert(quietest > 0, 'the loudest sound is something'),
       assert(most > 0, 'there is a bar to keep');

  /// How high the loudest bar is.
  final double height;

  /// How wide a bar is.
  final double barWidth;

  /// How far a bar is from the next.
  final double barGap;

  /// How high a bar is at least.
  final double barLow;

  /// The radius of its corners.
  final double radius;

  /// How much of the recording a bar stands for.
  final Duration every;

  /// The least that counts as the loudest sound so far, 0 to 1: a recording
  /// that starts in silence does not draw its noise high.
  final double quietest;

  /// How many bars are kept, for a bar that grows wider.
  final int most;

  /// How many bars there is room for in [width].
  int capacityIn(double width) =>
      math.max(0, ((width + barGap) / (barWidth + barGap)).floor());

  /// Where the bars with [heights], 0 to 1 and the last one last, are in a
  /// room of [size]: at its right end, as many as it has room for.
  List<RRect> barsIn(Size size, List<double> heights) {
    final count = math.min(heights.length, capacityIn(size.width));
    final step = barWidth + barGap;
    final start = size.width - (count * step - barGap);
    return [
      for (var i = 0; i < count; i++)
        _bar(size, start + i * step, heights[heights.length - count + i]),
    ];
  }

  RRect _bar(Size size, double left, double loud) {
    final high = math.max(barLow, math.min(1, loud) * size.height);
    return RRect.fromRectAndRadius(
      Rect.fromLTWH(left, (size.height - high) / 2, barWidth, high),
      Radius.circular(radius),
    );
  }

  /// A copy with the given values replaced.
  RecordLiveWaveSpec copyWith({
    double? height,
    double? barWidth,
    double? barGap,
    double? barLow,
    double? radius,
    Duration? every,
    double? quietest,
    int? most,
  }) => RecordLiveWaveSpec(
    height: height ?? this.height,
    barWidth: barWidth ?? this.barWidth,
    barGap: barGap ?? this.barGap,
    barLow: barLow ?? this.barLow,
    radius: radius ?? this.radius,
    every: every ?? this.every,
    quietest: quietest ?? this.quietest,
    most: most ?? this.most,
  );

  @override
  List<Object?> get props => [
    height,
    barWidth,
    barGap,
    barLow,
    radius,
    every,
    quietest,
    most,
  ];
}

/// How loud each step of a recording was, against the loudest sound until
/// then. A bar keeps its height when a louder sound comes.
final class RecordLiveBars {
  /// No bars yet, to be made by [spec].
  RecordLiveBars(this.spec) : _loudest = spec.quietest;

  /// How long a step is, and what counts as loud.
  final RecordLiveWaveSpec spec;

  /// The bars so far, 0 to 1, the last one last.
  late final List<double> heights = UnmodifiableListView(_heights);
  final List<double> _heights = [];

  double _loudest;
  int _steps = 0;

  /// Forgets everything: another recording starts, at [elapsed].
  void start(Duration elapsed) {
    _heights.clear();
    _loudest = spec.quietest;
    _steps = _stepsIn(elapsed);
  }

  /// The recording is at [elapsed] now, as loud as [level].
  void add(Duration elapsed, double level) {
    final passed = _stepsIn(elapsed) - _steps;
    if (passed <= 0) return;
    _steps += passed;
    _loudest = math.max(_loudest, level);
    final height = (level / _loudest).clamp(0.0, 1.0);
    for (var i = 0; i < math.min(passed, spec.most); i++) {
      _heights.add(height);
    }
    if (_heights.length > spec.most) {
      _heights.removeRange(0, _heights.length - spec.most);
    }
  }

  int _stepsIn(Duration elapsed) => spec.every <= Duration.zero
      ? 0
      : elapsed.inMicroseconds ~/ spec.every.inMicroseconds;
}
