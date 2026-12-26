import 'package:chat_ui/src/view_once/message_row_form.dart';
import 'package:chat_ui/src/view_once/skin/spent_media_line.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeMotionScope;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The row of a message whose media may go once it is opened: [child] while it
/// is there, the line of a spent message after.
///
/// A row that is on the screen as its content goes turns: it gives up its
/// height, its end standing still, while the line comes in and what is left of
/// the content goes. A row built spent is the line at once, as it is under an
/// instant motion speed.
class SpentMediaRow extends StatefulWidget {
  /// A row of [form].
  const SpentMediaRow({
    required this.form,
    required this.style,
    required this.child,
    this.lineBuilder,
    super.key,
  });

  /// What the row is now.
  final MessageRowForm form;

  /// How the line looks and comes.
  final SpentMediaStyle style;

  /// The whole row of the content.
  final Widget child;

  /// Another line than [SpentMediaLine].
  final Widget Function(BuildContext context, MessageRowForm$Spent form)?
  lineBuilder;

  @override
  State<SpentMediaRow> createState() => _SpentMediaRowState();
}

class _SpentMediaRowState extends State<SpentMediaRow>
    with SingleTickerProviderStateMixin {
  // Most rows never turn while they are on the screen.
  AnimationController? _turn;
  CurvedAnimation? _height;

  // The content keeps its state into the turn.
  final GlobalKey _content = GlobalKey();

  double _from = 0;

  @override
  void didUpdateWidget(SpentMediaRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.form.isSpent == widget.form.isSpent) return;
    if (!widget.form.isSpent) {
      _end();
      return;
    }
    final time = ChromeMotionScope.of(context).speed.scale(widget.style.turn);
    final box = context.findRenderObject();
    if (time == Duration.zero || box is! RenderBox || !box.hasSize) return;
    _from = box.size.height;
    final turn = _turn = AnimationController(vsync: this, duration: time);
    _height = CurvedAnimation(parent: turn, curve: widget.style.turnCurve);
    turn
      ..addStatusListener((status) {
        if (status.isCompleted) setState(_end);
      })
      ..forward();
  }

  void _end() {
    _height?.dispose();
    _height = null;
    _turn?.dispose();
    _turn = null;
  }

  @override
  void dispose() {
    _end();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = KeyedSubtree(key: _content, child: widget.child);
    final form = widget.form;
    if (form is! MessageRowForm$Spent) return content;
    final line =
        widget.lineBuilder?.call(context, form) ??
        SpentMediaLine(kind: form.kind, style: widget.style);
    final turn = _turn;
    if (turn == null) return line;
    return ClipRect(
      child: _Turning(
        from: _from,
        height: _height!,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: FadeTransition(
                    // It has left before the line stands.
                    opacity: turn.drive(
                      Tween<double>(
                        begin: 1,
                        end: 0,
                      ).chain(CurveTween(curve: const Interval(0, 0.5))),
                    ),
                    child: content,
                  ),
                ),
              ),
            ),
            FadeTransition(opacity: turn, child: line),
          ],
        ),
      ),
    );
  }
}

/// [child], as high as the way from [from] to its own height is at [height],
/// at the end of it.
class _Turning extends SingleChildRenderObjectWidget {
  const _Turning({
    required this.from,
    required this.height,
    required Widget super.child,
  });

  final double from;
  final Animation<double> height;

  @override
  _RenderTurning createRenderObject(BuildContext context) =>
      _RenderTurning(from, height);

  @override
  void updateRenderObject(BuildContext context, _RenderTurning renderObject) =>
      renderObject
        ..from = from
        ..height = height;
}

class _RenderTurning extends RenderShiftedBox {
  _RenderTurning(this._from, this._height) : super(null);

  double _from;
  set from(double value) {
    if (value == _from) return;
    _from = value;
    markNeedsLayout();
  }

  Animation<double> _height;
  set height(Animation<double> value) {
    if (value == _height) return;
    if (attached) _height.removeListener(markNeedsLayout);
    _height = value;
    if (attached) _height.addListener(markNeedsLayout);
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _height.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _height.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    final child = this.child!
      ..layout(constraints.loosen(), parentUsesSize: true);
    final own = child.size.height;
    size = constraints.constrain(
      Size(constraints.maxWidth, _from + (own - _from) * _height.value),
    );
    (child.parentData! as BoxParentData).offset = Offset(0, size.height - own);
  }
}
