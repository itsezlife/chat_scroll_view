import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:chat_ui/src/record/skin/record_frames.dart';
import 'package:chat_ui/src/record/skin/record_moment.dart';
import 'package:chat_ui/src/record/skin/record_preview_frames.dart';
import 'package:chat_ui/src/record/skin/record_preview_style.dart';
import 'package:flutter/painting.dart';

/// The grains a cancelled button crumbles into, on their way into the bin.
///
/// Made once, at the cancel, from where the button is and how fast the finger
/// threw it; where each grain is at a time is a pure function of the time.
final class RecordDust {
  RecordDust._({
    required this.centre,
    required this.reach,
    required this.throwSpeed,
    required this.times,
    required List<_Grain> grains,
  }) : _grains = grains;

  /// The dust of a recorded voice message that is thrown away: its trim line,
  /// at [frame] with bars as high as [heights], sucked into [bin] from the
  /// bin's side on.
  factory RecordDust.ofStrip({
    required RecordStripFrame frame,
    required List<double> heights,
    required RecordTrimWaveSpec wave,
    required Offset bin,
    math.Random? random,
  }) {
    final dice = random ?? math.Random();
    final strip = frame.kept;
    final centre = strip.center;
    final isFromStart = bin.dx < centre.dx;
    bool isBar(Offset at) {
      final bar = (at.dx - frame.waveStart) ~/ frame.pitch;
      if (at.dx < frame.waveStart || bar >= frame.count) return false;
      if (frame.isCut(bar)) return false;
      final loud = bar < heights.length ? heights[bar] : 0.0;
      final height = wave.barLow + (wave.barHigh - wave.barLow) * loud;
      return (at.dx - frame.barX(bar) - frame.barWidth / 2).abs() <=
              frame.barWidth / 2 &&
          (at.dy - centre.dy).abs() <= height / 2;
    }

    final bars = <Offset>[];
    final ground = <Offset>[];
    for (var y = strip.top; y < strip.bottom; y += _step) {
      for (var x = strip.left; x < strip.right; x += _step) {
        final at = Offset(x, y);
        (isBar(at) ? bars : ground).add(at);
      }
    }
    final grains = <_Grain>[];
    final arrivals = <double>[];
    void crumble(List<Offset> places, int most) {
      final keep = places.isEmpty ? 0.0 : most / places.length;
      for (final place in places) {
        if (dice.nextDouble() > keep) continue;
        final along = strip.width <= 0
            ? 0.0
            : (isFromStart ? place.dx - strip.left : strip.right - place.dx) /
                  strip.width;
        final r1 = dice.nextDouble();
        final r2 = dice.nextDouble();
        final from = place + Offset((r1 - 0.5) * _step, (r2 - 0.5) * _step);
        final delay = (along * 0.42 + dice.nextDouble() * 0.04) * _stripSeconds;
        final life = (0.45 + 0.2 * dice.nextDouble()) * (0.8 + 0.3 * along);
        grains.add(
          _Grain(
            from: from,
            over: Offset(
              from.dx + (bin.dx - from.dx) * (0.25 + 0.25 * r1),
              math.min(from.dy, bin.dy) - (3 + 9 * dice.nextDouble()),
            ),
            to: bin + Offset((r2 - 0.5) * 4, (r1 - 0.5) * 4),
            lead: null,
            puff: Offset.zero,
            delay: delay,
            life: life,
            phase: dice.nextDouble() * 2 * math.pi,
            tone: dice.nextInt(tones),
            size: r1 < 0.5 ? 0 : (r1 < 0.86 ? 1 : 2),
            sparkles: dice.nextDouble() < sparkleShare,
          ),
        );
        arrivals.add(delay + life);
      }
    }

    crumble(bars, 1100);
    crumble(ground, 360);
    arrivals.sort();
    Duration at(double share) => arrivals.isEmpty
        ? const Duration(milliseconds: 300)
        : Duration(
            microseconds:
                (arrivals[((arrivals.length - 1) * share).toInt()] * 1e6)
                    .round(),
          );
    return RecordDust._(
      centre: centre,
      reach: strip.width / 2,
      throwSpeed: 0,
      times: RecordBinTimes(shuts: at(0.72), isShut: at(0.95)),
      grains: grains,
    );
  }

  /// The dust of a button of [radius] around [centre], with its waves out to
  /// [waveRadius], sucked into [bin].
  ///
  /// [speed] is how fast the finger went along the row, in logical pixels a
  /// second; to the bin it is negative. Less than [leastThrow] is no throw.
  /// [amount] scales how many grains there are.
  factory RecordDust.of({
    required Offset centre,
    required double radius,
    required double waveRadius,
    required Offset bin,
    double speed = 0,
    double amount = 1,
    math.Random? random,
  }) {
    final dice = random ?? math.Random();
    final body = math.max<double>(radius, 10);
    final reach = body * 1.5 + 6;
    final thrown = math.max(-_mostThrow, math.min(0, speed)).toDouble();
    final isThrown = thrown < -leastThrow;
    final v = isThrown ? thrown : 0.0;
    final frontTime = isThrown ? _thrownFront : _front;

    // What of the button there is to crumble: the disc, and the faint waves.
    final places = <({Offset at, double solid})>[];
    for (var y = -reach; y < reach; y += _step) {
      for (var x = -reach; x < reach; x += _step) {
        final far = math.sqrt(x * x + y * y);
        if (far <= body) {
          places.add((at: Offset(x, y), solid: 1));
        } else if (far <= waveRadius) {
          places.add((at: Offset(x, y), solid: _waveSolid));
        }
      }
    }
    final grains = <_Grain>[];
    final arrivals = <double>[];

    double glide(double time) => v * math.min(time, _glideTime);

    void spawn(
      Offset at, {
      required double delay,
      required double life,
      required double thrownLife,
      required Offset puff,
      required double low,
      required double thrownLow,
      required double r1,
      required double r2,
    }) {
      if (grains.length >= _most) return;
      final from =
          centre +
          at +
          Offset((r1 - 0.5) * _step + glide(delay), (r2 - 0.5) * _step);
      final to = bin + Offset((r2 - 0.5) * 3, (r1 - 0.5) * 2);
      final time = isThrown ? _thrownLife(from, to, v, thrownLife) : life;
      final Offset over;
      if (isThrown) {
        over = Offset(
          to.dx + (from.dx - to.dx) * (0.38 + 0.2 * r1),
          math.min(from.dy, bin.dy) - (6 + 10 * thrownLow),
        );
      } else {
        over = Offset(
          from.dx + (bin.dx - from.dx) * (0.3 + 0.25 * r1),
          math.min(from.dy, bin.dy) - (8 + 22 * low),
        );
      }
      final most = 1.35 * (to.dx - from.dx).abs() / time;
      final size = dice.nextDouble();
      final sparkles = dice.nextDouble() < sparkleShare;
      grains.add(
        _Grain(
          from: from,
          over: over,
          to: to,
          lead: isThrown ? v.clamp(-most, most) * time / 3 : null,
          puff: puff,
          delay: delay,
          life: time,
          phase: dice.nextDouble() * 2 * math.pi,
          tone: dice.nextInt(tones),
          size: sparkles || size < 0.5
              ? 0
              : size < 0.86
              ? 1
              : 2,
          sparkles: sparkles,
        ),
      );
      arrivals.add(delay + time * 0.95);
    }

    // The button dissolves from the bin's side on.
    final keep = math.min(1, _dissolving * amount / math.max(1, places.length));
    for (final (:at, :solid) in places) {
      if (dice.nextDouble() > keep * (0.3 + 0.7 * solid)) continue;
      final r3 = dice.nextDouble();
      final along = ((at.dx + reach) / (2 * reach)).clamp(0.0, 1.0);
      final life = (0.5 + 0.16 * dice.nextDouble()) * (0.92 + 0.16 * along);
      spawn(
        at,
        delay: _frontDelay + along * frontTime + r3 * 0.03,
        life: life,
        thrownLife: 1,
        puff: Offset.zero,
        low: r3,
        thrownLow: r3,
        r1: dice.nextDouble(),
        r2: dice.nextDouble(),
      );
    }
    // And bursts: some grains first puff out all around.
    final bursts = math.min(1, _bursting * amount / math.max(1, places.length));
    for (final (:at, :solid) in places) {
      if (dice.nextDouble() > bursts * (0.3 + 0.7 * solid)) continue;
      final r3 = dice.nextDouble();
      final far = at.distance;
      final way = far < 1 ? Offset.fromDirection(r3 * 2 * math.pi) : at / far;
      final r2 = dice.nextDouble();
      spawn(
        at,
        delay: r3 * 0.05,
        life: 0.56 + 0.2 * dice.nextDouble(),
        thrownLife: 1.08,
        puff: way * ((7 + 13 * dice.nextDouble()) * (isThrown ? 0.6 : 1)),
        low: r2,
        thrownLow: r2,
        r1: dice.nextDouble(),
        r2: r2,
      );
    }

    arrivals.sort();
    Duration at(double share) => switch (arrivals.length) {
      0 => const Duration(milliseconds: 300),
      final n => Duration(
        microseconds: (arrivals[math.min(n - 1, (n * share).toInt())] * 1e6)
            .round(),
      ),
    };
    return RecordDust._(
      centre: centre,
      reach: reach,
      throwSpeed: v,
      times: RecordBinTimes(shuts: at(0.72), isShut: at(0.95)),
      grains: grains,
    );
  }

  /// How much of a trim line has crumbled [time] after it was thrown away, as
  /// a share of its width from the bin's side.
  double stripFrom(Duration time) {
    final left = 1 - (_seconds(time) / (_stripSeconds * 0.45)).clamp(0.0, 1.0);
    return 1 - left * left;
  }

  /// When nothing of a trim line is left but its grains.
  static const Duration stripGone = Duration(milliseconds: 342);

  static const double _stripSeconds = 0.76;

  /// A finger slower than this, in logical pixels a second, threw nothing.
  static const double leastThrow = 150;

  /// The share of the grains that sparkle, where the theme lets them.
  static const double sparkleShare = 0.12;

  /// How many tones of the button's colour the grains have.
  static const int tones = 8;

  static const double _mostThrow = 2400;
  static const double _glideTime = 0.09;
  static const double _front = 0.2;
  static const double _thrownFront = 0.12;
  static const double _frontDelay = 0.04;
  static const double _step = 0.75;
  static const double _waveSolid = 0.3;
  static const double _dissolving = 1400;
  static const double _bursting = 650;
  static const int _most = 2400;

  // How much darker or lighter each tone is than the button.
  static const List<double> _toneMix = [
    -0.24,
    -0.17,
    -0.11,
    -0.06,
    -0.02,
    0.03,
    0.08,
    0.13,
  ];

  /// Where the button was.
  final Offset centre;

  /// How far from [centre] the crumbling button reaches.
  final double reach;

  /// How fast the button goes on, 0 when it was not thrown.
  final double throwSpeed;

  /// When the bin shuts over the grains.
  final RecordBinTimes times;

  final List<_Grain> _grains;

  /// How many grains there are.
  int get length => _grains.length;

  /// What is left of the button itself [time] after the cancel: how far it
  /// has gone on, how opaque it is, and which side of it still stands, as the
  /// distance from [centre].
  ({double shift, double alpha, double from}) buttonAt(Duration time) {
    final t = _seconds(time);
    final front =
        ((t - _frontDelay) / (throwSpeed == 0 ? _front : _thrownFront)).clamp(
          0.0,
          1.0,
        );
    return (
      shift: throwSpeed * math.min(t, _glideTime),
      alpha: front >= 1 ? 0 : 1 - RecordMoment.smooth(0.015, 0.09, t),
      from: -reach + 2 * reach * front,
    );
  }

  /// Where the grain at [index] is [time] after the cancel, and its opacity;
  /// null before it is born and once it is in. The mouth of the bin has moved
  /// by [mouth].
  ({Offset at, double alpha})? grainAt(
    int index,
    Duration time, {
    Offset mouth = Offset.zero,
  }) {
    final flight = _grains[index].at(_seconds(time), mouth);
    return flight == null ? null : (at: flight.at, alpha: flight.alpha);
  }

  /// Draws the grains [time] after the cancel in tones of [color], some with
  /// a [sparkle].
  void paint(
    Canvas canvas,
    Duration time, {
    required Color color,
    required Color sparkle,
    Offset mouth = Offset.zero,
  }) {
    final seconds = _seconds(time);
    final buckets = <int, List<Offset>>{};
    final sparkles = <Offset>[];
    for (final grain in _grains) {
      final flight = grain.at(seconds, mouth);
      if (flight == null || flight.alpha < 0.03) continue;
      final strength = flight.alpha > 0.66
          ? 2
          : flight.alpha > 0.33
          ? 1
          : 0;
      (buckets[(flight.size * tones + grain.tone) * 3 + strength] ??= []).add(
        flight.at,
      );
      if (grain.sparkles &&
          sparkle.a > 0 &&
          flight.alpha > 0.2 &&
          math.sin(grain.phase * 3 + flight.age * 13) > -0.1) {
        sparkles.add(flight.at);
      }
    }
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (final MapEntry(key: bucket, value: points) in buckets.entries) {
      final strength = bucket % 3;
      final tone = bucket ~/ 3 % tones;
      final size = bucket ~/ 3 ~/ tones;
      final width = const [0.6, 1.0, 1.5][size];
      paint
        ..color = _toneOf(color, tone).withValues(
          alpha: color.a * math.min(1, (0.3 + 0.35 * strength) * 1.15),
        )
        ..strokeWidth = width;
      _points(canvas, points, paint);
    }
    if (sparkles.isEmpty) return;
    _points(
      canvas,
      sparkles,
      paint
        ..color = _toneOf(color, tones - 1).withValues(alpha: 0.35 * color.a)
        ..strokeWidth = 1.9,
    );
    _points(
      canvas,
      sparkles,
      paint
        ..color = sparkle
        ..strokeWidth = 0.75,
    );
  }

  static void _points(Canvas canvas, List<Offset> points, Paint paint) {
    final raw = Float32List(points.length * 2);
    for (var i = 0; i < points.length; i++) {
      raw[i * 2] = points[i].dx;
      raw[i * 2 + 1] = points[i].dy;
    }
    canvas.drawRawPoints(PointMode.points, raw, paint);
  }

  static Color _toneOf(Color color, int tone) {
    final mix = _toneMix[tone];
    return Color.lerp(
      color,
      mix < 0 ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
      mix.abs(),
    )!;
  }

  static double _seconds(Duration time) => time.inMicroseconds / 1e6;

  static double _thrownLife(Offset from, Offset to, double v, double longer) {
    final way = (to - from).distance;
    return (way / math.max(1, v.abs()) * 1.1).clamp(0.26, 0.6) * longer;
  }
}

final class _Grain {
  const _Grain({
    required this.from,
    required this.over,
    required this.to,
    required this.lead,
    required this.puff,
    required this.delay,
    required this.life,
    required this.phase,
    required this.tone,
    required this.size,
    required this.sparkles,
  });

  final Offset from;
  final Offset over;
  final Offset to;

  /// How far along the row a thrown grain heads first; null for one that
  /// leaves from rest.
  final double? lead;

  final Offset puff;
  final double delay;
  final double life;
  final double phase;
  final int tone;
  final int size;
  final bool sparkles;

  ({Offset at, double alpha, int size, double age})? at(
    double time,
    Offset mouth,
  ) {
    final age = time - delay;
    if (age < 0 || age >= life) return null;
    final u = age / life;
    final target = to + mouth;
    final double p;
    final double q;
    Offset at;
    final double fade;
    final (int, int) shrinks;
    if (lead case final lead?) {
      // On at the throw's speed, and faster into the bin.
      p = u + 0.8 * u * u * (u - 1);
      q = 1 - p;
      at =
          from * (q * q * q) +
          (from + Offset(lead, 0)) * (3 * q * q * p) +
          over * (3 * q * p * p) +
          target * (p * p * p);
      fade = math.min(1, u / 0.05);
      shrinks = (p > 0.6 ? 1 : 0, p > 0.85 ? 1 : 0);
    } else {
      p = math.pow(u, 2.1).toDouble();
      q = 1 - p;
      at = from * (q * q) + over * (2 * q * p) + target * (p * p);
      fade = math.min(1, u / 0.07);
      shrinks = (p > 0.55 ? 1 : 0, p > 0.8 ? 1 : 0);
    }
    if (puff != Offset.zero) {
      at += puff * ((1 - math.exp(-age / 0.045)) * q * q);
    }
    final shimmer = 0.78 + 0.22 * math.sin(phase * 2 + age * 11);
    return (
      at: at,
      alpha: fade * (p > 0.9 ? (1 - p) / 0.1 : 1) * shimmer,
      size: shrinks.$2 == 1 ? 0 : math.max(0, size - shrinks.$1),
      age: age,
    );
  }
}
