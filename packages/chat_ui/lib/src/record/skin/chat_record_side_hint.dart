import 'dart:math' as math;

import 'package:chat_ui/src/record/skin/chat_record_button.dart';
import 'package:chat_ui/src/record/skin/chat_record_skin.dart';
import 'package:chat_ui/src/record/skin/record_frames.dart';
import 'package:chat_ui/src/record/skin/record_moment.dart';
import 'package:chat_ui/src/record/skin/record_preview_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show RecordKind;

/// The hint beside the lock, the pause or the button for once: what is there to
/// be done with it. It points at that button and goes at any touch.
///
/// `ChatRecordButton` has it inside. The words are `RecordStrings`, the
/// measures `RecordSideHintSpec`.
class ChatRecordSideHint extends StatefulWidget {
  /// The hint of [skin], in the box of [ChatRecordButton.extent] around the
  /// button.
  const ChatRecordSideHint({required this.skin, this.builder, super.key});

  /// When it shows, and its look.
  final ChatRecordSkin skin;

  /// The hint itself, placed and moved as the stock one is; null for the
  /// stock box.
  final ChatRecordPartBuilder? builder;

  @override
  State<ChatRecordSideHint> createState() => _ChatRecordSideHintState();
}

class _ChatRecordSideHintState extends State<ChatRecordSideHint>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shown;
  RecordSideHint? _hint;
  bool _listens = false;

  ChatRecordSkin get _skin => widget.skin;
  RecordSideHintSpec get _spec => _skin.style.preview.sideHint;

  @override
  void initState() {
    super.initState();
    _shown = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.dismissed && mounted) {
          setState(() => _hint = _skin.sideHint.value);
        }
      });
    _skin.sideHint.addListener(_onHint);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_skin.sideHint.value != null && _hint == null) _onHint();
  }

  @override
  void didUpdateWidget(ChatRecordSideHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.skin, widget.skin)) return;
    oldWidget.skin.sideHint.removeListener(_onHint);
    _skin.sideHint.addListener(_onHint);
  }

  @override
  void dispose() {
    _skin.sideHint.removeListener(_onHint);
    _hearTouches(on: false);
    _shown.dispose();
    super.dispose();
  }

  void _hearTouches({required bool on}) {
    if (on == _listens) return;
    _listens = on;
    final router = GestureBinding.instance.pointerRouter;
    on ? router.addGlobalRoute(_onTouch) : router.removeGlobalRoute(_onTouch);
  }

  void _onTouch(PointerEvent event) {
    if (event is PointerDownEvent) _skin.hideSideHint();
  }

  void _onHint() {
    final hint = _skin.sideHint.value;
    _hearTouches(on: hint != null);
    _shown.duration = ChromeMotionScope.of(
      context,
    ).speed.scale(_spec.enter.duration);
    if (hint == null) {
      _shown.reverse();
      return;
    }
    if (_hint != hint) _shown.value = 0;
    // It may be told while a frame is built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _skin.sideHint.value == hint) {
        setState(() => _hint = hint);
      }
    });
    _shown.forward();
  }

  /// The button that is pointed at, from the middle of the record button.
  Rect? _target(RecordSideHint hint) {
    final style = _skin.style;
    final lock = style.lock;
    if (lock == null) return null;
    Rect pill(RecordMoment moment) =>
        RecordLockFrame.at(moment, style, lock).pill;
    return switch (hint) {
      RecordSideHint.lock || RecordSideHint.pause => pill(_skin.lockMoment),
      RecordSideHint.viewOnce || RecordSideHint.viewOnceOn =>
        style.preview.once?.rectOver(pill(_skin.onceMoment)),
    };
  }

  String _words(BuildContext context, RecordSideHint hint) {
    final strings = ChromeStringsScope.recordOf(context);
    return switch (hint) {
      RecordSideHint.lock => strings.slideToLock,
      RecordSideHint.pause => strings.pauseHint,
      RecordSideHint.viewOnce => strings.viewOnceHint,
      RecordSideHint.viewOnceOn => switch (_skin.record.value.kind) {
        RecordKind.voice => strings.viewOnceVoiceOn,
        RecordKind.round => strings.viewOnceRoundOn,
      },
    };
  }

  /// How far it is from the button to the side of the screen the hint is on.
  double _room(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final row = _skin.dotPlace;
    // The row starts at that side, or near it.
    return row == null ? width : math.min(width, row.dx.abs());
  }

  @override
  Widget build(BuildContext context) {
    final hint = _hint;
    if (hint == null) return const SizedBox.shrink();
    final spec = _spec;
    final metrics = spec.box;
    final direction = Directionality.of(context);
    final isMirrored = direction == TextDirection.rtl;
    final box =
        widget.builder?.call(context, _skin) ??
        _HintBox(text: _words(context, hint), spec: spec);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: Listenable.merge([_shown, _skin]),
        builder: (context, child) {
          final target = _target(hint);
          if (target == null) return const SizedBox.shrink();
          final curve = _shown.status == AnimationStatus.reverse
              ? spec.enter.curve.flipped
              : spec.enter.curve;
          final t = curve.transform(_shown.value);
          const extent = ChatRecordButton.extent;
          final room = _room(context) - target.width / 2 - spec.gap - spec.side;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              PositionedDirectional(
                end: extent.width / 2 - target.left + spec.gap,
                top: extent.height / 2 + target.center.dy,
                child: FractionalTranslation(
                  translation: const Offset(0, -0.5),
                  child: Opacity(
                    opacity: t.clamp(0, 1),
                    child: Transform.scale(
                      scale: spec.enterScale + (1 - spec.enterScale) * t,
                      alignment: isMirrored
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: math.max(
                            0,
                            math.min(room, metrics.maxWidth + spec.arrow.width),
                          ),
                        ),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
        child: box,
      ),
    );
  }
}

class _HintBox extends StatelessWidget {
  const _HintBox({required this.text, required this.spec});

  final String text;
  final RecordSideHintSpec spec;

  @override
  Widget build(BuildContext context) {
    final panel = ChromeThemeScope.panelOf(context);
    final metrics = spec.box;
    return CustomPaint(
      painter: RecordSideHintPainter(
        spec: spec,
        color: panel.tooltipFill,
        isMirrored: Directionality.of(context) == TextDirection.rtl,
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          metrics.padding.left,
          metrics.padding.top,
          metrics.padding.right + spec.arrow.width,
          metrics.padding.bottom,
        ),
        child: Semantics(
          liveRegion: true,
          child: Text(
            text,
            maxLines: metrics.maxLines,
            overflow: TextOverflow.ellipsis,
            style: ChromeTypography.of(
              context,
            ).copyWith(fontSize: metrics.fontSize, color: panel.tooltipText),
          ),
        ),
      ),
    );
  }
}

/// Draws the box of a hint beside a button: its whole end is an arrow while it
/// has one line, and with more a small one sticks out of it.
final class RecordSideHintPainter extends CustomPainter {
  /// A painter of the box of [spec].
  const RecordSideHintPainter({
    required this.spec,
    required this.color,
    required this.isMirrored,
  });

  /// The measures.
  final RecordSideHintSpec spec;

  /// The colour.
  final Color color;

  /// Whether it points to the left.
  final bool isMirrored;

  /// A box as high as this has more than one line.
  static const double _twoLines = 44;

  @override
  void paint(Canvas canvas, Size size) {
    if (isMirrored) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final width = size.width - spec.arrow.width;
    canvas.drawPath(
      size.height < _twoLines
          ? _chevron(width, size.height)
          : _tailed(width, size.height),
      Paint()..color = color,
    );
  }

  Path _tailed(double w, double h) {
    final Size(width: length, height: base) = spec.arrow;
    final round = Radius.circular(math.min(h / 2, spec.box.radius));
    final near = Radius.circular(
      math.min(round.x, math.max(4, h / 2 - base / 2)),
    );
    final y = h / 2;
    return Path()
      ..addRRect(
        RRect.fromLTRBAndCorners(
          0,
          0,
          w,
          h,
          topLeft: round,
          bottomLeft: round,
          topRight: near,
          bottomRight: near,
        ),
      )
      ..moveTo(w - 1, y - base / 2)
      ..lineTo(w, y - base / 2)
      ..cubicTo(w, y - base * 0.2, w + length, y - base * 0.18, w + length, y)
      ..cubicTo(w + length, y + base * 0.18, w, y + base * 0.2, w, y + base / 2)
      ..lineTo(w - 1, y + base / 2)
      ..close();
  }

  Path _chevron(double w, double h) {
    final middle = h / 2;
    final length = spec.arrow.width;
    const corner = 7.0;
    const tip = 4.0;
    // The point lies past the round tip.
    final half = math.atan2(length, middle);
    final x = w + length - 2 + tip / math.sin(half) - tip;
    final edge = Offset(x - w, middle);
    final way = edge / edge.distance;
    final path = Path()..moveTo(middle, 0);
    void turn(Offset at, Offset from, Offset to, double r) {
      final angle = math.acos((from.dx * to.dx + from.dy * to.dy).clamp(-1, 1));
      final t = r * math.tan(angle / 2);
      final k = 4 / 3 * math.tan(angle / 4) * r;
      final a = at - from * t;
      final b = at + to * t;
      final c = a + from * k;
      final d = b - to * k;
      path
        ..lineTo(a.dx, a.dy)
        ..cubicTo(c.dx, c.dy, d.dx, d.dy, b.dx, b.dy);
    }

    final back = Offset(-way.dx, way.dy);
    turn(Offset(w, 0), const Offset(1, 0), way, corner);
    turn(Offset(x, middle), way, back, tip);
    turn(Offset(w, h), back, const Offset(-1, 0), corner);
    return path
      ..lineTo(middle, h)
      ..arcTo(Rect.fromLTWH(0, 0, h, h), math.pi / 2, math.pi, false)
      ..close();
  }

  @override
  bool shouldRepaint(RecordSideHintPainter oldDelegate) =>
      oldDelegate.spec != spec ||
      oldDelegate.color != color ||
      oldDelegate.isMirrored != isMirrored;
}
