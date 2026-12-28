import 'dart:ui' as ui;

import 'package:chat_ui/src/player/player_bar_text.dart';
import 'package:chat_ui/src/player/skin/player_bar_clock.dart';
import 'package:chat_ui/src/player/skin/player_bar_frames.dart';
import 'package:chat_ui/src/player/skin/player_bar_slots.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';

/// One line of the player bar in words: runs of text, each in its own weight.
@immutable
final class PlayerBarWords extends Equatable {
  /// The [runs], the strong ones marked.
  const PlayerBarWords(this.runs);

  /// The words of [line], [say] telling each one.
  factory PlayerBarWords.of(
    PlayerBarLine line,
    String Function(PlayerBarWord word) say,
  ) => PlayerBarWords([
    for (final (index, word) in line.words.indexed) ...[
      if (index > 0) (text: line.separator, isStrong: false),
      (text: say(word), isStrong: word.isStrong),
    ],
  ]);

  /// The words, in order.
  final List<({String text, bool isStrong})> runs;

  /// All of it, unstyled.
  String get text => [for (final run in runs) run.text].join();

  /// The words as a span.
  TextSpan span({required TextStyle style, required TextStyle strong}) =>
      TextSpan(
        style: style,
        children: [
          for (final run in runs)
            TextSpan(text: run.text, style: run.isStrong ? strong : style),
        ],
      );

  /// These words without their characters from [start] to [end], an ellipsis in
  /// their place.
  PlayerBarWords without(int start, int end) {
    final kept = <({String text, bool isStrong})>[];
    var at = 0;
    for (final (:text, :isStrong) in runs) {
      final letters = text.characters;
      final length = letters.length;
      final head = (start - at).clamp(0, length);
      final tail = (end - at).clamp(0, length);
      final gap = start >= at && start < at + length ? '…' : '';
      final rest = '${letters.take(head)}$gap${letters.skip(tail)}';
      if (rest.isNotEmpty) kept.add((text: rest, isStrong: isStrong));
      at += length;
    }
    return PlayerBarWords(kept);
  }

  /// How many characters both begin with, in the same weight.
  int commonWith(PlayerBarWords other) {
    Iterable<(String, bool)> letters(PlayerBarWords words) => [
      for (final run in words.runs)
        for (final letter in run.text.characters) (letter, run.isStrong),
    ];
    final mine = letters(this).iterator;
    final theirs = letters(other).iterator;
    var count = 0;
    while (mine.moveNext() &&
        theirs.moveNext() &&
        mine.current == theirs.current) {
      count++;
    }
    return count;
  }

  @override
  List<Object?> get props => [runs];
}

/// The lines of text of the player bar's row.
class PlayerBarLines extends StatelessWidget {
  /// The lines of [view]; [clock] moves the time in them on.
  const PlayerBarLines({
    required this.view,
    required this.clock,
    required this.now,
    super.key,
  });

  /// What they say and how they look.
  final PlayerBarView view;

  /// The item's position.
  final PlayerBarClock clock;

  /// The local time.
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final PlayerBarView(:shown, :style) = view;
    final spec = style.text;
    final tokens = ChromeThemeScope.playerBarOf(context);
    final face = ChromeTypography.of(context);
    final title = face.copyWith(
      fontSize: spec.titleSize,
      fontWeight: spec.titleWeight,
      color: spec.isStrong ? tokens.strong : tokens.title,
    );
    final second = face.copyWith(
      fontSize: spec.secondSize,
      fontWeight: spec.secondWeight,
      color: tokens.time,
    );
    Widget line(PlayerBarLine line, TextStyle look) {
      Widget said(String time) => PlayerBarSwitchingLine(
        words: PlayerBarWords.of(
          line,
          (word) => word.say(
            ChromeStringsScope.playerOf(context),
            now: now,
            use24h: MediaQuery.alwaysUse24HourFormatOf(context),
            time: time,
          ),
        ),
        of: shown.item.key,
        cutsMiddle: line.cutsMiddle,
        isCentred: spec.isCentred,
        style: look,
        strong: look.copyWith(
          fontWeight: spec.strongWeight,
          color: tokens.strong,
        ),
        motion: switch (style.textSwitch) {
          final motion? when motion.kinds.contains(shown.item.kind) => motion,
          _ => null,
        },
      );
      return line.words.any((word) => word is PlayerBarWord$Time)
          ? PlayerBarTimeText(clock: clock, builder: (_, time) => said(time))
          : said('');
    }

    final lines = shown.text.lines;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: spec.maxScale,
      child: Padding(
        padding: spec.plate,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, words) in lines.indexed) ...[
              if (index > 0) SizedBox(height: spec.lineGap),
              line(words, index == 0 ? title : second),
            ],
          ],
        ),
      ),
    );
  }
}

/// The time on its own, beside the lines.
class PlayerBarTime extends StatelessWidget {
  /// The time of [view]'s item by [clock]: its length until it has begun.
  const PlayerBarTime({required this.view, required this.clock, super.key});

  /// What plays and how it looks.
  final PlayerBarView view;

  /// The item's position.
  final PlayerBarClock clock;

  @override
  Widget build(BuildContext context) {
    final spec = view.style.text;
    final style = ChromeTypography.of(context).copyWith(
      fontSize: spec.timeSize,
      color: ChromeThemeScope.playerBarOf(context).time,
      fontFeatures: const [ui.FontFeature.tabularFigures()],
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: spec.maxScale,
      child: Center(
        widthFactor: 1,
        child: PlayerBarTimeText(
          clock: clock,
          duration: view.shown.duration,
          builder: (context, time) => Text(time, maxLines: 1, style: style),
        ),
      ),
    );
  }
}

/// Builds from the item's time in words, again at each new second.
class PlayerBarTimeText extends StatelessWidget {
  /// The time [clock] is at; with [duration] the length is told until the item
  /// has begun.
  const PlayerBarTimeText({
    required this.clock,
    required this.builder,
    this.duration,
    super.key,
  });

  /// The item's position.
  final PlayerBarClock clock;

  /// How long the item is.
  final Duration? duration;

  /// Shows the time.
  final Widget Function(BuildContext context, String time) builder;

  @override
  Widget build(BuildContext context) => PlayerSeconds(
    clock: clock,
    builder: (context, position) {
      final shown = position == Duration.zero ? duration ?? position : position;
      return builder(
        context,
        ChromeStringsScope.mediaOf(context).duration(shown),
      );
    },
  );
}

/// Builds from the item's position in whole seconds, again at each new one.
class PlayerSeconds extends StatefulWidget {
  /// The position [clock] is at.
  const PlayerSeconds({required this.clock, required this.builder, super.key});

  /// The item's position.
  final PlayerBarClock clock;

  /// Shows it.
  final Widget Function(BuildContext context, Duration position) builder;

  @override
  State<PlayerSeconds> createState() => _PlayerSecondsState();
}

class _PlayerSecondsState extends State<PlayerSeconds> {
  late int _second = widget.clock.position.inSeconds;

  @override
  void initState() {
    super.initState();
    widget.clock.addListener(_onClock);
  }

  @override
  void didUpdateWidget(PlayerSeconds oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clock != widget.clock) {
      oldWidget.clock.removeListener(_onClock);
      widget.clock.addListener(_onClock);
    }
    _second = widget.clock.position.inSeconds;
  }

  @override
  void dispose() {
    widget.clock.removeListener(_onClock);
    super.dispose();
  }

  void _onClock() {
    final second = widget.clock.position.inSeconds;
    if (second != _second) setState(() => _second = second);
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, Duration(seconds: _second));
}

/// One line of text; the words of another item come in its place by [motion].
class PlayerBarSwitchingLine extends StatefulWidget {
  /// A line of [words].
  const PlayerBarSwitchingLine({
    required this.words,
    required this.of,
    required this.style,
    required this.strong,
    this.motion,
    this.cutsMiddle = false,
    this.isCentred = false,
    super.key,
  });

  /// What it says.
  final PlayerBarWords words;

  /// What it is about: words that change for the same one change at once.
  final Object of;

  /// The style of the words.
  final TextStyle style;

  /// The style of the strong ones.
  final TextStyle strong;

  /// How the words of another item come; null for at once.
  final PlayerBarTextSwitch? motion;

  /// Whether a line too long loses its middle, not its end.
  final bool cutsMiddle;

  /// Whether it stands in the middle.
  final bool isCentred;

  @override
  State<PlayerBarSwitchingLine> createState() => PlayerBarSwitchingLineState();
}

/// The state of a [PlayerBarSwitchingLine].
class PlayerBarSwitchingLineState extends State<PlayerBarSwitchingLine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run = AnimationController(
    vsync: this,
    value: 1,
  );
  PlayerBarWords? _old;
  PlayerBarTextFrame _from = PlayerBarTextFrame.rest;
  Duration _length = Duration.zero;

  /// Where the two titles are now.
  PlayerBarTextFrame get frame => switch (widget.motion) {
    final motion? when _run.isAnimating => PlayerBarTextFrame.at(
      motion,
      _length * _run.value,
      from: _from,
    ),
    _ => PlayerBarTextFrame.rest,
  };

  @override
  void initState() {
    super.initState();
    _run.addStatusListener((status) {
      if (status.isCompleted && mounted) setState(() => _old = null);
    });
  }

  @override
  void didUpdateWidget(PlayerBarSwitchingLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    final motion = widget.motion;
    if (oldWidget.of == widget.of) return;
    if (motion == null ||
        oldWidget.motion == null ||
        oldWidget.words == widget.words) {
      _run.value = 1;
      _old = null;
      return;
    }
    _from = _run.isAnimating
        ? PlayerBarTextFrame.at(
            oldWidget.motion!,
            _length * _run.value,
            from: _from,
          )
        : PlayerBarTextFrame.rest;
    _old = oldWidget.words;
    _length = motion.duration;
    _run
      ..duration = ChromeMotionScope.of(context).speed.scale(_length)
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  TextPainter _painter(PlayerBarWords words, double width) => TextPainter(
    text: words.span(style: widget.style, strong: widget.strong),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: width);

  /// [words] without as much of their middle as it takes to fit [width].
  PlayerBarWords _fit(PlayerBarWords words, double width) {
    if (!widget.cutsMiddle) return words;
    bool fits(PlayerBarWords words) {
      final painter = _painter(words, double.infinity);
      final isShort = painter.width <= width;
      painter.dispose();
      return isShort;
    }

    if (fits(words)) return words;
    final length = words.text.characters.length;
    PlayerBarWords keep(int count) {
      final head = (count + 1) ~/ 2;
      return words.without(head, length - (count - head));
    }

    var (low, high) = (0, length - 1);
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      fits(keep(middle)) ? low = middle : high = middle - 1;
    }
    return keep(low);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final words = _fit(widget.words, width);
      final old = _old;
      final motion = widget.motion;
      if (old != null && motion != null && _run.isAnimating) {
        return Semantics(
          label: widget.words.text,
          child: AnimatedBuilder(
            animation: _run,
            builder: (context, _) => _SwitchPaint(
              old: _painter(_fit(old, width), width),
              next: _painter(words, width),
              kept: switch (old.commonWith(widget.words)) {
                final count when count >= motion.keptFrom => count,
                _ => 0,
              },
              frame: frame,
              edge: motion.edge,
              isCentred: widget.isCentred,
              isRtl: Directionality.of(context) == TextDirection.rtl,
            ),
          ),
        );
      }
      return Text.rich(
        words.span(style: widget.style, strong: widget.strong),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        textAlign: widget.isCentred ? TextAlign.center : TextAlign.start,
        semanticsLabel: words == widget.words ? null : widget.words.text,
      );
    },
  );
}

class _SwitchPaint extends LeafRenderObjectWidget {
  const _SwitchPaint({
    required this.old,
    required this.next,
    required this.kept,
    required this.frame,
    required this.edge,
    required this.isCentred,
    required this.isRtl,
  });

  final TextPainter old;
  final TextPainter next;
  final int kept;
  final PlayerBarTextFrame frame;
  final double edge;
  final bool isCentred;
  final bool isRtl;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSwitch(this);

  @override
  void updateRenderObject(BuildContext context, _RenderSwitch renderObject) =>
      renderObject.of = this;
}

/// Paints the two titles of a change over each other; it owns their painters.
class _RenderSwitch extends RenderBox {
  _RenderSwitch(this._of);

  _SwitchPaint _of;
  set of(_SwitchPaint value) {
    _drop();
    _of = value;
    markNeedsLayout();
  }

  void _drop() {
    _of.old.dispose();
    _of.next.dispose();
  }

  @override
  void dispose() {
    _drop();
    super.dispose();
  }

  @override
  void performLayout() =>
      size = constraints.constrain(Size(constraints.maxWidth, _of.next.height));

  @override
  void paint(PaintingContext context, Offset offset) {
    final frame = _of.frame;
    final canvas = context.canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    // The common beginning stands still; the rest starts after it.
    final kept = _of.kept == 0 || _of.isCentred ? 0.0 : _keptWidth();
    if (kept > 0) {
      canvas
        ..save()
        ..clipRect(_fromStart(0, kept));
      _of.next.paint(canvas, _placeOf(_of.next));
      canvas
        ..restore()
        ..clipRect(_fromStart(kept, size.width));
    }
    _paintTitle(canvas, _of.old, frame.oldWipe, frame.oldAlpha);
    _paintTitle(canvas, _of.next, frame.newWipe, frame.newAlpha);
    canvas.restore();
  }

  Rect _fromStart(double start, double end) => _of.isRtl
      ? Rect.fromLTRB(size.width - end, 0, size.width - start, size.height)
      : Rect.fromLTRB(start, 0, end, size.height);

  double _keptWidth() {
    final letters = _of.next.text!.toPlainText().characters;
    final length = letters.take(_of.kept).string.length;
    final boxes = _of.next.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: length),
    );
    return boxes.fold(0, (width, box) => width + box.right - box.left);
  }

  Offset _placeOf(TextPainter title) => Offset(
    _of.isCentred
        ? (size.width - title.width) / 2
        : _of.isRtl
        ? size.width - title.width
        : 0,
    0,
  );

  void _paintTitle(
    Canvas canvas,
    TextPainter title,
    double wipe,
    double alpha,
  ) {
    if (alpha <= 0) return;
    final box = Offset.zero & size;
    canvas.saveLayer(
      box,
      Paint()..color = Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0)),
    );
    title.paint(canvas, _placeOf(title));
    if (wipe > 0) {
      // Of the title's own width, from its own end.
      final at = _placeOf(title).dx;
      final end = title.width * (1 - wipe);
      final (from, to) = _of.isRtl
          ? (at + title.width - end, at + title.width - end - _of.edge)
          : (at + end, at + end + _of.edge);
      canvas.drawRect(
        box,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = ui.Gradient.linear(Offset(from, 0), Offset(to, 0), const [
            Color(0xFF000000),
            Color(0x00000000),
          ]),
      );
    }
    canvas.restore();
  }
}
