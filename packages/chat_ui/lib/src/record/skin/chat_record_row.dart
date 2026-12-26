import 'package:chat_ui/src/record/skin/chat_record_button.dart';
import 'package:chat_ui/src/record/skin/chat_record_skin.dart';
import 'package:chat_ui/src/record/skin/chat_record_style.dart';
import 'package:chat_ui/src/record/skin/record_frames.dart';
import 'package:chat_ui/src/record/skin/record_painters.dart';
import 'package:chat_ui/src/record/skin/record_roll_text.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show RecordWidthClass;

/// The composer's panel while a recording runs: the dot, the time, the words
/// that tell to slide, and the cancel action they become.
///
/// The host shows it while `skin.panel.value` is the recording panel, which
/// is a little longer than the recording lasts: the row leaves first.
///
/// Every part is a slot. A part from a builder is placed and moved as the
/// stock one is, by its own size, so a host changes one without the others.
class ChatRecordRow extends StatefulWidget {
  /// The row of [skin].
  const ChatRecordRow({
    required this.skin,
    this.dotBuilder,
    this.timeBuilder,
    this.hintBuilder,
    this.cancelBuilder,
    this.pauseBuilder,
    this.waveBuilder,
    super.key,
  });

  /// What is drawn.
  final ChatRecordSkin skin;

  /// The dot; null for the stock one.
  final ChatRecordPartBuilder? dotBuilder;

  /// The time; null for the stock one.
  final ChatRecordPartBuilder? timeBuilder;

  /// The words; null for the stock ones with their arrow.
  final ChatRecordPartBuilder? hintBuilder;

  /// The cancel action, which calls `skin.cancel`; null for the stock one.
  final ChatRecordPartBuilder? cancelBuilder;

  /// The pause of [RecordRowForm.bar], which calls `skin.pause`; null for the
  /// stock one.
  final ChatRecordPartBuilder? pauseBuilder;

  /// The voice in [RecordRowForm.bar], drawn by `skin.bars`, in the room
  /// between the dot and the time; null for the stock bars. It is not there in
  /// a style without any.
  final ChatRecordPartBuilder? waveBuilder;

  @override
  State<ChatRecordRow> createState() => _ChatRecordRowState();
}

class _ChatRecordRowState extends State<ChatRecordRow> {
  final GlobalKey _time = GlobalKey();
  late ChatRecordStyle _style;

  ChatRecordSkin get _skin => widget.skin;

  @override
  void initState() {
    super.initState();
    _attach();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _skin
      ..speed = ChromeMotionScope.of(context).speed
      ..width = switch (ChromeWidthClass.of(context)) {
        ChromeWidthClass.compact => RecordWidthClass.narrow,
        _ => RecordWidthClass.wide,
      };
  }

  @override
  void didUpdateWidget(ChatRecordRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.skin, widget.skin)) return;
    _detach(oldWidget.skin);
    _attach();
  }

  @override
  void dispose() {
    _detach(_skin);
    super.dispose();
  }

  void _attach() {
    _style = _skin.style;
    _skin
      ..addListener(_onSkin)
      ..addRow(_rect)
      ..record.addRegion(_contains);
  }

  // The parts repaint by themselves; only another style builds them anew.
  void _onSkin() {
    if (_skin.style != _style) setState(() => _style = _skin.style);
  }

  void _detach(ChatRecordSkin skin) => skin
    ..removeListener(_onSkin)
    ..removeRow(_rect)
    ..record.removeRegion(_contains);

  Rect? _rect() => switch (context.findRenderObject()) {
    final RenderBox box when box.attached && box.hasSize =>
      box.localToGlobal(Offset.zero) & box.size,
    _ => null,
  };

  bool _contains(Offset position) => _rect()?.contains(position) ?? false;

  static double _measure(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // The button's place is known only once this frame is laid out.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _skin.layOut();
      });
      return _row(context, _style.row);
    },
  );

  Widget _row(BuildContext context, RecordRowSpec row) {
    final strings = ChromeStringsScope.recordOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final parts = _RecordParts(_skin, compact: width <= row.compactWidth);
    // The action's word inside the words: it stays where it is and becomes
    // the action.
    final words = strings.slideToCancel;
    final at = words.toLowerCase().indexOf(strings.cancel.toLowerCase());
    final wordAt =
        widget.hintBuilder != null || row.form != RecordRowForm.slide || at < 0
        ? null
        : _measure(context, words.substring(0, at), parts.hintStyle(context));
    Widget part(ChatRecordPartBuilder? builder, ChatRecordPartBuilder stock) =>
        Builder(builder: (context) => (builder ?? stock)(context, _skin));
    if (row.form == RecordRowForm.bar) {
      return SizedBox(
        height: row.height,
        child: _Bar(
          skin: _skin,
          spec: row.bar,
          bin: part(widget.cancelBuilder, parts.bin),
          dot: ExcludeSemantics(child: part(widget.dotBuilder, parts.dot)),
          wave: part(widget.waveBuilder, parts.wave),
          time: part(widget.timeBuilder, parts.time),
          pause: part(widget.pauseBuilder, parts.pause),
        ),
      );
    }
    return SizedBox(
      height: row.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Flow(
            clipBehavior: Clip.none,
            delegate: _StartFlow(
              skin: _skin,
              isMirrored: Directionality.of(context) == TextDirection.rtl,
            ),
            children: [
              ExcludeSemantics(child: part(widget.dotBuilder, parts.dot)),
              KeyedSubtree(
                key: _time,
                child: part(widget.timeBuilder, parts.time),
              ),
            ],
          ),
          ClipRect(
            clipper: _AfterTime(skin: _skin, time: _time),
            child: Flow(
              clipBehavior: Clip.none,
              delegate: _HintFlow(
                skin: _skin,
                isMirrored: Directionality.of(context) == TextDirection.rtl,
                compact: parts.compact,
                wordAt: wordAt,
              ),
              children: [
                part(widget.hintBuilder, parts.hint),
                part(widget.cancelBuilder, parts.cancel),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The dot and the time.
class _StartFlow extends FlowDelegate {
  _StartFlow({required this.skin, required this.isMirrored})
    : super(repaint: skin);

  final ChatRecordSkin skin;
  final bool isMirrored;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      constraints.loosen();

  @override
  void paintChildren(FlowPaintingContext context) {
    if (!skin.moment.isShown) return;
    final row = skin.style.row;
    final frame = RecordRowFrame.at(skin.moment, skin.style);
    void place(int i, double start, {double alpha = 1, double scale = 1}) {
      final size = context.getChildSize(i)!;
      final x = isMirrored ? context.size.width - start - size.width : start;
      context.paintChild(
        i,
        opacity: alpha,
        transform: Matrix4.translationValues(
          x,
          (context.size.height - size.height) / 2,
          0,
        )..scaleAround(size, scale),
      );
    }

    place(0, row.dotCentre - context.getChildSize(0)!.width / 2);
    if (frame.alpha > 0) {
      place(
        1,
        row.timeStart + frame.shift,
        alpha: frame.alpha,
        scale: frame.timeScale,
      );
    }
  }

  @override
  bool shouldRepaint(_StartFlow oldDelegate) =>
      !identical(oldDelegate.skin, skin) ||
      oldDelegate.isMirrored != isMirrored;
}

/// The words and the cancel action.
class _HintFlow extends FlowDelegate {
  _HintFlow({
    required this.skin,
    required this.isMirrored,
    required this.compact,
    required this.wordAt,
  }) : super(repaint: skin);

  final ChatRecordSkin skin;
  final bool isMirrored;
  final bool compact;
  final double? wordAt;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      constraints.loosen();

  @override
  void paintChildren(FlowPaintingContext context) {
    final moment = skin.moment;
    if (!moment.isShown) return;
    final style = skin.style;
    final row = style.row;
    final frame = RecordRowFrame.at(moment, style);
    final words = context.getChildSize(0)!;
    final action = context.getChildSize(1)!;
    final before = _RecordParts.arrowRoom(row, compact: compact);
    final hint = RecordHintFrame.at(
      moment,
      style,
      room: context.size.width - row.hintStart,
      hintWidth: words.width - before,
      cancelWidth: action.width - 2 * row.cancelPadding,
      wordAt: wordAt,
      compact: compact,
    );
    void place(int i, Size size, double x, double y, double alpha, double s) {
      if (alpha * frame.alpha <= 0.01) return;
      final start = row.hintStart + x + frame.shift;
      context.paintChild(
        i,
        opacity: alpha * frame.alpha,
        transform: Matrix4.translationValues(
          isMirrored ? context.size.width - start - size.width : start,
          (context.size.height - size.height) / 2 + y,
          0,
        )..scaleAround(size, s),
      );
    }

    place(
      0,
      words,
      hint.hintX - before,
      hint.hintY,
      hint.hintAlpha,
      hint.hintScale,
    );
    place(
      1,
      action,
      hint.cancelX - row.cancelPadding,
      hint.cancelY,
      hint.cancelAlpha,
      hint.cancelScale,
    );
  }

  @override
  bool shouldRepaint(_HintFlow oldDelegate) =>
      !identical(oldDelegate.skin, skin) ||
      oldDelegate.isMirrored != isMirrored ||
      oldDelegate.compact != compact ||
      oldDelegate.wordAt != wordAt;
}

extension on Matrix4 {
  /// Scales a box of [size] around its middle.
  void scaleAround(Size size, double scale) {
    if (scale == 1) return;
    translateByDouble(size.width / 2, size.height / 2, 0, 1);
    scaleByDouble(scale, scale, 1, 1);
    translateByDouble(-size.width / 2, -size.height / 2, 0, 1);
  }
}

/// Cuts the words off where the time ends.
class _AfterTime extends CustomClipper<Rect> {
  _AfterTime({required this.skin, required this.time}) : super(reclip: skin);

  final ChatRecordSkin skin;
  final GlobalKey time;

  @override
  Rect getClip(Size size) {
    final row = skin.style.row;
    final timeWidth = switch (time.currentContext?.findRenderObject()) {
      final RenderBox box when box.hasSize => box.size.width,
      _ => 0.0,
    };
    final from = row.timeStart + timeWidth + row.hintClearance;
    // Only the start is cut: the press feedback may reach above and below.
    return Directionality.of(time.currentContext!) == TextDirection.rtl
        ? Rect.fromLTRB(
            -size.width,
            -size.height,
            size.width - from,
            2 * size.height,
          )
        : Rect.fromLTRB(from, -size.height, 2 * size.width, 2 * size.height);
  }

  @override
  bool shouldReclip(_AfterTime oldClipper) =>
      !identical(oldClipper.skin, skin) || oldClipper.time != time;
}

/// The parts of a bar: the bin, the pill with what is recorded, the pause.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.skin,
    required this.spec,
    required this.bin,
    required this.dot,
    required this.wave,
    required this.time,
    required this.pause,
  });

  final ChatRecordSkin skin;
  final RecordBarSpec spec;
  final Widget bin;
  final Widget dot;
  final Widget wave;
  final Widget time;
  final Widget pause;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: skin,
    builder: (context, child) => Opacity(
      opacity: RecordRowFrame.at(skin.moment, skin.style).alpha,
      child: child,
    ),
    child: Row(
      children: [
        bin,
        SizedBox(width: spec.gap),
        Expanded(
          child: SizedBox(
            height: spec.pillHeight,
            child: DecoratedBox(
              key: const ValueKey('record-pill'),
              decoration: BoxDecoration(
                color: ChromeThemeScope.recordOf(context).pill,
                borderRadius: BorderRadius.circular(spec.pillRadius),
              ),
              // The time runs one way in every language.
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Padding(
                  padding: EdgeInsets.only(
                    left: spec.pillStart,
                    right: spec.pillEnd,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: spec.dotRoom,
                        child: Center(child: dot),
                      ),
                      SizedBox(width: spec.pillGap),
                      Expanded(
                        child: spec.wave == null
                            ? const SizedBox.shrink()
                            : wave,
                      ),
                      SizedBox(width: spec.pillGap),
                      ConstrainedBox(
                        constraints: BoxConstraints(minWidth: spec.timeWidth),
                        child: Align(
                          alignment: Alignment.centerRight,
                          widthFactor: 1,
                          child: time,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: spec.gap),
        pause,
      ],
    ),
  );
}

/// The stock parts of the row.
final class _RecordParts {
  const _RecordParts(this.skin, {required this.compact});

  final ChatRecordSkin skin;
  final bool compact;

  RecordRowSpec get _row => skin.style.row;

  // How much smaller the arrow is in a compact window.
  static const double _compactArrow = 0.625;

  /// How far before the words their box starts: the arrow and its gap.
  static double arrowRoom(RecordRowSpec row, {required bool compact}) =>
      row.arrow.isEmpty || row.form != RecordRowForm.slide
      ? 0
      : row.arrowGap * (compact ? 0.7 : 1) + row.arrowStroke;

  TextStyle hintStyle(BuildContext context) =>
      ChromeTypography.of(context).copyWith(
        fontSize: compact ? _row.compactHintSize : _row.hintSize,
        color: ChromeThemeScope.recordOf(context).hint,
      );

  Widget dot(BuildContext context, ChatRecordSkin skin) => CustomPaint(
    painter: RecordDotPainter(
      skin: skin,
      color: ChromeThemeScope.recordOf(context).dot,
    ),
    child: SizedBox.square(dimension: _row.dotRadius * 4),
  );

  Widget wave(BuildContext context, ChatRecordSkin skin) =>
      switch (_row.bar.wave) {
        final spec? => ExcludeSemantics(
          child: CustomPaint(
            size: Size(double.infinity, spec.height),
            painter: RecordLiveWavePainter(
              skin: skin,
              spec: spec,
              color: ChromeThemeScope.recordOf(context).wave,
            ),
          ),
        ),
        null => const SizedBox.shrink(),
      };

  Widget time(BuildContext context, ChatRecordSkin skin) => _RecordTime(
    skin: skin,
    style: ChromeTypography.of(context).copyWith(
      fontSize: _row.timeSize,
      fontWeight: _row.timeWeight,
      color: ChromeThemeScope.recordOf(context).time,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );

  Widget hint(BuildContext context, ChatRecordSkin skin) {
    final strings = ChromeStringsScope.recordOf(context);
    final tokens = ChromeThemeScope.recordOf(context);
    final style = hintStyle(context);
    if (_row.form == RecordRowForm.release) {
      return ListenableBuilder(
        listenable: skin,
        builder: (context, _) => Text(
          strings.releaseToSend,
          maxLines: 1,
          softWrap: false,
          style: style.copyWith(
            color: skin.moment.isOutside ? tokens.cancel : tokens.hint,
          ),
        ),
      );
    }
    return CustomPaint(
      painter: arrowRoom(_row, compact: compact) == 0
          ? null
          : _ArrowPainter(
              size: _row.arrow * (compact ? _compactArrow : 1),
              stroke: _row.arrowStroke * (compact ? _compactArrow : 1),
              color: tokens.hint,
              isMirrored: Directionality.of(context) == TextDirection.rtl,
            ),
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: arrowRoom(_row, compact: compact),
        ),
        child: Text(
          strings.slideToCancel,
          maxLines: 1,
          softWrap: false,
          style: style,
        ),
      ),
    );
  }

  Widget cancel(BuildContext context, ChatRecordSkin skin) {
    final strings = ChromeStringsScope.recordOf(context);
    final color = ChromeThemeScope.recordOf(context).cancel;
    return Semantics(
      container: true,
      button: true,
      child: ChromeInk(
        color: color.withValues(alpha: color.a * _row.cancelInk),
        circleRadius: _row.cancelInkRadius,
        onTap: skin.cancel,
        child: SizedBox(
          height: _row.height,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: _row.cancelPadding),
            child: Center(
              widthFactor: 1,
              child: Text(
                strings.cancel,
                maxLines: 1,
                softWrap: false,
                style: ChromeTypography.of(context).copyWith(
                  fontSize: _row.cancelSize,
                  fontWeight: _row.cancelWeight,
                  color: color,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget bin(BuildContext context, ChatRecordSkin skin) => _button(
    context,
    icon: _row.bar.binIcon,
    label: ChromeStringsScope.recordOf(context).cancel,
    color: ChromeThemeScope.recordOf(context).bin,
    onTap: skin.cancel,
  );

  Widget pause(BuildContext context, ChatRecordSkin skin) => ListenableBuilder(
    listenable: skin,
    builder: (context, _) {
      final strings = ChromeStringsScope.recordOf(context);
      final isPaused = skin.moment.paused > 0;
      return _button(
        context,
        icon: isPaused
            ? skin.style.circle.iconOf(skin.moment.kind)
            : _row.bar.pauseIcon,
        label: isPaused ? strings.resume : strings.pause,
        color: ChromeThemeScope.recordOf(context).lockIcon,
        onTap: skin.pause,
      );
    },
  );

  Widget _button(
    BuildContext context, {
    required ChromeIconId icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) => Semantics(
    container: true,
    button: true,
    label: label,
    child: ChromeInk(
      color: color.withValues(alpha: color.a * _row.cancelInk),
      circleRadius: _row.bar.buttonSize / 2,
      onTap: onTap,
      child: SizedBox.square(
        dimension: _row.bar.buttonSize,
        child: Center(
          child: ChromeIcon(icon, size: _row.bar.iconSize, color: color),
        ),
      ),
    ),
  );
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter({
    required this.size,
    required this.stroke,
    required this.color,
    required this.isMirrored,
  });

  final Size size;
  final double stroke;
  final Color color;
  final bool isMirrored;

  @override
  void paint(Canvas canvas, Size box) {
    if (isMirrored) {
      canvas
        ..translate(box.width, 0)
        ..scale(-1, 1);
    }
    final x = stroke / 2;
    final y = box.height / 2;
    canvas.drawPath(
      Path()
        ..moveTo(x + size.width, y - size.height / 2)
        ..lineTo(x, y)
        ..lineTo(x + size.width, y + size.height / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_ArrowPainter oldDelegate) =>
      oldDelegate.size != size ||
      oldDelegate.stroke != stroke ||
      oldDelegate.color != color ||
      oldDelegate.isMirrored != isMirrored;
}

/// The time, spoken by the second.
class _RecordTime extends StatelessWidget {
  const _RecordTime({required this.skin, required this.style});

  final ChatRecordSkin skin;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: skin,
    builder: (context, _) => Semantics(
      // A fraction would never be finished.
      label: ChromeStringsScope.recordOf(context).recording(
        const RecordTimeFormat(fractionDigits: 0).format(skin.elapsed),
      ),
      child: RecordRollText(
        text: skin.time,
        from: skin.timeRoll.from,
        progress: skin.timeRoll.progress,
        distance: skin.style.row.timeRoll,
        // The last digit changes too often to roll.
        rollsLast: false,
        style: style,
      ),
    ),
  );
}
