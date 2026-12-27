import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chat_ui/src/view_once/skin/view_once_sparks.dart';
import 'package:chat_ui/src/view_once/skin/view_once_style.dart';
import 'package:chat_ui/src/view_once/view_once_state.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Where the sparks of something that burns down start now, and which way the
/// burning end looks, in radians.
typedef ViewOnceEmission = ({Rect from, double heading});

/// Something that burns down as the item plays: it repaints on each frame the
/// item moves, and lets sparks fly off the burning end.
///
/// The frames run while the item plays, while the surface comes or goes and
/// while there are sparks; a held item costs none.
class ViewOnceBurn extends StatefulWidget {
  /// Burns with [sparks], which start where [emits] says, painted by [painter].
  const ViewOnceBurn({
    required this.sparks,
    required this.emits,
    required this.painter,
    this.child,
    super.key,
  });

  /// How the sparks fly; null for none.
  final ViewOnceSparkLook? sparks;

  /// Where they start in a box of a size; null for none now.
  final ViewOnceEmission? Function(Size size) emits;

  /// Paints what burns and its sparks, over [child]; it repaints by the
  /// listenable.
  final CustomPainter Function(ViewOnceSparks? sparks, Listenable repaint)
  painter;

  /// What is under it.
  final Widget? child;

  @override
  State<ViewOnceBurn> createState() => _ViewOnceBurnState();
}

class _ViewOnceBurnState extends State<ViewOnceBurn>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0);
  Duration _last = Duration.zero;
  ViewOnceSparks? _sparks;
  ViewOnceScope? _scope;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = ViewOnceScope.of(context);
    if (!identical(scope.controller, _scope?.controller) ||
        !identical(scope.open, _scope?.open)) {
      _leave();
      _scope = scope;
      scope.controller.addListener(_look);
      scope.open.addListener(_look);
    }
    _scope = scope;
    _makeSparks();
    _look();
  }

  @override
  void didUpdateWidget(ViewOnceBurn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sparks != widget.sparks) _makeSparks();
  }

  void _makeSparks() {
    final look = widget.sparks;
    final isStill = ChromeMotionScope.of(context).speed.isInstant;
    if (look == null || isStill) {
      _sparks = null;
    } else if (!identical(_sparks?.look, look)) {
      _sparks = ViewOnceSparks(look);
    }
  }

  bool get _isBurning => switch (_scope?.controller.value) {
    ViewOnceState$Shown(:final phase) => phase == ViewOncePhase.playing,
    _ => false,
  };

  void _look() {
    if (!mounted) return;
    if (_isBurning && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
    _frame.value++;
  }

  void _tick(Duration time) {
    final passed = time - _last;
    _last = time;
    final sparks = _sparks;
    final size = context.size;
    if (sparks != null && size != null) {
      final emission = _isBurning ? widget.emits(size) : null;
      sparks.advance(
        passed,
        from: emission?.from,
        heading: emission?.heading ?? 0,
      );
    }
    _frame.value++;
    if (!_isBurning && (sparks == null || sparks.length == 0)) _ticker.stop();
  }

  void _leave() {
    _scope?.controller.removeListener(_look);
    _scope?.open.removeListener(_look);
  }

  @override
  void dispose() {
    _leave();
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: widget.painter(_sparks, _frame),
    child: widget.child ?? const SizedBox.expand(),
  );
}
