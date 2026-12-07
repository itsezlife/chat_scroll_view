import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_speed.dart';
import 'package:chrome_foundation/src/motion/chrome_text_roll_timing.dart';
import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:flutter/widgets.dart';

/// The parts a **rolling text** rolls by: each character, or each word.
enum ChromeRollingSplit {
  /// Character by character: "1.5x" to "2.5x" rolls the "1" alone.
  characters,

  /// Word by word: "3 messages" to "4 messages" rolls the number alone.
  words,
}

/// How a **rolling text** moves: the roll's duration and curve, and how far
/// a part that comes or goes travels, as a fraction of the font size.
@immutable
final class ChromeRollingMotion {
  /// A roll over [spec] moving parts [distance] font sizes.
  const ChromeRollingMotion(this.spec, {this.distance = 0.3});

  /// The roll a changing label plays: 320 ms ease out quint, parts moving
  /// 0.3 of the font size.
  static const ChromeRollingMotion standard = ChromeRollingMotion(
    ChromeTextRollTiming.standard,
  );

  /// The quicker roll of a value that changes as a control moves (a speed
  /// slider's): 165 ms ease out quint, 0.3 of the font size.
  static const ChromeRollingMotion quick = ChromeRollingMotion(
    ChromeTextRollTiming.quick,
  );

  /// The roll's duration and curve.
  final MotionSpec spec;

  /// How far a part that comes or goes moves, in font sizes.
  final double distance;

  @override
  bool operator ==(Object other) =>
      other is ChromeRollingMotion &&
      other.spec == spec &&
      other.distance == distance;

  @override
  int get hashCode => Object.hash(spec, distance);
}

/// The clock of a **rolling text**: the text it rolls from, the text it
/// rolls to, and how far the roll is.
///
/// [go] starts a roll from the text shown. A text asked for while a roll
/// plays waits for it to end, then rolls from where it ended; a later one
/// replaces a waiting one, so a value that changes every frame (a slider's)
/// rolls through the values it settles on rather than restarting each
/// frame. The roll always moves down: a part that goes drops and fades, a
/// part that comes drops in from above.
///
/// A [ChromeRollingText] keeps one; a painter that draws a rolling value
/// among other things keeps its own and paints a [ChromeRollingLine] at
/// [value].
final class ChromeTextRoll extends ChangeNotifier {
  /// A roll showing [text], playing [motion] on [vsync]'s ticks.
  ChromeTextRoll({
    required TickerProvider vsync,
    required String text,
    this.motion = ChromeRollingMotion.standard,
  }) : _from = text,
       _to = text {
    _$clock = AnimationController(vsync: vsync)
      ..addListener(notifyListeners)
      ..addStatusListener(_onStatus);
  }

  /// How the roll moves.
  ChromeRollingMotion motion;

  late final AnimationController _$clock;
  String _from;
  String _to;
  String? _$waiting;
  ChromeMotionSpeed _speed = ChromeMotionSpeed.normal;

  /// The text the roll leaves.
  String get from => _from;

  /// The text the roll reaches; the text shown once it has.
  String get to => _to;

  /// Whether a roll plays.
  bool get isRolling => _$clock.isAnimating;

  /// How far the roll is, eased: 0 shows [from], 1 shows [to].
  double get value =>
      _$clock.isAnimating ? motion.spec.curve.transform(_$clock.value) : 1;

  /// Rolls to [text] at [speed] (the motion scope's): now, or once the roll
  /// playing ends. Nothing when it is the text shown and none waits.
  void go(String text, {ChromeMotionSpeed speed = ChromeMotionSpeed.normal}) {
    _speed = speed;
    if (_$clock.isAnimating) {
      _$waiting = text == _to ? null : text;
      return;
    }
    _start(text);
  }

  void _start(String text) {
    if (text == _to) return;
    _from = _to;
    _to = text;
    final duration = _speed.scale(motion.spec.duration);
    if (duration == Duration.zero) {
      _$clock.value = 1;
      notifyListeners();
      return;
    }
    _$clock
      ..duration = duration
      ..forward(from: 0);
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    final waiting = _$waiting;
    _$waiting = null;
    if (waiting != null) _start(waiting);
  }

  @override
  void dispose() {
    _$clock.dispose();
    super.dispose();
  }
}

/// The two texts of one roll laid out part by part: what a
/// [ChromeRollingText] paints, and what a painter that draws a rolling value
/// among other things paints itself.
///
/// The parts are matched from the end: the part at the same place from the
/// end of both texts that is the same stays, sliding to its new place; the
/// others roll (the old one drops and fades, the new one drops in and fades
/// in). The line is as wide as the text, its width moving with the roll.
///
/// Each part is measured and painted by one text painter, so the line never
/// shifts between the two. [dispose] releases them.
final class ChromeRollingLine {
  /// The roll from [from] to [to] in [style], split by [split].
  ChromeRollingLine({
    required String from,
    required String to,
    required TextStyle style,
    required TextDirection direction,
    this.split = ChromeRollingSplit.characters,
    TextScaler scaler = TextScaler.noScaling,
  }) : _fontSize = style.fontSize ?? 14 {
    TextPainter layout(String text) => TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final space = layout(' ');
    _gap = split == ChromeRollingSplit.words ? space.width : 0;
    height = space.height;
    space.dispose();
    final oldParts = _partsOf(from);
    final newParts = _partsOf(to);
    old = [for (final part in oldParts) layout(part)];
    now = [for (final part in newParts) layout(part)];
    for (final painter in [...old, ...now]) {
      height = math.max(height, painter.height);
    }
    stays = [
      for (var i = 0; i < now.length; i++)
        switch (old.length - now.length + i) {
          final j when j >= 0 && oldParts[j] == newParts[i] => j,
          _ => -1,
        },
    ];
    _oldX = _offsets(old);
    _nowX = _offsets(now);
  }

  /// How the texts are split.
  final ChromeRollingSplit split;

  /// The old text's parts, laid out.
  late final List<TextPainter> old;

  /// The new text's parts, laid out.
  late final List<TextPainter> now;

  /// For each new part, the old part that stays as it (its index in
  /// [old]), or -1 for a part that rolls in.
  late final List<int> stays;

  /// The line's height: its tallest part.
  late double height;

  final double _fontSize;
  double _gap = 0;
  late final List<double> _oldX;
  late final List<double> _nowX;

  List<String> _partsOf(String text) => switch (split) {
    _ when text.isEmpty => const [],
    ChromeRollingSplit.characters => text.characters.toList(),
    ChromeRollingSplit.words => text.split(' '),
  };

  List<double> _offsets(List<TextPainter> parts) {
    final offsets = <double>[];
    var x = 0.0;
    for (final part in parts) {
      offsets.add(x);
      x += part.width + _gap;
    }
    return offsets;
  }

  double _widthOf(List<TextPainter> parts, List<double> offsets) =>
      parts.isEmpty ? 0 : offsets.last + parts.last.width;

  /// The old text's width.
  double get fromWidth => _widthOf(old, _oldX);

  /// The new text's width.
  double get toWidth => _widthOf(now, _nowX);

  /// The line's size at [t] (0 the old text, 1 the new).
  Size sizeAt(double t) => Size(lerpDouble(fromWidth, toWidth, t)!, height);

  /// Paints the line at [t] with its top start corner at [origin]; a part
  /// that comes or goes moves [distance] font sizes. With [alignEnd] the
  /// line stays on its end edge at [origin] plus its width at [t] (a value
  /// at a row's end), otherwise on its start.
  ///
  /// Parts are laid out left to right; under a right-to-left direction
  /// the host passes the line's left edge, as for any text it paints.
  void paint(
    Canvas canvas,
    Offset origin,
    double t, {
    double distance = 0.3,
    bool alignEnd = false,
  }) {
    final move = distance * _fontSize;
    final width = sizeAt(t).width;
    // Each text sits on its own edge: at the start both start at 0; at the
    // end each ends where the line ends.
    final oldShift = alignEnd ? width - fromWidth : 0.0;
    final nowShift = alignEnd ? width - toWidth : 0.0;
    double top(TextPainter part) => (height - part.height) / 2;
    final stayed = {for (final j in stays) j};
    for (var j = 0; j < old.length; j++) {
      if (stayed.contains(j) || t >= 1) continue;
      _faded(
        canvas,
        old[j],
        origin + Offset(_oldX[j] + oldShift, top(old[j]) + move * t),
        1 - t,
      );
    }
    for (var i = 0; i < now.length; i++) {
      final j = stays[i];
      if (j >= 0) {
        final x = lerpDouble(_oldX[j] + oldShift, _nowX[i] + nowShift, t)!;
        now[i].paint(canvas, origin + Offset(x, top(now[i])));
        continue;
      }
      _faded(
        canvas,
        now[i],
        origin + Offset(_nowX[i] + nowShift, top(now[i]) - move * (1 - t)),
        t,
      );
    }
  }

  static void _faded(Canvas canvas, TextPainter part, Offset at, double alpha) {
    if (alpha <= 0) return;
    if (alpha >= 1) {
      part.paint(canvas, at);
      return;
    }
    canvas.saveLayer(
      (at & part.size).inflate(2),
      Paint()..color = Color.fromRGBO(0, 0, 0, alpha),
    );
    part.paint(canvas, at);
    canvas.restore();
  }

  /// Releases the text painters.
  void dispose() {
    for (final painter in [...old, ...now]) {
      painter.dispose();
    }
  }
}

/// One line of text whose changed parts roll as it changes: the parts the
/// old and the new text share at the same place from their end stay
/// (sliding to their new place), the others slide down as they fade out,
/// the new ones coming down from above as they fade in. Split by
/// [ChromeRollingSplit.words], "3 messages" to "4 messages" rolls the number
/// alone and "1 message" to "2 messages" both words; split by characters,
/// "1.5x" to "2.5x" rolls the first digit alone.
///
/// The roll always moves down, by [motion]'s distance, over its spec (its
/// duration scaled by the motion scope's speed). A change that lands while
/// a roll plays waits for it ([ChromeTextRoll]). The box is as wide as the
/// line, its width moving with the roll; [alignEnd] keeps the parts on the
/// box's end edge as it does (a value at the end of a row).
class ChromeRollingText extends StatefulWidget {
  /// [text] in [style].
  const ChromeRollingText({
    required this.text,
    required this.style,
    this.motion = ChromeRollingMotion.standard,
    this.split = ChromeRollingSplit.characters,
    this.alignEnd = false,
    super.key,
  });

  /// The text shown.
  final String text;

  /// Its style.
  final TextStyle style;

  /// How it rolls.
  final ChromeRollingMotion motion;

  /// The parts it rolls by.
  final ChromeRollingSplit split;

  /// Whether the parts keep to the box's end edge as its width moves.
  final bool alignEnd;

  @override
  State<ChromeRollingText> createState() => _ChromeRollingTextState();
}

class _ChromeRollingTextState extends State<ChromeRollingText>
    with SingleTickerProviderStateMixin {
  late final ChromeTextRoll _$roll = ChromeTextRoll(
    vsync: this,
    text: widget.text,
    motion: widget.motion,
  );

  // The laid-out parts of the roll, kept while what they were laid out from
  // holds: a frame of the roll repaints them, never lays them out again.
  ChromeRollingLine? _$line;
  Object? _$lineOf;

  @override
  void didUpdateWidget(ChromeRollingText oldWidget) {
    super.didUpdateWidget(oldWidget);
    _$roll
      ..motion = widget.motion
      ..go(widget.text, speed: ChromeMotionScope.of(context).speed);
  }

  @override
  void dispose() {
    _$line?.dispose();
    _$roll.dispose();
    super.dispose();
  }

  ChromeRollingLine _lineFor(TextScaler scaler, TextDirection direction) {
    final of = (
      _$roll.from,
      _$roll.to,
      widget.style,
      widget.split,
      scaler,
      direction,
    );
    if (_$line case final line? when _$lineOf == of) return line;
    _$line?.dispose();
    _$lineOf = of;
    return _$line = ChromeRollingLine(
      from: _$roll.from,
      to: _$roll.to,
      style: widget.style,
      direction: direction,
      split: widget.split,
      scaler: scaler,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaler =
        MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final direction = Directionality.of(context);
    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: ListenableBuilder(
        listenable: _$roll,
        builder: (context, _) {
          final t = _$roll.value;
          final line = _lineFor(scaler, direction);
          return CustomPaint(
            size: line.sizeAt(t),
            painter: _RollPainter(
              line: line,
              t: t,
              distance: widget.motion.distance,
              alignEnd: widget.alignEnd,
            ),
          );
        },
      ),
    );
  }
}

class _RollPainter extends CustomPainter {
  _RollPainter({
    required this.line,
    required this.t,
    required this.distance,
    required this.alignEnd,
  });

  final ChromeRollingLine line;
  final double t;
  final double distance;
  final bool alignEnd;

  @override
  void paint(Canvas canvas, Size size) => line.paint(
    canvas,
    Offset.zero,
    t,
    distance: distance,
    alignEnd: alignEnd,
  );

  @override
  bool shouldRepaint(_RollPainter oldDelegate) =>
      !identical(oldDelegate.line, line) ||
      oldDelegate.t != t ||
      oldDelegate.distance != distance ||
      oldDelegate.alignEnd != alignEnd;
}
