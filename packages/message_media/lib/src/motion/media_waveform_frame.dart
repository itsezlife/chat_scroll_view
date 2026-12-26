import 'dart:math' as math;

import 'package:content_model/content_model.dart'
    show AudioDetails$Voice, MediaItem, Waveform;
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:message_media/src/policy/row/media_voice_row_policy.dart';

/// The bars of one waveform at one width: how many there are and how high
/// each is. The same for as long as the row keeps its width.
@immutable
final class MediaWaveformHeights {
  const MediaWaveformHeights._(this.values);

  /// The bars [bars] draws of [waveform] in [width]. Without a waveform every
  /// bar has the least height.
  factory MediaWaveformHeights.of(
    Waveform? waveform, {
    required MediaWaveformBars bars,
    required double width,
  }) {
    final peaks = waveform?.peaks ?? const <int>[];
    final count = bars.countIn(width);
    if (peaks.isEmpty) {
      return MediaWaveformHeights._(List.filled(count, bars.minHeight));
    }
    final picked = switch (bars.pick) {
      MediaWaveformPick.first => _first(peaks, count),
      MediaWaveformPick.loudest => _loudest(peaks, count),
      MediaWaveformPick.loudestCarried => _carried(peaks, count),
    };
    final loudest = switch (bars.scale) {
      MediaWaveformScale.full => Waveform.maxPeak,
      MediaWaveformScale.loudestOfItem => peaks.reduce(math.max),
    };
    return MediaWaveformHeights._([
      for (final peak in picked) bars.heightOf(peak, loudest: loudest),
    ]);
  }

  /// The waveform [item] carries, or null for one without.
  static Waveform? waveformOf(MediaItem item) => switch (item.audio) {
    AudioDetails$Voice(:final waveform) => waveform,
    _ => null,
  };

  /// The height of each bar, from the start of the recording.
  final List<double> values;

  static List<int> _first(List<int> peaks, int count) => [
    for (var bar = 0; bar < count; bar++) peaks[bar * peaks.length ~/ count],
  ];

  static List<int> _loudest(List<int> peaks, int count) {
    final picked = List.filled(count, 0);
    if (count == 0) return picked;
    for (final (index, peak) in peaks.indexed) {
      final bar = index * count ~/ peaks.length;
      picked[bar] = math.max(picked[bar], peak);
    }
    return picked;
  }

  // A peak on the border of two bars counts for the one it is more in. A
  // recording of fewer peaks than bars has one bar a peak.
  static List<int> _carried(List<int> peaks, int most) {
    final count = math.min(most, peaks.length);
    final picked = <int>[];
    var sum = 0;
    var loudest = 0;
    for (final peak in peaks) {
      if (sum + count < peaks.length) {
        loudest = math.max(loudest, peak);
        sum += count;
        continue;
      }
      sum += count - peaks.length;
      final mostlyHere = sum < (count + 1) / 2;
      if (mostlyHere) loudest = math.max(loudest, peak);
      picked.add(loudest);
      loudest = mostlyHere ? 0 : peak;
    }
    return picked;
  }
}

/// Where the played colour of a waveform ends at one moment.
///
/// | Input | Read for |
/// | --- | --- |
/// | `played` | the played share, 0 to 1 |
/// | `unlistened` | an item nobody heard yet stands out whole until it moves |
@immutable
final class MediaWaveformFrame {
  const MediaWaveformFrame._({
    required this.cut,
    required this.blended,
    required this.blend,
  });

  /// The frame of a waveform [width] wide, drawn as [bars].
  factory MediaWaveformFrame.at({
    required MediaWaveformBars bars,
    required double width,
    required double played,
    bool unlistened = false,
  }) {
    final share = unlistened && played <= 0 ? 1.0 : played.clamp(0.0, 1.0);
    switch (bars.fill) {
      case MediaWaveformFill.cut:
        return MediaWaveformFrame._(
          cut: share * (width + bars.cutOverrun),
          blended: null,
          blend: 0,
        );
      case MediaWaveformFill.blend:
        final count = bars.countIn(width);
        final at = share * count;
        final whole = at.floor();
        final rest = at - whole;
        return MediaWaveformFrame._(
          cut: whole * bars.step,
          blended: rest > 0 && whole < count ? whole : null,
          blend: rest,
        );
    }
  }

  /// Where the played colour ends, from the start of the recording.
  final double cut;

  /// The bar that is turning into the played colour, or null.
  final int? blended;

  /// How far [blended] has turned, 0 to 1.
  final double blend;

  /// The height a bar [height] high has while the waveform comes in, at
  /// [appear] from 0 to 1: bar [index] of [count] grows in its own turn.
  static double appearing(
    double height, {
    required int index,
    required int count,
    required double appear,
  }) => height * (appear * count - index).clamp(0.0, 1.0);
}

/// How a waveform moves beside its played share.
@immutable
final class MediaWaveformMotion {
  /// A motion of the given parts.
  const MediaWaveformMotion({
    this.appearDelay = Duration.zero,
    this.appear = Duration.zero,
    this.appearCurve = Curves.linear,
    this.sweep = const Duration(milliseconds: 270),
    this.sweepPower = 0.75,
    this.sweepIn = const Duration(milliseconds: 150),
  });

  /// How long after a voice message is sent its bars start to come in.
  final Duration appearDelay;

  /// How long they take; zero for bars that are there at once.
  final Duration appear;

  /// How they come in.
  final Curve appearCurve;

  /// The time a band of the played colour takes over the waveform while the
  /// transcript is made, before [sweepPower] slows it.
  final Duration sweep;

  /// The power the sweep's time is raised to.
  final double sweepPower;

  /// How long the band takes to come and to go.
  final Duration sweepIn;

  /// Where the band's gradient starts, as a share of the width: −0.6 to 1,
  /// over and over. The band is 0.4 wide.
  double sweepAt(Duration elapsed) {
    final turns = math.pow(
      elapsed.inMicroseconds / sweep.inMicroseconds,
      sweepPower,
    );
    return turns % 1.6 - 0.6;
  }

  @override
  bool operator ==(Object other) =>
      other is MediaWaveformMotion &&
      other.appearDelay == appearDelay &&
      other.appear == appear &&
      other.appearCurve == appearCurve &&
      other.sweep == sweep &&
      other.sweepPower == sweepPower &&
      other.sweepIn == sweepIn;

  @override
  int get hashCode =>
      Object.hash(appearDelay, appear, appearCurve, sweep, sweepPower, sweepIn);
}
