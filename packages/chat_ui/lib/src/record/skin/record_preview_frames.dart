import 'dart:math' as math;

import 'package:chat_ui/src/record/skin/record_moment.dart';
import 'package:chat_ui/src/record/skin/record_preview_style.dart';
import 'package:chat_ui/src/record/skin/record_trim_line.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Path;

double _mix(double a, double b, double t) => a + (b - a) * t;

double _clamp(double t) => t.clamp(0.0, 1.0);

double _easeInOut(double t) {
  final x = _clamp(t);
  return x < 0.5 ? 4 * x * x * x : 1 - math.pow(2 - 2 * x, 3) / 2;
}

double _easeOut(double t) {
  final u = 1 - _clamp(t);
  return 1 - u * u * u;
}

/// The trim line of a voice message at one instant: where its handles, its
/// bars and its time are.
@immutable
final class RecordStripFrame {
  /// A frame with every value given.
  const RecordStripFrame({
    required this.kept,
    required this.radius,
    required this.startHandle,
    required this.endHandle,
    required this.contentAlpha,
    required this.count,
    required this.pitch,
    required this.barWidth,
    required this.waveStart,
    required this.from,
    required this.to,
    required this.chip,
    required this.chipScale,
    required this.chipAlpha,
    required this.chipFull,
    required this.fitsTime,
    required this.fitsChip,
  });

  /// The frame of [line] and [wave] in [track].
  ///
  /// [entry] is how far the line has come out of the drop, 1 once it is there.
  /// [textWidth] is the width of the time, [chipFull] how much of it is
  /// spelt out, [chipShown] how much there is of it at all, and [press] how
  /// far it is pressed.
  factory RecordStripFrame.at({
    required Rect track,
    required RecordTrimLine line,
    required RecordTrimWaveSpec wave,
    double entry = 1,
    double textWidth = 0,
    double chipFull = 1,
    double chipShown = 1,
    double press = 0,
  }) {
    final spec = line.spec;
    final whole = line.duration.inMicroseconds;
    double share(Duration time) =>
        whole <= 0 ? 0 : _clamp(time.inMicroseconds / whole);
    final from = share(line.start);
    final to = whole <= 0 ? 1.0 : share(line.end);

    final waveStart = track.left + spec.inset;
    final span = math.max<double>(1, track.width - 2 * spec.inset);
    final count = math.max(wave.fewestBars, span ~/ wave.barPitch);
    final pitch = span / count;
    final inner = waveStart + span * from - wave.pad;
    final outer = waveStart + span * to + wave.pad;
    final hasHandles = line.canTrim;
    final grip = hasHandles ? spec.handleWidth : 0.0;

    final small = wave.chipSmall;
    final full = wave.chipWidth(textWidth);
    final round = track.height / 2;
    return RecordStripFrame(
      kept: Rect.fromLTRB(
        hasHandles ? inner - grip : track.left,
        track.top,
        hasHandles ? outer + grip : track.right,
        track.bottom,
      ),
      radius: _mix(
        round,
        math.min(spec.radius, round),
        _clamp((entry - _roundUntil) / (1 - _roundUntil)),
      ),
      startHandle: Rect.fromLTRB(inner - grip, track.top, inner, track.bottom),
      endHandle: Rect.fromLTRB(outer, track.top, outer + grip, track.bottom),
      contentAlpha: _clamp((entry - _emptyUntil) / (1 - _emptyUntil)),
      count: count,
      pitch: pitch,
      barWidth: math.min(wave.barWidth, pitch / 2),
      waveStart: waveStart,
      from: from,
      to: to,
      chip: Rect.fromCenter(
        center: Offset((inner + outer) / 2, track.center.dy),
        width: _mix(small, full, chipFull),
        height: wave.chipHeight,
      ),
      chipScale: (1 - wave.press * press) * _mix(0.5, 1, chipShown),
      chipAlpha: chipShown,
      chipFull: chipFull,
      fitsTime: full <= outer - inner - wave.chipRoom,
      fitsChip: outer - inner >= small + wave.chipLeast,
    );
  }

  static const double _roundUntil = 0.4;
  static const double _emptyUntil = 0.35;

  /// How high each of [count] bars is, 0 for the quietest of [waveform] and 1
  /// for its loudest.
  static List<double> heightsOf(List<int> waveform, int count) {
    if (waveform.isEmpty) return List.filled(count, 0);
    final low = waveform.reduce(math.min);
    final high = waveform.reduce(math.max);
    return [
      for (var i = 0; i < count; i++)
        high == low
            ? 0
            : (waveform[math.min(
                        waveform.length - 1,
                        ((i + 0.5) / count * waveform.length).toInt(),
                      )] -
                      low) /
                  (high - low),
    ];
  }

  /// The kept part with its handles, which has the fill.
  final Rect kept;

  /// The rounding of its corners.
  final double radius;

  /// The handle where the kept part begins.
  final Rect startHandle;

  /// The one where it ends.
  final Rect endHandle;

  /// The opacity of everything on the fill.
  final double contentAlpha;

  /// How many bars there are.
  final int count;

  /// From one bar to the next.
  final double pitch;

  /// The width of a bar.
  final double barWidth;

  /// Where the first bar's room starts.
  final double waveStart;

  /// Where the kept part begins, as a share of the take.
  final double from;

  /// Where it ends.
  final double to;

  /// The box of the time.
  final Rect chip;

  /// Its scale.
  final double chipScale;

  /// Its opacity, before [contentAlpha].
  final double chipAlpha;

  /// How much of the time is spelt out beside the glyph.
  final double chipFull;

  /// Whether the whole time has room between the handles.
  final bool fitsTime;

  /// Whether its glyph has.
  final bool fitsChip;

  /// The same frame [way] from here.
  RecordStripFrame shift(Offset way) => RecordStripFrame(
    kept: kept.shift(way),
    radius: radius,
    startHandle: startHandle.shift(way),
    endHandle: endHandle.shift(way),
    contentAlpha: contentAlpha,
    count: count,
    pitch: pitch,
    barWidth: barWidth,
    waveStart: waveStart + way.dx,
    from: from,
    to: to,
    chip: chip.shift(way),
    chipScale: chipScale,
    chipAlpha: chipAlpha,
    chipFull: chipFull,
    fitsTime: fitsTime,
    fitsChip: fitsChip,
  );

  /// Where the bar at [index] is in the take, as a share.
  double shareOf(int index) => (index + 0.5) / count;

  /// Where the bar at [index] starts.
  double barX(int index) => waveStart + index * pitch + (pitch - barWidth) / 2;

  /// Whether the bar at [index] is outside of the kept part.
  bool isCut(int index) {
    final share = shareOf(index);
    return share < from || share > to;
  }
}

/// The recording's circle on its way into the send button and the trim line,
/// around the middle of the composer's button.
@immutable
final class RecordDropFrame {
  /// A frame with every value given.
  const RecordDropFrame({
    required this.centre,
    required this.radius,
    required this.circleAlpha,
    required this.pill,
    required this.isApart,
    required this.waist,
    required this.toSend,
    required this.settled,
    required this.entry,
  });

  /// The frame of [spec], [time] after the recording was paused, from a circle
  /// of [radius] around [from] to [strip], the place of the trim line.
  factory RecordDropFrame.at(
    Duration time,
    RecordDropSpec spec, {
    required Offset from,
    required double radius,
    required Rect strip,
  }) {
    final p = RecordMoment.shareOf(spec.duration, time);
    if (p >= 1) {
      return RecordDropFrame(
        centre: Offset.zero,
        radius: spec.radius,
        circleAlpha: 0,
        pill: strip,
        isApart: true,
        waist: 0,
        toSend: 1,
        settled: 1,
        entry: 1,
      );
    }
    final settle = _easeInOut(p / spec.settle);
    final since =
        math.max<double>(0, p - spec.snap) * spec.duration.inMicroseconds / 1e6;
    final circleSwing =
        _swing(since, _circleHertz) * (1 - _easeInOut((p - 0.5) / 0.32));
    final pillSwing = _swing(since - 0.02, _pillHertz);
    final r =
        _mix(radius, spec.radius, settle) * (1 + spec.swell * circleSwing);
    final centre = Offset.lerp(from, Offset.zero, settle)!;

    final isApart = p >= spec.snap;
    final h =
        _mix(
          math.min(strip.height, r * 1.1) * 0.8,
          strip.height,
          _easeOut(p / 0.5),
        ) *
        (1 - spec.squash * pillSwing);
    final near = isApart
        ? strip.right -
              spec.pull *
                  math.exp(-since * 13) *
                  math.cos(since * math.pi * 2 * 2.6)
        : _mix(
            centre.dx - r * 0.35,
            strip.right - spec.pull,
            _easeOut(p / spec.snap),
          );
    final far =
        _mix(
          centre.dx - r * 0.35 - h,
          strip.left,
          _easeInOut((p - 0.16) / 0.6),
        ) -
        spec.sag * pillSwing;
    final y = _mix(centre.dy, strip.center.dy, _easeOut(p / 0.58));
    return RecordDropFrame(
      centre: centre,
      radius: r,
      circleAlpha: 1 - _easeInOut((p - 0.72) / 0.28),
      pill: Rect.fromLTRB(math.min(far, near - h), y - h / 2, near, y + h / 2),
      isApart: isApart,
      waist: isApart
          ? 0
          : math.max(
              0.6,
              h /
                  2 *
                  0.85 *
                  math.pow(1 - math.pow(p / spec.snap, 1.4), 1.2).toDouble(),
            ),
      toSend: _easeInOut((p - 0.6) / 0.4),
      settled: settle,
      entry: isApart
          ? _mix(0.35, 1, _easeOut((p - spec.snap) / (1 - spec.snap)))
          : 0,
    );
  }

  static const double _circleHertz = 5.2;
  static const double _pillHertz = 4.4;

  /// A damped swing from 0, [seconds] after the two parted.
  static double _swing(double seconds, double hertz) => seconds <= 0
      ? 0
      : math.exp(-seconds * 8.5) * math.sin(seconds * math.pi * 2 * hertz);

  /// The middle of the circle.
  final Offset centre;

  /// Its radius.
  final double radius;

  /// Its opacity: at the end the composer's own button takes over.
  final double circleAlpha;

  /// The line as it flows out.
  final Rect pill;

  /// Whether the two have parted: from then on the line draws itself.
  final bool isApart;

  /// Half the thickness of the neck between them at its thinnest.
  final double waist;

  /// How far the recording's colour has become the send button's.
  final double toSend;

  /// How far the circle has become the button.
  final double settled;

  /// How far the line is there, for `RecordStripFrame.at`.
  final double entry;

  /// Whether the two still hang together.
  bool get hasNeck => !isApart;

  /// The neck between the near end of [pill] and the circle; empty once they
  /// have parted.
  Path neck() {
    final path = Path();
    final ar = pill.height / 2;
    final a = Offset(pill.right - ar, pill.center.dy);
    final way = centre.dx - a.dx;
    if (isApart || way <= 0) return path;
    final spread = (1 - (way - ar - radius) / (ar + radius)).clamp(0.15, 1.0);
    final angle = (25 + 45 * spread) * math.pi / 180;
    final cos = math.cos(angle);
    final sin = math.sin(angle);
    final ax = a.dx + ar * cos;
    final bx = centre.dx - radius * cos;
    final mx = (ax + bx) / 2;
    final my = (a.dy + centre.dy) / 2;
    final aTop = a.dy - ar * sin;
    final aLow = a.dy + ar * sin;
    final bTop = centre.dy - radius * sin;
    final bLow = centre.dy + radius * sin;
    final top = my - waist;
    final low = my + waist;
    double near(double from, double to) => _mix(from, to, 0.55);
    double far(double from, double to) => _mix(from, to, 0.3);
    return path
      ..moveTo(ax, aTop)
      ..cubicTo(near(ax, mx), _mix(aTop, top, 0.9), far(mx, ax), top, mx, top)
      ..cubicTo(far(mx, bx), top, near(bx, mx), _mix(bTop, top, 0.9), bx, bTop)
      ..lineTo(bx, bLow)
      ..cubicTo(near(bx, mx), _mix(bLow, low, 0.9), far(mx, bx), low, mx, low)
      ..cubicTo(far(mx, ax), low, near(ax, mx), _mix(aLow, low, 0.9), ax, aLow)
      ..close();
  }
}

/// The button that lets a recording be opened only once, as it is switched.
@immutable
final class RecordOnceFrame {
  /// A frame with every value given.
  const RecordOnceFrame({
    required this.disc,
    required this.discAlpha,
    required this.ring,
    required this.ringAlpha,
    required this.ringTurn,
    required this.grains,
    required this.grainWay,
  });

  /// The frame of [spec], [time] after it was switched on or off.
  factory RecordOnceFrame.at(
    Duration time,
    RecordOnceSpec spec, {
    required bool isOn,
  }) {
    final p = RecordMoment.shareOf(spec.morph, time);
    final q = const Cubic(0.23, 1, 0.32, 1).transform(p);
    final fade = _clamp(p / 0.6);
    final u = RecordMoment.shareOf(spec.grains, time);
    final flies = isOn && spec.grainCount > 0 && u < 1;
    if (!isOn) {
      return RecordOnceFrame(
        disc: fade >= 1 ? 0 : 1 - 0.4 * q,
        discAlpha: 1 - fade,
        ring: 0.7 + 0.3 * q,
        ringAlpha: fade,
        ringTurn: 90 * (1 - q),
        grains: 0,
        grainWay: 0,
      );
    }
    final x = p - 1;
    return RecordOnceFrame(
      disc: 0.55 + 0.45 * (1 + 2.9 * x * x * x + 1.9 * x * x),
      discAlpha: fade,
      ring: 1 - 0.3 * q,
      ringAlpha: 1 - fade,
      ringTurn: 90 * q,
      grains: flies ? (1 - u) * (1 - u) : 0,
      grainWay: flies ? (1 - math.exp(-5 * u)) / (1 - math.exp(-5)) : 0,
    );
  }

  /// The scale of the disc.
  final double disc;

  /// Its opacity.
  final double discAlpha;

  /// The scale of the glyph before it is on the disc.
  final double ring;

  /// The opacity of that glyph.
  final double ringAlpha;

  /// How far it has turned, in degrees.
  final double ringTurn;

  /// The opacity of the grains that fly off.
  final double grains;

  /// How much of their way they have gone.
  final double grainWay;

  /// Where the grain at [index] of [spec] ends, from the middle of the
  /// button.
  static Offset grainEnd(RecordOnceSpec spec, int index) {
    // The same grains every time: nobody sees twelve of them repeat.
    final jitter = math.sin(index * 12.9898) * 43758.5453;
    final dice = jitter - jitter.floorToDouble();
    return Offset.fromDirection(
      2 * math.pi * index / spec.grainCount + (dice - 0.5) * 0.4,
      spec.disc + 7 + 5 * dice,
    );
  }
}
