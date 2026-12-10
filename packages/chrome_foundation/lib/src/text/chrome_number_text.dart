import 'dart:math' as math;

import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:chrome_foundation/src/motion/chrome_text_roll_timing.dart';
import 'package:flutter/widgets.dart';

/// One character of a [ChromeNumberRoll] as it is drawn at a progress: its
/// [text] at [dx] (from the number's start) and [dy] (from its rest), at
/// [alpha].
@immutable
final class ChromeNumberRollPart {
  /// [text] drawn at ([dx], [dy]) at [alpha].
  const ChromeNumberRollPart(this.text, this.dx, this.dy, this.alpha);

  /// The character.
  final String text;

  /// Where it starts along the line.
  final double dx;

  /// How far it is from its rest, down positive.
  final double dy;

  /// Its opacity, 0 to 1.
  final double alpha;

  @override
  bool operator ==(Object other) =>
      other is ChromeNumberRollPart &&
      other.text == text &&
      (other.dx - dx).abs() < 1e-9 &&
      (other.dy - dy).abs() < 1e-9 &&
      (other.alpha - alpha).abs() < 1e-9;

  @override
  int get hashCode => Object.hash(text, dx, dy, alpha);

  @override
  String toString() => 'Part($text, $dx, $dy, $alpha)';
}

/// A **number roll**, headless: how a number's characters move when it
/// changes from [from] to [to], at a signed progress.
///
/// Characters are matched by position from the start. A character that is
/// the same at its position stays still at full opacity; any other rolls:
/// the old one slides out and fades as the new one slides in from the
/// other side and shows. A number that grows rolls down (the new
/// characters come from above), one that shrinks rolls up; with a [prefix]
/// (a "#" before the number) the rule turns over and the slide is
/// [prefixSlide] instead of the line's height.
///
/// The progress runs from ±1 to 0 ([startProgress]): -1 for a roll down,
/// +1 for a roll up.
///
/// | Progress | Old character | New character |
/// | --- | --- | --- |
/// | -1 → 0 (down) | at `(1 + p) × slide`, opacity `-p` | at `p × slide`, opacity `1 + p`; a new character with no old one rolls only when it is the last |
/// | +1 → 0 (up) | at `(p - 1) × slide`, opacity `p` | at `p × slide`, opacity `1 - p`; a new one with no old one shows still |
/// | 0 | none | at rest, opaque |
///
/// Along the line each position advances by its new character's width (an
/// old one alone, by its width and 1 more), and an old character keeps its
/// own place: it is drawn shifted by the widths the new characters before
/// it lost or gained.
final class ChromeNumberRoll {
  /// The roll from [from] to [to], with the "#" [prefix] or without.
  ChromeNumberRoll({required int from, required int to, this.prefix = false})
    : fromText = '${prefix ? '#' : ''}$from',
      toText = '${prefix ? '#' : ''}$to',
      forward = prefix ? to < from : to > from;

  /// The slide of a roll with the "#" prefix: 4.
  static const double prefixSlide = 4;

  /// How long a roll takes: 150 ms, 180 ms with the prefix.
  static Duration durationOf({required bool prefix}) => prefix
      ? ChromeTextRollTiming.numberPrefixed
      : ChromeTextRollTiming.number;

  /// The easing of a roll's time: accelerating, then decelerating
  /// (`0.5 - cos(πt) / 2`).
  static const Curve curve = _AccelerateDecelerate();

  /// Whether the number carries "#".
  final bool prefix;

  /// The text rolled away from.
  final String fromText;

  /// The text rolled to.
  final String toText;

  /// Whether the roll goes down (the progress starts at -1).
  final bool forward;

  /// The progress a roll starts at: -1 down, +1 up.
  double get startProgress => forward ? -1 : 1;

  /// The characters drawn at [progress], positions measured by [widthOf],
  /// the line [height] tall, the old characters first at each position.
  List<ChromeNumberRollPart> partsAt(
    double progress, {
    required double Function(String text) widthOf,
    required double height,
  }) {
    final slide = prefix ? prefixSlide : height;
    final news = [for (var i = 0; i < toText.length; i++) toText[i]];
    final olds = <String?>[
      for (var i = 0; i < fromText.length; i++)
        i < news.length && fromText[i] == news[i] ? null : fromText[i],
    ];
    final parts = <ChromeNumberRollPart>[];
    final count = math.max(news.length, olds.length);
    var x = 0.0;
    var oldDx = 0.0;
    final p = progress;
    for (var a = 0; a < count; a++) {
      final old = a < olds.length && p != 0 ? olds[a] : null;
      final now = a < news.length ? news[a] : null;
      if (old != null) {
        parts.add(
          ChromeNumberRollPart(
            old,
            x + oldDx,
            p > 0 ? (p - 1) * slide : (1 + p) * slide,
            p.abs(),
          ),
        );
      }
      if (now != null) {
        final rolls = switch (p) {
          > 0 => old != null,
          < 0 => old != null || a == count - 1,
          _ => false,
        };
        parts.add(
          rolls
              ? ChromeNumberRollPart(now, x, p * slide, 1 - p.abs())
              : ChromeNumberRollPart(now, x, 0, 1),
        );
      }
      final oldWidth = a < fromText.length ? widthOf(fromText[a]) : 0.0;
      x += now != null ? widthOf(now) : oldWidth + 1;
      if (now != null && a < fromText.length) {
        oldDx += oldWidth - widthOf(now);
      }
    }
    return parts;
  }
}

/// A number that rolls as it changes, digit by digit ([ChromeNumberRoll]):
/// a count that grows rolls down, one that shrinks rolls up, the digits
/// that stay the same keep still.
///
/// The first build shows [number] at once; a change rolls over 150 ms
/// (180 ms with [prefix]) accelerating then decelerating, scaled by the
/// motion speed in scope. A change mid-roll starts over from the number on
/// screen. Every character is measured and drawn with one text pipeline
/// (the same [style], unscaled by the text scale as the reference's pixel
/// size is not); the box is the new number's width and its line's height,
/// and the old digits may draw past it while they go.
class ChromeNumberText extends StatefulWidget {
  /// [number] in [style], with "#" before it when [prefix].
  const ChromeNumberText({
    required this.number,
    required this.style,
    this.prefix = false,
    this.textScaler = TextScaler.noScaling,
    super.key,
  });

  /// The number.
  final int number;

  /// The text style.
  final TextStyle style;

  /// Whether the number reads "#N" (and rolls the other way, by 4).
  final bool prefix;

  /// How the text scales.
  final TextScaler textScaler;

  @override
  State<ChromeNumberText> createState() => _ChromeNumberTextState();
}

class _ChromeNumberTextState extends State<ChromeNumberText>
    with SingleTickerProviderStateMixin {
  // At rest until a change rolls.
  late final AnimationController _$time = AnimationController(
    vsync: this,
    value: 1,
  );
  late ChromeNumberRoll _$roll = ChromeNumberRoll(
    from: widget.number,
    to: widget.number,
    prefix: widget.prefix,
  );

  @override
  void didUpdateWidget(ChromeNumberText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.number == widget.number &&
        oldWidget.prefix == widget.prefix) {
      return;
    }
    _$roll = ChromeNumberRoll(
      from: oldWidget.number,
      to: widget.number,
      prefix: widget.prefix,
    );
    final speed = ChromeMotionScope.of(context).speed;
    if (speed.isInstant) {
      _$time.value = 1;
      return;
    }
    _$time
      ..duration = speed.scale(
        ChromeNumberRoll.durationOf(prefix: widget.prefix),
      )
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _$time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: _$roll.toText, style: widget.style),
      textDirection: TextDirection.ltr,
      textScaler: widget.textScaler,
      maxLines: 1,
    )..layout();
    final size = Size(painter.width, painter.height);
    painter.dispose();
    return Semantics(
      label: _$roll.toText,
      excludeSemantics: true,
      child: CustomPaint(
        size: size,
        painter: _NumberPainter(
          roll: _$roll,
          time: _$time,
          style: widget.style,
          textScaler: widget.textScaler,
        ),
      ),
    );
  }
}

final class _NumberPainter extends CustomPainter {
  _NumberPainter({
    required this.roll,
    required this.time,
    required this.style,
    required this.textScaler,
  }) : super(repaint: time);

  final ChromeNumberRoll roll;
  final Animation<double> time;
  final TextStyle style;
  final TextScaler textScaler;

  TextPainter _painterOf(String text, {double alpha = 1}) => TextPainter(
    text: TextSpan(
      text: text,
      style: style.copyWith(
        color: (style.color ?? const Color(0xFF000000)).withValues(
          alpha: (style.color?.a ?? 1) * alpha,
        ),
      ),
    ),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
    maxLines: 1,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final progress =
        roll.startProgress * (1 - ChromeNumberRoll.curve.transform(time.value));
    final widths = <String, double>{};
    double widthOf(String text) => widths[text] ??= () {
      final painter = _painterOf(text);
      final width = painter.width;
      painter.dispose();
      return width;
    }();
    for (final part in roll.partsAt(
      progress,
      widthOf: widthOf,
      height: size.height,
    )) {
      if (part.alpha <= 0) continue;
      final painter = _painterOf(part.text, alpha: part.alpha);
      painter
        ..paint(canvas, Offset(part.dx, part.dy))
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_NumberPainter old) =>
      old.roll != roll ||
      old.time != time ||
      old.style != style ||
      old.textScaler != textScaler;
}

final class _AccelerateDecelerate extends Curve {
  const _AccelerateDecelerate();

  @override
  double transformInternal(double t) => 0.5 - math.cos(math.pi * t) / 2;
}
