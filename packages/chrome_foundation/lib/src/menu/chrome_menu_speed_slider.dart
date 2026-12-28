import 'dart:async';

import 'package:chrome_foundation/src/menu/chrome_menu_entry.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_pages.dart';
import 'package:chrome_foundation/src/motion/chrome_menu_timing.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_speed.dart';
import 'package:chrome_foundation/src/text/chrome_rolling_line.dart';
import 'package:chrome_foundation/src/text/chrome_rolling_text.dart';
import 'package:chrome_foundation/src/theme/chrome_theme_scope.dart';
import 'package:chrome_foundation/src/theme/chrome_typography.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Called as a speed slider moves: [isFinal] once the press that moved it
/// has ended (or a tap set it).
typedef ChromeMenuSpeedChanged =
    void Function(double speed, {required bool isFinal});

/// The arithmetic of a menu's **speed slider**: where a speed sits on the
/// track, the stops it snaps to, and how it is written.
abstract final class ChromeMenuSpeed {
  /// The slowest speed of the standard range.
  static const double min = 0.2;

  /// The fastest speed of the standard range.
  static const double max = 3;

  /// The standard range's stops.
  static const List<double> stops = [0.5, 1, 1.5, 2, 2.5];

  /// How near a dragged value snaps to a stop, as a share of the track.
  static const double dragSnap = 0.05;

  /// How near a tapped value snaps to a stop, as a share of the track.
  static const double tapSnap = 0.1;

  /// Where [speed] sits on the standard track, 0 to 1.
  static double valueOf(double speed) =>
      ChromeMenuSpeedRange.standard.valueOf(speed);

  /// The speed at the standard track's position [value].
  static double speedOf(double value) =>
      ChromeMenuSpeedRange.standard.speedOf(value);

  /// [value] snapped to a standard stop within [within] of it.
  static double snap(double value, {double within = dragSnap}) =>
      ChromeMenuSpeedRange.standard.snap(value, within: within);

  /// [speed] as the slider writes it: one decimal, none for a whole number
  /// ("1x", "1.5x").
  static String format(double speed) {
    final tenths = (speed * 10).round();
    final text = tenths % 10 == 0
        ? '${tenths ~/ 10}'
        : '${tenths ~/ 10}.${tenths % 10}';
    return '${text}x';
  }
}

/// The speeds a slider goes over, and the stops on its track.
@immutable
final class ChromeMenuSpeedRange {
  /// From [min] to [max], a drag and a tap snapping to [stops].
  const ChromeMenuSpeedRange({
    this.min = ChromeMenuSpeed.min,
    this.max = ChromeMenuSpeed.max,
    this.stops = ChromeMenuSpeed.stops,
  }) : assert(min < max, 'a range goes up');

  /// From 0.2 to 3.
  static const ChromeMenuSpeedRange standard = ChromeMenuSpeedRange();

  /// The slowest speed.
  final double min;

  /// The fastest speed.
  final double max;

  /// The stops drawn on the track, which a drag or a tap snaps to.
  final List<double> stops;

  /// Where [speed] sits on the track, 0 to 1.
  double valueOf(double speed) => ((speed - min) / (max - min)).clamp(0.0, 1.0);

  /// The speed at track position [value].
  double speedOf(double value) => min + (max - min) * value;

  /// [value] snapped to a stop within [within] of it.
  double snap(double value, {double within = ChromeMenuSpeed.dragSnap}) {
    for (final stop in stops) {
      final at = valueOf(stop);
      if ((value - at).abs() <= within) return at;
    }
    return value.clamp(0.0, 1.0);
  }

  @override
  bool operator ==(Object other) =>
      other is ChromeMenuSpeedRange &&
      other.min == min &&
      other.max == max &&
      listEquals(other.stops, stops);

  @override
  int get hashCode => Object.hash(min, max, Object.hashAll(stops));
}

/// A playback **speed slider** row for a chrome menu: [height] tall, the
/// whole row its track, filled from the start to the speed in the accent
/// (light toward 1x, full from 2x), with thin ticks at the stops, [label] at
/// the start and the speed at the end in bold, white over the fill.
///
/// A drag moves the value by the finger's travel over the row's width (it
/// does not jump to the finger) and snaps to a stop near it; a quick tap
/// sets the speed under the finger, snapping more loosely. A speed given
/// from outside slides to its place. The speed's words roll as they change
/// ([ChromeRollingMotion.quick], [ChromeRollingSplit.characters]: "1.5x"
/// to "2.5x" rolls the first digit; a new speed ends the playing roll).
/// The row keeps the menu open.
class ChromeMenuSpeedSlider extends StatefulWidget {
  /// A slider at [speed] named [label].
  const ChromeMenuSpeedSlider({
    required this.speed,
    required this.label,
    required this.onChanged,
    this.range = ChromeMenuSpeedRange.standard,
    this.writesLabel = true,
    super.key,
  });

  /// The row's height.
  static const double height = 44;

  /// From the row's sides to its words.
  static const double textInset = 20;

  /// A menu row holding a slider at [speed] named [label].
  static ChromeMenuEntry entry({
    required double speed,
    required String label,
    required ChromeMenuSpeedChanged onChanged,
    ChromeMenuSpeedRange range = ChromeMenuSpeedRange.standard,
    bool writesLabel = true,
  }) => ChromeMenuEntry.custom(
    height: height,
    builder: (context, menu) => ChromeMenuSpeedSlider(
      speed: speed,
      label: label,
      onChanged: onChanged,
      range: range,
      writesLabel: writesLabel,
    ),
  );

  /// The speed shown.
  final double speed;

  /// The speeds it goes over.
  final ChromeMenuSpeedRange range;

  /// The words at the start ("Speed").
  final String label;

  /// Whether [label] is written at the start, the speed at the end; else the
  /// speed alone, at the start. A screen reader says both ways.
  final bool writesLabel;

  /// Hears each move.
  final ChromeMenuSpeedChanged onChanged;

  @override
  State<ChromeMenuSpeedSlider> createState() => _ChromeMenuSpeedSliderState();
}

class _ChromeMenuSpeedSliderState extends State<ChromeMenuSpeedSlider>
    with TickerProviderStateMixin {
  late final AnimationController _$value = AnimationController(
    vsync: this,
    value: widget.range.valueOf(widget.speed),
  )..addListener(_rollWords);
  // The speed's words, rolling to the speed the track shows.
  late final ChromeTextRoll _$words = ChromeTextRoll(
    vsync: this,
    text: ChromeMenuSpeed.format(widget.range.speedOf(_$value.value)),
    motion: ChromeRollingMotion.quick,
    restart: true,
  );
  ChromeMotionSpeed _speed = ChromeMotionSpeed.normal;
  double _dragFrom = 0;
  double _dragDx = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _speed = ChromeMotionScope.of(context).speed;
  }

  void _rollWords() => _$words.go(
    ChromeMenuSpeed.format(widget.range.speedOf(_$value.value)),
    speed: _speed,
  );

  @override
  void didUpdateWidget(ChromeMenuSpeedSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = widget.range.valueOf(widget.speed);
    if (oldWidget.speed == widget.speed ||
        (_$value.value - target).abs() < 1e-6) {
      return;
    }
    final settle = ChromeMenuTiming.sliderSettle.withSpeed(
      ChromeMotionScope.of(context).speed,
    );
    unawaited(
      _$value.animateTo(target, duration: settle.duration, curve: settle.curve),
    );
  }

  @override
  void dispose() {
    _$value.dispose();
    _$words.dispose();
    for (final line in _$lines.values) {
      line.dispose();
    }
    super.dispose();
  }

  // The speed's words laid out per colour, kept while the roll's texts hold.
  final Map<Color, ChromeRollingLine> _$lines = {};
  Object? _$linesOf;

  ChromeRollingLine _wordsIn(
    Color color,
    TextStyle style,
    TextDirection direction,
    TextScaler scaler,
  ) {
    final of = (_$words.from, _$words.to, style, direction, scaler);
    if (_$linesOf != of) {
      for (final line in _$lines.values) {
        line.dispose();
      }
      _$lines.clear();
      _$linesOf = of;
    }
    return _$lines[color] ??= ChromeRollingLine(
      from: _$words.from,
      to: _$words.to,
      style: style.copyWith(color: color),
      split: ChromeRollingSplit.characters,
      scaler: scaler,
    );
  }

  double get _width => context.size?.width ?? 1;

  void _report(double value, {required bool isFinal}) {
    _$value.value = value;
    widget.onChanged(widget.range.speedOf(value), isFinal: isFinal);
  }

  void _start(DragStartDetails details) {
    _$value.stop();
    _dragFrom = _$value.value;
    _dragDx = 0;
  }

  void _update(DragUpdateDetails details) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    _dragDx += rtl ? -details.delta.dx : details.delta.dx;
    _report(widget.range.snap(_dragFrom + _dragDx / _width), isFinal: false);
  }

  void _end(DragEndDetails details) => _report(_$value.value, isFinal: true);

  void _tap(TapUpDetails details) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final x = details.localPosition.dx / _width;
    _report(
      widget.range.snap(rtl ? 1 - x : x, within: ChromeMenuSpeed.tapSnap),
      isFinal: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final colors = ChromeMenuScope.colorsOf(context);
    final text = ChromeTypography.of(
      context,
    ).copyWith(fontSize: 14, fontWeight: FontWeight.w600);
    return Semantics(
      slider: true,
      label: widget.label,
      value: ChromeMenuSpeed.format(widget.speed),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: _start,
        onHorizontalDragUpdate: _update,
        onHorizontalDragEnd: _end,
        onTapUp: _tap,
        child: AnimatedBuilder(
          animation: Listenable.merge([_$value, _$words]),
          builder: (context, _) {
            final direction = Directionality.of(context);
            final scaler = MediaQuery.textScalerOf(context);
            final textColor = colors?.text ?? palette.onSurface;
            return CustomPaint(
              size: const Size.fromHeight(ChromeMenuSpeedSlider.height),
              painter: _SpeedPainter(
                range: widget.range,
                value: _$value.value,
                label: widget.writesLabel ? widget.label : null,
                textStyle: text,
                textColor: textColor,
                onFill: palette.onAccent,
                light: Color.lerp(palette.accent, palette.onAccent, 0.35)!,
                full: palette.accent,
                direction: direction,
                scaler: scaler,
                words: _wordsIn(textColor, text, direction, scaler),
                wordsOnFill: _wordsIn(
                  palette.onAccent,
                  text,
                  direction,
                  scaler,
                ),
                roll: _$words.value,
                progress: _$words.progress,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SpeedPainter extends CustomPainter {
  _SpeedPainter({
    required this.range,
    required this.value,
    required this.label,
    required this.textStyle,
    required this.textColor,
    required this.onFill,
    required this.light,
    required this.full,
    required this.direction,
    required this.scaler,
    required this.words,
    required this.wordsOnFill,
    required this.roll,
    required this.progress,
  });

  final ChromeMenuSpeedRange range;
  final double value;

  /// The words at the start; null for the speed there.
  final String? label;
  final TextStyle textStyle;
  final Color textColor;
  final Color onFill;
  final Color light;
  final Color full;
  final TextDirection direction;
  final TextScaler scaler;

  /// The speed's words in the text colour and in the colour over the fill.
  final ChromeRollingLine words;
  final ChromeRollingLine wordsOnFill;

  /// How far the words' roll is, eased.
  final double roll;

  /// How far the words' roll is, linearly.
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rtl = direction == TextDirection.rtl;
    final speed = range.speedOf(value);
    final fillColor = Color.lerp(light, full, (speed - 1).clamp(0.0, 1.0))!;
    final fillWidth = size.width * value;
    final fill = rtl
        ? Rect.fromLTWH(size.width - fillWidth, 0, fillWidth, size.height)
        : Rect.fromLTWH(0, 0, fillWidth, size.height);
    canvas.drawRect(fill, Paint()..color = fillColor);

    final tick = Paint()..color = const Color(0x33FFFFFF);
    for (final stop in range.stops) {
      final at = range.valueOf(stop) * size.width;
      final x = rtl ? size.width - at : at;
      canvas.drawRect(Rect.fromLTWH(x - 0.33, 0, 0.66, size.height), tick);
    }

    void words(String text, {required bool atStart}) {
      TextPainter painterOf(Color color) => TextPainter(
        text: TextSpan(
          text: text,
          style: textStyle.copyWith(color: color),
        ),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final plain = painterOf(textColor);
      final startEdge = atStart != rtl;
      final left = startEdge
          ? ChromeMenuSpeedSlider.textInset
          : size.width - ChromeMenuSpeedSlider.textInset - plain.width;
      final at = Offset(left, (size.height - plain.height) / 2);
      plain.paint(canvas, at);
      plain.dispose();
      // Over the fill the words are drawn again in the fill's own colour.
      canvas
        ..save()
        ..clipRect(fill);
      final over = painterOf(onFill)..paint(canvas, at);
      over.dispose();
      canvas.restore();
    }

    if (label case final label?) words(label, atStart: true);

    // The speed at its edge, rolling as it changes: the end, or the start
    // where there is no label.
    final atLeft = rtl == (label != null);
    final width = this.words.sizeAt(roll).width;
    final left = atLeft
        ? ChromeMenuSpeedSlider.textInset
        : size.width - ChromeMenuSpeedSlider.textInset - width;
    final bounds =
        Offset(left, (size.height - this.words.height) / 2) &
        this.words.sizeAt(roll);
    final align = atLeft ? ChromeRollingAlign.left : ChromeRollingAlign.right;
    this.words.paint(
      canvas,
      bounds,
      progress,
      motion: ChromeRollingMotion.quick,
      align: align,
    );
    canvas
      ..save()
      ..clipRect(fill);
    wordsOnFill.paint(
      canvas,
      bounds,
      progress,
      motion: ChromeRollingMotion.quick,
      align: align,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SpeedPainter oldDelegate) =>
      oldDelegate.range != range ||
      oldDelegate.value != value ||
      oldDelegate.roll != roll ||
      oldDelegate.progress != progress ||
      !identical(oldDelegate.words, words) ||
      oldDelegate.label != label ||
      oldDelegate.textColor != textColor ||
      oldDelegate.full != full ||
      oldDelegate.direction != direction;
}
