import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/foundation.dart';

/// One mark of the privacy picture: a beat of the sound that becomes a word.
typedef SpeechPrivacyMark = ({RRect shape, double tint, double opacity});

/// The privacy picture at one moment: the outline of a device, and in it a
/// sound whose beats lie down one after another and become the lines of a
/// text. Nothing crosses the outline.
///
/// | Share of the loop | What is seen |
/// | --- | --- |
/// | 0 to 0.36 | the sound |
/// | 0.36 to 0.62 | its beats become words, from the start to the end |
/// | 0.62 to 0.9 | the text |
/// | 0.9 to 1 | the text goes, and the sound comes back at 0 |
@immutable
final class SpeechPrivacyFrame {
  const SpeechPrivacyFrame._({required this.device, required this.marks});

  /// The picture at [time] of its loop, from 0 to 1, in [size].
  factory SpeechPrivacyFrame.at(double time, Size size) {
    final unit = size.height / _height;
    final device = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: _deviceWidth * unit,
      height: _deviceHeight * unit,
    );
    final opacity = 1 - _part(time, 0.9, 0.97);
    final grows = Curves.easeOutCubic.transform(_part(time, 0, 0.06));
    final marks = <SpeechPrivacyMark>[];
    for (var i = 0; i < _words.length; i++) {
      final from = 0.36 + 0.18 * i / (_words.length - 1);
      final part = _part(time, from, from + 0.08);
      final lies = Curves.easeInOutCubic.transform(part);
      // It shrinks to a dot before it grows into a word, so that it is never
      // a blot.
      final falls = Curves.easeOut.transform(_part(part, 0, 0.5));
      final spreads = Curves.easeOut.transform(_part(part, 0.5, 1));
      final beat = Rect.fromCenter(
        center: Offset((i - (_words.length - 1) / 2) * _beatGap, 0),
        width: _beatWidth,
        height: _beatHeight(time, i) * grows,
      );
      final rect = Rect.fromCenter(
        center: Offset.lerp(beat.center, _words[i].center, lies)!,
        width: lerpDouble(beat.width, _words[i].width, spreads)!,
        height: lerpDouble(beat.height, _words[i].height, falls)!,
      );
      final placed = Rect.fromLTWH(
        device.center.dx + rect.left * unit,
        device.center.dy + rect.top * unit,
        rect.width * unit,
        rect.height * unit,
      );
      marks.add((
        shape: RRect.fromRectAndRadius(
          placed,
          Radius.circular(placed.shortestSide / 2),
        ),
        tint: lies,
        opacity: opacity,
      ));
    }
    return SpeechPrivacyFrame._(
      device: RRect.fromRectAndRadius(device, Radius.circular(18 * unit)),
      marks: marks,
    );
  }

  /// The moment that says the most when nothing moves: the text.
  static const double still = 0.75;

  // In units of a picture 132 tall.
  static const double _height = 132;
  static const double _deviceWidth = 196;
  static const double _deviceHeight = 116;
  static const double _beatGap = 11;
  static const double _beatWidth = 4;

  // The words of the text, from the middle of the device.
  static final List<Rect> _words = _textOf(const [
    [34, 22, 46, 28],
    [26, 52, 30, 20],
    [44, 24, 36],
  ]);

  static List<Rect> _textOf(List<List<double>> lines) {
    const start = -78.0;
    const gap = 8.0;
    const height = 7.0;
    const pitch = 23.0;
    return [
      for (final (line, words) in lines.indexed)
        for (final (at, width) in words.indexed)
          Rect.fromLTWH(
            start + words.take(at).fold(0, (sum, word) => sum + word + gap),
            (line - (lines.length - 1) / 2) * pitch - height / 2,
            width,
            height,
          ),
    ];
  }

  // Two waves that never fall together, so that it reads as a voice.
  static double _beatHeight(double time, int beat) {
    final turn = time * 2 * math.pi;
    final slow = math.sin(turn * 7 + beat * 0.9);
    final quick = math.sin(turn * 11 - beat * 1.7);
    return 30 + 14 * slow + 10 * quick;
  }

  static double _part(double time, double from, double to) =>
      ((time - from) / (to - from)).clamp(0, 1);

  /// The outline of the device.
  final RRect device;

  /// What is in it.
  final List<SpeechPrivacyMark> marks;
}
