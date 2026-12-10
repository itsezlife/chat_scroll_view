import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_speed.dart';
import 'package:chrome_foundation/src/text/chrome_rolling_line.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The clock of a **rolling text**: the text it rolls from, the text it
/// rolls to, and how far the roll is.
///
/// [go] starts a roll from the text shown. A text asked for while a roll
/// plays waits for it to end, then rolls from there; a later one replaces
/// a waiting one, and the text the roll is going to changes nothing. With
/// [restart] a new text instead ends the playing roll at once and rolls
/// from its end (a value that changes as a control moves).
///
/// A [ChromeRollingText] keeps one; a painter that draws a rolling value
/// among other things keeps its own and paints a [ChromeRollingLine] at
/// [progress].
final class ChromeTextRoll extends ChangeNotifier {
  /// A roll showing [text], playing [motion] on [vsync]'s ticks.
  ChromeTextRoll({
    required TickerProvider vsync,
    required String text,
    this.motion = ChromeRollingMotion.standard,
    this.restart = false,
  }) : _from = text,
       _to = text {
    _$clock = AnimationController(vsync: vsync, value: 1)
      ..addListener(notifyListeners)
      ..addStatusListener(_onStatus);
  }

  /// How the roll moves.
  ChromeRollingMotion motion;

  /// Whether a new text ends the playing roll rather than waiting for it.
  bool restart;

  late final AnimationController _$clock;
  String _from;
  String _to;
  bool _moveDown = true;
  (String, bool)? _$waiting;
  ChromeMotionSpeed _speed = ChromeMotionSpeed.normal;

  /// The text the roll leaves.
  String get from => _from;

  /// The text the roll reaches; the text shown once it has.
  String get to => _to;

  /// Which way the parts travel ([ChromeRollingLine.paint]).
  bool get moveDown => _moveDown;

  /// Whether a roll plays.
  bool get isRolling => _$clock.isAnimating;

  /// How far the roll is, linearly: 0 shows [from], 1 shows [to].
  double get progress => _$clock.value;

  /// How far the roll is, eased by the motion's curve: what the line's
  /// width follows.
  double get value => progress >= 1 ? 1 : motion.spec.curve.transform(progress);

  /// Shows [text]: rolling to it at [speed] (the motion scope's), its parts
  /// travelling down or, against [moveDown], up; or at once when not
  /// [animated], dropping any roll and any waiting text.
  void go(
    String text, {
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    bool animated = true,
    bool moveDown = true,
  }) {
    _speed = speed;
    if (!animated) {
      _$waiting = null;
      _$clock.stop();
      _from = _to = text;
      _$clock.value = 1;
      notifyListeners();
      return;
    }
    if (text == _to) return;
    if (_$clock.isAnimating) {
      if (!restart) {
        _$waiting = (text, moveDown);
        return;
      }
      _$clock.stop();
    }
    _start(text, moveDown);
  }

  void _start(String text, bool moveDown) {
    if (text == _to) return;
    _from = _to;
    _to = text;
    _moveDown = moveDown;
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
    if (_$waiting case (final text, final moveDown)) {
      _$waiting = null;
      _start(text, moveDown);
    }
  }

  @override
  void dispose() {
    _$clock.dispose();
    super.dispose();
  }
}

/// One line of text whose changed parts roll as it changes.
///
/// [split] decides which parts stay and which roll
/// ([ChromeRollingSplit.words] for a count, "4 messages" to "3 messages"
/// rolling the number alone; [ChromeRollingSplit.characters] for a number
/// or a value). A kept part slides to its new place; a part that goes
/// moves down by [motion]'s distance as it fades out, the new one coming
/// down from as far above as it fades in. A change that lands while a roll
/// plays waits for it ([ChromeTextRoll]), or ends it under [restart].
///
/// The box is as wide as the line (its width moving with the roll) up to
/// the room it is given, and as tall as the text; [align] places the parts
/// in it. A part that would pass [layoutWidth] (the room, by default) is
/// cut with an ellipsis; with [fadeOverflow] what passes the room's end,
/// less [fadeInset], fades out over its last 16 pixels instead of showing.
class ChromeRollingText extends StatefulWidget {
  /// [text] in [style].
  const ChromeRollingText({
    required this.text,
    required this.style,
    this.motion = ChromeRollingMotion.standard,
    this.split = ChromeRollingSplit.plain,
    this.align = ChromeRollingAlign.natural,
    this.animate = true,
    this.restart = false,
    this.layoutWidth,
    this.fadeOverflow = false,
    this.fadeInset = 0,
    super.key,
  });

  /// The text shown.
  final String text;

  /// Its style.
  final TextStyle style;

  /// How it rolls.
  final ChromeRollingMotion motion;

  /// Which parts stay and which roll.
  final ChromeRollingSplit split;

  /// Where the parts sit in the box.
  final ChromeRollingAlign align;

  /// Whether a change rolls; otherwise the new text shows at once.
  final bool animate;

  /// Whether a change ends a playing roll rather than waiting for it.
  final bool restart;

  /// The width a part is cut at, less the parts before it; the room the
  /// box is given when null.
  final double? layoutWidth;

  /// Whether what passes the room's end fades out rather than showing.
  final bool fadeOverflow;

  /// How far before the room's end the fade ends.
  final double fadeInset;

  @override
  State<ChromeRollingText> createState() => _ChromeRollingTextState();
}

class _ChromeRollingTextState extends State<ChromeRollingText>
    with SingleTickerProviderStateMixin {
  late final ChromeTextRoll _$roll = ChromeTextRoll(
    vsync: this,
    text: widget.text,
    motion: widget.motion,
    restart: widget.restart,
  );

  @override
  void didUpdateWidget(ChromeRollingText oldWidget) {
    super.didUpdateWidget(oldWidget);
    _$roll
      ..motion = widget.motion
      ..restart = widget.restart
      ..go(
        widget.text,
        speed: ChromeMotionScope.of(context).speed,
        animated: widget.animate,
      );
  }

  @override
  void dispose() {
    _$roll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.text,
    excludeSemantics: true,
    child: _RollingLineBox(
      roll: _$roll,
      style: widget.style,
      scaler: MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
      split: widget.split,
      align: widget.align,
      layoutWidth: widget.layoutWidth,
      fadeOverflow: widget.fadeOverflow,
      fadeInset: widget.fadeInset,
    ),
  );
}

class _RollingLineBox extends LeafRenderObjectWidget {
  const _RollingLineBox({
    required this.roll,
    required this.style,
    required this.scaler,
    required this.split,
    required this.align,
    required this.layoutWidth,
    required this.fadeOverflow,
    required this.fadeInset,
  });

  final ChromeTextRoll roll;
  final TextStyle style;
  final TextScaler scaler;
  final ChromeRollingSplit split;
  final ChromeRollingAlign align;
  final double? layoutWidth;
  final bool fadeOverflow;
  final double fadeInset;

  @override
  _RenderRollingLine createRenderObject(BuildContext context) =>
      _RenderRollingLine(
        roll: roll,
        style: style,
        scaler: scaler,
        split: split,
        align: align,
        layoutWidth: layoutWidth,
        fadeOverflow: fadeOverflow,
        fadeInset: fadeInset,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRollingLine renderObject,
  ) => renderObject
    ..roll = roll
    ..style = style
    ..scaler = scaler
    ..split = split
    ..align = align
    ..layoutWidth = layoutWidth
    ..fadeOverflow = fadeOverflow
    ..fadeInset = fadeInset;
}

/// Lays the roll's line out in the room it is given (its parts are cut at
/// that width) and paints it: the line is laid out again only when its
/// texts, style or room change, a frame of the roll only resizing and
/// repainting it.
class _RenderRollingLine extends RenderBox {
  _RenderRollingLine({
    required ChromeTextRoll roll,
    required TextStyle style,
    required TextScaler scaler,
    required ChromeRollingSplit split,
    required ChromeRollingAlign align,
    required double? layoutWidth,
    required bool fadeOverflow,
    required double fadeInset,
  }) : _roll = roll,
       _style = style,
       _scaler = scaler,
       _split = split,
       _align = align,
       _layoutWidth = layoutWidth,
       _fadeOverflow = fadeOverflow,
       _fadeInset = fadeInset;

  ChromeTextRoll _roll;
  set roll(ChromeTextRoll value) {
    if (identical(value, _roll)) return;
    if (attached) _roll.removeListener(markNeedsLayout);
    _roll = value;
    if (attached) _roll.addListener(markNeedsLayout);
    markNeedsLayout();
  }

  TextStyle _style;
  set style(TextStyle value) {
    if (value == _style) return;
    _style = value;
    markNeedsLayout();
  }

  TextScaler _scaler;
  set scaler(TextScaler value) {
    if (value == _scaler) return;
    _scaler = value;
    markNeedsLayout();
  }

  ChromeRollingSplit _split;
  set split(ChromeRollingSplit value) {
    if (value == _split) return;
    _split = value;
    markNeedsLayout();
  }

  ChromeRollingAlign _align;
  set align(ChromeRollingAlign value) {
    if (value == _align) return;
    _align = value;
    markNeedsPaint();
  }

  double? _layoutWidth;
  set layoutWidth(double? value) {
    if (value == _layoutWidth) return;
    _layoutWidth = value;
    markNeedsLayout();
  }

  bool _fadeOverflow;
  set fadeOverflow(bool value) {
    if (value == _fadeOverflow) return;
    _fadeOverflow = value;
    markNeedsPaint();
  }

  double _fadeInset;
  set fadeInset(double value) {
    if (value == _fadeInset) return;
    _fadeInset = value;
    markNeedsPaint();
  }

  ChromeRollingLine? _$line;
  Object? _$lineOf;
  double _room = double.infinity;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _roll.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _roll.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void dispose() {
    _$line?.dispose();
    super.dispose();
  }

  ChromeRollingLine _lineFor(double width) {
    final of = (_roll.from, _roll.to, _style, _scaler, _split, width);
    if (_$line case final line? when _$lineOf == of) return line;
    _$line?.dispose();
    _$lineOf = of;
    return _$line = ChromeRollingLine(
      from: _roll.from,
      to: _roll.to,
      style: _style,
      split: _split,
      scaler: _scaler,
      maxWidth: width,
    );
  }

  @override
  void performLayout() {
    _room = constraints.maxWidth;
    final line = _lineFor(_layoutWidth ?? _room);
    size = constraints.constrain(line.sizeAt(_roll.value));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final line = ChromeRollingLine(
      from: _roll.from,
      to: _roll.to,
      style: _style,
      split: _split,
      scaler: _scaler,
      maxWidth: _layoutWidth ?? constraints.maxWidth,
    );
    final size = constraints.constrain(line.sizeAt(_roll.value));
    line.dispose();
    return size;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final line = _$line;
    if (line == null) return;
    line.paint(
      context.canvas,
      offset & size,
      _roll.progress,
      motion: _roll.motion,
      align: _align,
      moveDown: _roll.moveDown,
      fadeRight: _fadeOverflow && _room.isFinite
          ? offset.dx + _room - _fadeInset
          : null,
    );
  }
}
