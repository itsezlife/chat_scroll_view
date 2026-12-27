import 'dart:math' as math;

import 'package:chat_ui/src/record/chat_record_outside.dart';
import 'package:chat_ui/src/record/skin/chat_record_skin.dart';
import 'package:chat_ui/src/record/skin/record_transcript.dart';
import 'package:chat_ui/src/record/skin/record_transcript_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show SpokenText;

/// The words of a recording over its row as they are said: a field that grows
/// with them, six lines at most, and once the take waits a button that sends
/// them in its place.
///
/// `ChatRecordButton` has it, where `ChatRecordSkin.transcript` gives words;
/// its measures are the style's `RecordTranscriptSpec`.
class ChatRecordTranscript extends StatefulWidget {
  /// The words of [skin], as wide as the place they are given.
  const ChatRecordTranscript({required this.skin, super.key});

  /// Whose words they are.
  final ChatRecordSkin skin;

  /// Key of the button that sends the words.
  static const ValueKey<String> sendKey = ValueKey<String>(
    'record-send-as-text',
  );

  @override
  State<ChatRecordTranscript> createState() => _ChatRecordTranscriptState();
}

/// A word on its way in.
typedef _Arrival = ({Duration at, double from});

class _ChatRecordTranscriptState extends State<ChatRecordTranscript>
    with TickerProviderStateMixin {
  late final AnimationController _shown = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status == AnimationStatus.dismissed && mounted) {
        setState(() => _last = null);
      }
    });
  late final Ticker _ticker = createTicker(_onTick);
  final ValueNotifier<Duration> _now = ValueNotifier(Duration.zero);
  final GlobalKey _paragraph = GlobalKey();
  final ScrollController _scroll = ScrollController();

  /// What was shown last; it stays while the field goes.
  RecordTranscript? _last;
  final Map<int, _Arrival> _arrivals = {};

  // The ticker starts from zero each time; the words' time goes on.
  Duration _ran = Duration.zero;

  ChatRecordSkin get _skin => widget.skin;
  RecordTranscriptSpec get _spec => _skin.style.transcript;
  ChromeMotionSpeed get _speed => _skin.speed;

  @override
  void initState() {
    super.initState();
    _skin.transcript.addListener(_onTranscript);
    _onTranscript();
  }

  @override
  void didUpdateWidget(ChatRecordTranscript oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.skin, widget.skin)) return;
    oldWidget.skin.transcript.removeListener(_onTranscript);
    _skin.transcript.addListener(_onTranscript);
    _onTranscript();
  }

  @override
  void dispose() {
    _skin.transcript.removeListener(_onTranscript);
    _shown.dispose();
    _ticker.dispose();
    _now.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onTranscript() {
    final next = _skin.transcript.value;
    final before = _last;
    if (next == null) {
      _arrivals.clear();
      _run();
      _shown
        ..duration = _speed.scale(_spec.leave.duration)
        ..reverse();
      return;
    }
    if (next == before && _shown.status.isForwardOrCompleted) return;
    if (next.isListening && !_speed.isInstant) {
      _welcome(before?.words ?? const SpokenText(), next.words);
    } else {
      _arrivals.clear();
    }
    setState(() => _last = next);
    _shown
      ..duration = _speed.scale(_spec.enter.duration)
      ..forward();
    _run();
  }

  /// The words from the first that is another one come in, one after another.
  void _welcome(SpokenText before, SpokenText after) {
    final (old, now) = (before.words, after.words);
    var same = 0;
    while (same < old.length &&
        same < now.length &&
        old[same].text == now[same].text) {
      same++;
    }
    _arrivals.removeWhere((word, _) => word >= same);
    for (var i = same; i < now.length; i++) {
      _arrivals[i] = (
        at:
            _now.value +
            _speed.scale(_spec.wordStagger) * math.min(i - same, 5),
        // One heard anew was in sight already.
        from: i < old.length ? 0.8 : 0,
      );
    }
  }

  void _onTick(Duration elapsed) {
    _now.value = _ran + elapsed;
    final settles = _speed.scale(_spec.wordSettles);
    _arrivals.removeWhere((_, it) => _now.value - it.at >= settles);
    _run();
  }

  void _run() {
    // The caret blinks behind the last word while more may come.
    final moves =
        !_speed.isInstant &&
        (_arrivals.isNotEmpty ||
            (_skin.transcript.value?.isListening ?? false));
    if (moves == _ticker.isActive) return;
    if (moves) {
      _ticker.start();
    } else {
      _ran = _now.value;
      _ticker.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final transcript = _last;
    if (transcript == null) return const SizedBox.shrink();
    final spec = _spec;
    final resize = _speed.scale(spec.resize.duration);
    final sendRoom = spec.sendInset + spec.sendSize + spec.sendGap;
    final content = AnimatedSize(
      duration: resize,
      curve: spec.resize.curve,
      // The words hang from the top: a new line is uncovered under them.
      alignment: Alignment.topCenter,
      child: Stack(
        children: [
          AnimatedPadding(
            duration: resize,
            curve: spec.resize.curve,
            padding: EdgeInsetsDirectional.only(
              start: spec.padding,
              end: transcript.canSend ? sendRoom : spec.padding,
            ),
            child: _text(context, transcript),
          ),
          PositionedDirectional(
            end: spec.sendInset,
            top: spec.sendInset,
            child: _send(context, isShown: transcript.canSend),
          ),
        ],
      ),
    );
    return AnimatedBuilder(
      animation: _shown,
      builder: (context, child) {
        final curve = _shown.status == AnimationStatus.reverse
            ? spec.leave.curve
            : spec.enter.curve;
        final shown = curve.transform(_shown.value);
        return IgnorePointer(
          ignoring: _shown.status == AnimationStatus.reverse,
          child: Transform.translate(
            offset: Offset(0, spec.rise * (1 - shown)),
            child: Transform.scale(
              scale: spec.enterScale + (1 - spec.enterScale) * shown,
              alignment: Alignment.bottomCenter,
              child: CustomPaint(
                painter: _GlowPainter(
                  skin: _skin,
                  spec: spec,
                  color: ChromeThemeScope.recordOf(context).button,
                  strength: transcript.isListening ? shown : 0,
                ),
                child: GlassSurface(
                  material: GlassMaterial.island,
                  cornerRadius: spec.radius,
                  opacity: shown,
                  child: Opacity(opacity: shown, child: child),
                ),
              ),
            ),
          ),
        );
      },
      child: ChatRecordInside(controller: _skin.record, child: content),
    );
  }

  Widget _text(BuildContext context, RecordTranscript transcript) {
    final spec = _spec;
    final tokens = ChromeThemeScope.recordOf(context);
    final style = ChromeTypography.of(
      context,
    ).copyWith(fontSize: spec.textSize, color: tokens.time);
    final words = transcript.words;
    final line = TextPainter(
      text: TextSpan(text: ' ', style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final lineHeight = line.height;
    line.dispose();
    final above = math.max(6, (spec.height - lineHeight) / 2).toDouble();
    if (words.isEmpty) {
      final strings = ChromeStringsScope.recordOf(context);
      return Container(
        constraints: BoxConstraints(minHeight: spec.height),
        padding: EdgeInsets.symmetric(vertical: above),
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          transcript.isListening ? strings.listening : strings.noWords,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style.copyWith(color: tokens.hint),
        ),
      );
    }
    return Container(
      constraints: BoxConstraints(
        minHeight: spec.height,
        maxHeight: lineHeight * spec.maxLines + above * 2,
      ),
      width: double.infinity,
      // The last line stays in sight until the user looks at another.
      child: SingleChildScrollView(
        controller: _scroll,
        primary: false,
        reverse: true,
        padding: EdgeInsets.symmetric(vertical: above),
        child: ValueListenableBuilder(
          valueListenable: _now,
          builder: (context, now, child) => CustomPaint(
            painter: _MarksPainter(
              paragraph: _paragraph,
              marked: _marked(transcript),
              color: tokens.button.withValues(alpha: spec.markAlpha),
              radius: spec.markRadius,
            ),
            foregroundPainter: _CaretPainter(
              paragraph: _paragraph,
              at: _lengthOf(words),
              color: tokens.button.withValues(
                alpha: transcript.isListening ? _caret(now) : 0,
              ),
            ),
            child: Text.rich(
              key: _paragraph,
              TextSpan(
                children: [
                  for (final (i, word) in words.words.indexed)
                    TextSpan(
                      text: i == 0 ? word.text.trimLeft() : word.text,
                      style: TextStyle(
                        color: transcript.isMarked(word)
                            ? tokens.button
                            : _colorOf(i, now, tokens),
                      ),
                    ),
                ],
              ),
              style: style,
            ),
          ),
        ),
      ),
    );
  }

  static int _lengthOf(SpokenText text) => switch (text.words) {
    [] => 0,
    [final first, ...final rest] => rest.fold(
      first.text.trimLeft().length,
      (length, word) => length + word.text.length,
    ),
  };

  /// The marked words that stand side by side, as ranges of the whole text.
  static List<TextRange> _marked(RecordTranscript transcript) {
    final marked = <TextRange>[];
    var at = 0;
    for (final (i, word) in transcript.words.words.indexed) {
      final text = i == 0 ? word.text.trimLeft() : word.text;
      final start = at;
      at += text.length;
      if (!transcript.isMarked(word)) continue;
      if (marked.lastOrNull case final last? when last.end == start) {
        marked.last = TextRange(start: last.start, end: at);
      } else {
        marked.add(
          TextRange(
            start: start + text.length - text.trimLeft().length,
            end: at,
          ),
        );
      }
    }
    return marked;
  }

  /// A new word fades in with the colour of the button and takes its own.
  Color _colorOf(int word, Duration now, RecordTokens tokens) {
    final arrival = _arrivals[word];
    if (arrival == null) return tokens.time;
    double shareOf(Duration whole) => whole <= Duration.zero
        ? 1
        : ((now - arrival.at).inMicroseconds / whole.inMicroseconds).clamp(
            0.0,
            1.0,
          );
    final enter = _spec.wordEnter;
    final came = enter.curve.transform(shareOf(_speed.scale(enter.duration)));
    final settles = const Interval(
      0.2,
      1,
      curve: Curves.easeInOut,
    ).transform(shareOf(_speed.scale(_spec.wordSettles)));
    final color = Color.lerp(tokens.button, tokens.time, settles)!;
    return color.withValues(
      alpha: color.a * (arrival.from + (1 - arrival.from) * came),
    );
  }

  double _caret(Duration now) {
    if (_speed.isInstant) return 1;
    final turn = now.inMicroseconds / _spec.caretPeriod.inMicroseconds;
    return math.min(1, (0.5 + 0.5 * math.cos(turn * 2 * math.pi)) * 1.6);
  }

  Widget _send(BuildContext context, {required bool isShown}) {
    final spec = _spec;
    final tokens = ChromeThemeScope.recordOf(context);
    final duration = _speed.scale(spec.resize.duration);
    return IgnorePointer(
      ignoring: !isShown,
      child: ExcludeSemantics(
        excluding: !isShown,
        child: AnimatedOpacity(
          opacity: isShown ? 1 : 0,
          duration: duration,
          curve: Curves.easeInOut,
          child: AnimatedScale(
            scale: isShown ? 1 : 0.6,
            duration: duration,
            curve: Curves.easeInOut,
            child: Semantics(
              container: true,
              button: true,
              label: ChromeStringsScope.recordOf(context).sendAsText,
              child: SizedBox.square(
                dimension: spec.sendSize,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: tokens.button,
                    shape: BoxShape.circle,
                  ),
                  child: ChromeInk(
                    key: ChatRecordTranscript.sendKey,
                    color: tokens.onButton.withValues(alpha: 0.2),
                    circleRadius: spec.sendSize / 2,
                    onTap: _skin.record.sendText,
                    child: Center(
                      child: ChromeIcon(
                        spec.sendIcon,
                        size: spec.sendIconSize,
                        color: tokens.onButton,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts [child] over the row of [skin]: from where the row starts to the pill
/// over the button, or to the end of the button where there is no pill.
class ChatRecordTranscriptPlace extends StatelessWidget {
  /// Follows the button at [link].
  const ChatRecordTranscriptPlace({
    required this.skin,
    required this.link,
    required this.child,
    super.key,
  });

  /// Whose row it is.
  final ChatRecordSkin skin;

  /// The button.
  final LayerLink link;

  /// The words.
  final Widget child;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    top: 0,
    child: ListenableBuilder(
      listenable: skin,
      builder: (context, child) {
        final place = skin.controlPlace;
        if (place == null) return const SizedBox.shrink();
        final style = skin.style;
        final spec = style.transcript;
        final end = switch (style.lock) {
          final lock? => -lock.width / 2 - spec.lockGap,
          null => place.right,
        };
        final isMirrored = Directionality.of(context) == TextDirection.rtl;
        return CompositedTransformFollower(
          link: link,
          targetAnchor: Alignment.center,
          followerAnchor: isMirrored
              ? Alignment.bottomLeft
              : Alignment.bottomRight,
          offset: Offset(isMirrored ? -end : end, place.top - spec.gap),
          showWhenUnlinked: false,
          child: SizedBox(width: math.max(0, end - place.left), child: child),
        );
      },
      child: ChromeTextRoot(child: child),
    ),
  );
}

/// The light around the field while it listens, stronger the louder it is.
final class _GlowPainter extends CustomPainter {
  _GlowPainter({
    required this.skin,
    required this.spec,
    required this.color,
    required this.strength,
  }) : super(repaint: skin);

  final ChatRecordSkin skin;
  final RecordTranscriptSpec spec;
  final Color color;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0) return;
    final level = skin.moment.level.clamp(0.0, 1.0);
    final alpha = spec.glowAlpha * (1 + 2 * level) / 3 * strength;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(math.min(spec.radius, size.height / 2)),
      ),
      Paint()
        ..color = color.withValues(alpha: alpha)
        ..maskFilter = MaskFilter.blur(BlurStyle.outer, spec.glowBlur),
    );
  }

  @override
  bool shouldRepaint(_GlowPainter oldDelegate) =>
      oldDelegate.skin != skin ||
      oldDelegate.spec != spec ||
      oldDelegate.color != color ||
      oldDelegate.strength != strength;
}

/// The marks behind the words a trim takes away.
final class _MarksPainter extends CustomPainter {
  const _MarksPainter({
    required this.paragraph,
    required this.marked,
    required this.color,
    required this.radius,
  });

  final GlobalKey paragraph;
  final List<TextRange> marked;
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (marked.isEmpty) return;
    final words = _paragraphOf(paragraph);
    if (words == null) return;
    final paint = Paint()..color = color;
    for (final range in marked) {
      final lines = <double, Rect>{};
      for (final box in words.getBoxesForSelection(
        TextSelection(baseOffset: range.start, extentOffset: range.end),
      )) {
        final rect = box.toRect();
        lines[rect.top] = lines[rect.top]?.expandToInclude(rect) ?? rect;
      }
      for (final line in lines.values) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              line.left - 3,
              line.top + 1,
              line.right + 3,
              line.bottom - 1,
            ),
            Radius.circular(radius),
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MarksPainter oldDelegate) =>
      !listEquals(oldDelegate.marked, marked) ||
      oldDelegate.color != color ||
      oldDelegate.radius != radius;
}

/// The caret behind the last word.
final class _CaretPainter extends CustomPainter {
  const _CaretPainter({
    required this.paragraph,
    required this.at,
    required this.color,
  });

  final GlobalKey paragraph;
  final int at;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (color.a <= 0) return;
    final words = _paragraphOf(paragraph);
    if (words == null) return;
    final position = TextPosition(offset: at);
    final place = words.getOffsetForCaret(position, Rect.zero);
    final height = words.getFullHeightForCaret(position);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          math.min(place.dx + 2, size.width + 4),
          place.dy + 2,
          2,
          height - 4,
        ),
        const Radius.circular(1),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_CaretPainter oldDelegate) =>
      oldDelegate.at != at || oldDelegate.color != color;
}

RenderParagraph? _paragraphOf(GlobalKey key) =>
    switch (key.currentContext?.findRenderObject()) {
      final RenderParagraph paragraph when paragraph.hasSize => paragraph,
      _ => null,
    };
