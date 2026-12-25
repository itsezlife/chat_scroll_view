import 'dart:math' as math;

import 'package:chrome_foundation/src/counter/chrome_counter_roll.dart';
import 'package:chrome_foundation/src/motion/chrome_counter_motion.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Where a [ChromeCounterBadge]'s pill stands in its box while its width
/// changes.
enum ChromeCounterAnchor {
  /// At the box's start edge: the pill grows towards the end.
  start,

  /// Centred.
  center,

  /// At the box's end edge: the pill grows towards the start.
  end,
}

/// A **counter badge**: a pill of [height] holding [count], that rolls as
/// the count changes ([ChromeCounterRoll] under [motion]).
///
/// The box is the pill's width for the count it ends on (for the count it
/// leaves while it scales out), so the room the counter takes changes at
/// once; the drawn pill lerps from [anchor] and may draw past the box while
/// it moves. Given a wider box (a host's tight constraints), the pill stands
/// at [anchor] in it. The counter stays mounted with no count until its
/// scale out ends, then takes no room. Every text is measured and drawn by
/// one [TextPainter] pipeline (the same style and scale).
///
/// A [subject] names what the counter counts for (a list row's chat): a new
/// subject shows its count at once, and so does a change within the
/// motion's `rebindQuiet` after the counter was built or rebound. Under
/// instant motion speed every change shows at once.
///
/// It draws only: the host says what it means to assistive technology.
class ChromeCounterBadge extends StatefulWidget {
  /// A badge of [count] (none at 0, a pill with no number for a [dot]) in
  /// [textStyle] on [fill].
  const ChromeCounterBadge({
    required this.count,
    required this.fill,
    required this.textStyle,
    this.dot = false,
    this.format,
    this.height = 20.666,
    this.padding = 6.333,
    this.minTextWidth = 8,
    this.motion = ChromeCounterMotion.dialogRow,
    this.anchor = ChromeCounterAnchor.end,
    this.subject,
    this.textScaler = TextScaler.noScaling,
    super.key,
  });

  /// The count; 0 or less for none.
  final int count;

  /// Whether a pill with no number shows while [count] is 0.
  final bool dot;

  /// How a count above 0 is written (`1.2K`); its digits when null.
  final String Function(int count)? format;

  /// The pill's colour.
  final Color fill;

  /// The digits' style.
  final TextStyle textStyle;

  /// The pill's height; its ends are round.
  final double height;

  /// The room each side of the digits.
  final double padding;

  /// The narrowest the digits' slot gets: one digit's pill is a circle.
  final double minTextWidth;

  /// How it rolls.
  final ChromeCounterMotion motion;

  /// Where the pill stands while its width changes.
  final ChromeCounterAnchor anchor;

  /// What the count is of; a change shows the new count at once.
  final Object? subject;

  /// How the digits scale. None by default: a pill of a fixed height would
  /// burst under a large text scale.
  final TextScaler textScaler;

  @override
  State<ChromeCounterBadge> createState() => _ChromeCounterBadgeState();
}

class _ChromeCounterBadgeState extends State<ChromeCounterBadge>
    with SingleTickerProviderStateMixin {
  // At rest until a change rolls.
  late final AnimationController _$time = AnimationController(
    vsync: this,
    value: 1,
  )..addStatusListener(_onStatus);

  late ChromeCounterRoll _$roll = ChromeCounterRoll.rest(
    _textOf(widget),
    motion: widget.motion,
  );

  // When the counter was built for its subject, on the frame clock.
  Duration _$boundAt = _frameStamp;

  bool _$mounting = true;

  final Map<String, double> _$slots = {};

  static Duration get _frameStamp =>
      SchedulerBinding.instance.currentSystemFrameTimeStamp;

  static String? _textOf(ChromeCounterBadge widget) => switch (widget) {
    ChromeCounterBadge(:final format?, :final count) when count > 0 => format(
      count,
    ),
    _ => ChromeCounterRoll.textOf(widget.count, dot: widget.dot),
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_$mounting) return;
    _$mounting = false;
    final text = _textOf(widget);
    if (widget.motion.appearOnMount && text != null) {
      _roll(ChromeCounterRoll(null, text, motion: widget.motion));
    }
  }

  @override
  void didUpdateWidget(ChromeCounterBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.textStyle != widget.textStyle ||
        oldWidget.minTextWidth != widget.minTextWidth ||
        oldWidget.textScaler != widget.textScaler) {
      _$slots.clear();
    }
    final text = _textOf(widget);
    if (oldWidget.subject != widget.subject) {
      _$boundAt = _frameStamp;
      _settle(text);
      return;
    }
    if (text == _$roll.to) return;
    if (_frameStamp - _$boundAt < widget.motion.rebindQuiet) {
      _settle(text);
      return;
    }
    _roll(
      ChromeCounterRoll(
        _$roll.to,
        text,
        motion: widget.motion,
        change: widget.count - oldWidget.count,
      ),
    );
  }

  void _roll(ChromeCounterRoll roll) {
    final speed = ChromeMotionScope.of(context).speed;
    final spec = roll.spec;
    if (spec == null || speed.isInstant) {
      _settle(roll.to);
      return;
    }
    _$roll = roll;
    _$time
      ..duration = speed.scale(spec.duration)
      ..forward(from: 0);
  }

  // The roll first: stopping the time mid-roll completes it, and the status
  // listener must see a roll at rest.
  void _settle(String? text) {
    _$roll = ChromeCounterRoll.rest(text, motion: widget.motion);
    _$time.value = 1;
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (_$roll.phase == ChromeCounterPhase.rest) return;
    // Settled: a counter that scaled out takes no room any more.
    setState(() => _settle(_$roll.to));
  }

  @override
  void dispose() {
    _$time.dispose();
    super.dispose();
  }

  TextPainter _painterOf(InlineSpan span) => TextPainter(
    text: span,
    textDirection: TextDirection.ltr,
    textScaler: widget.textScaler,
    maxLines: 1,
  )..layout();

  double _slotOf(String text) => _$slots[text] ??= () {
    final painter = _painterOf(TextSpan(text: text, style: widget.textStyle));
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return math.max(widget.minTextWidth, width);
  }();

  @override
  Widget build(BuildContext context) {
    final box = switch (_$roll.boxText) {
      final text? => Size(_slotOf(text) + widget.padding * 2, widget.height),
      null => Size.zero,
    };
    return CustomPaint(
      size: box,
      painter: _CounterPainter(
        roll: _$roll,
        time: _$time,
        slotOf: _slotOf,
        painterOf: _painterOf,
        fill: widget.fill,
        textStyle: widget.textStyle,
        height: widget.height,
        padding: widget.padding,
        anchor: widget.anchor,
        direction: Directionality.of(context),
      ),
    );
  }
}

final class _CounterPainter extends CustomPainter {
  _CounterPainter({
    required this.roll,
    required this.time,
    required this.slotOf,
    required this.painterOf,
    required this.fill,
    required this.textStyle,
    required this.height,
    required this.padding,
    required this.anchor,
    required this.direction,
  }) : super(repaint: time);

  final ChromeCounterRoll roll;
  final Animation<double> time;
  final double Function(String text) slotOf;
  final TextPainter Function(InlineSpan span) painterOf;
  final Color fill;
  final TextStyle textStyle;
  final double height;
  final double padding;
  final ChromeCounterAnchor anchor;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = roll.frameAt(time.value, slotOf: slotOf);
    if (!frame.visible || frame.scale <= 0) return;
    final width = frame.slot + padding * 2;
    final ltr = direction == TextDirection.ltr;
    final left = switch (anchor) {
      ChromeCounterAnchor.center => (size.width - width) / 2,
      ChromeCounterAnchor.start => ltr ? 0.0 : size.width - width,
      ChromeCounterAnchor.end => ltr ? size.width - width : 0.0,
    };
    final pill = Rect.fromLTWH(left, (size.height - height) / 2, width, height);
    final shape = RRect.fromRectAndRadius(pill, Radius.circular(height / 2));
    canvas.save();
    if (frame.scale != 1) {
      canvas
        ..translate(pill.center.dx, pill.center.dy)
        ..scale(frame.scale)
        ..translate(-pill.center.dx, -pill.center.dy);
    }
    canvas.drawRRect(shape, Paint()..color = fill);
    if (roll.motion.clip) canvas.clipRRect(shape);
    for (final layer in frame.layers) {
      if (layer.alpha <= 0) continue;
      final painter = painterOf(_spanOf(layer));
      painter
        ..paint(
          canvas,
          Offset(
            pill.left + padding + (frame.slot - painter.width) / 2,
            pill.top + (height - painter.height) / 2 + layer.dy,
          ),
        )
        ..dispose();
    }
    canvas.restore();
  }

  // A hidden character keeps its room in a transparent ink, so the layers
  // of a replace line up digit for digit.
  InlineSpan _spanOf(ChromeCounterLayer layer) {
    final color = textStyle.color ?? const Color(0xFFFFFFFF);
    final ink = textStyle.copyWith(
      color: color.withValues(alpha: color.a * layer.alpha.clamp(0.0, 1.0)),
    );
    if (layer.shown == null) return TextSpan(text: layer.text, style: ink);
    final clear = textStyle.copyWith(color: const Color(0x00000000));
    return TextSpan(
      children: [
        for (var i = 0; i < layer.text.length; i++)
          TextSpan(text: layer.text[i], style: layer.shows(i) ? ink : clear),
      ],
    );
  }

  @override
  bool shouldRepaint(_CounterPainter old) =>
      old.roll != roll ||
      old.time != time ||
      old.fill != fill ||
      old.textStyle != textStyle ||
      old.height != height ||
      old.padding != padding ||
      old.anchor != anchor ||
      old.direction != direction;
}
