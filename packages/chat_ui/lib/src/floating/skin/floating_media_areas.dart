import 'package:chat_ui/src/floating/floating_media_layout.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The areas of one window its screens report for the floats over them. The
/// host makes one a window and gives it to both sides.
final class FloatingMediaAreas extends ChangeNotifier {
  final Map<Object, FloatingMediaArea> _areas = {};
  bool _isDisposed = false;

  /// The areas now.
  List<FloatingMediaArea> get areas => List.unmodifiable(_areas.values);

  /// [reporter] has [area]; null for none any more.
  void report(Object reporter, FloatingMediaArea? area) {
    if (_isDisposed || _areas[reporter] == area) return;
    area == null ? _areas.remove(reporter) : _areas[reporter] = area;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

/// Reports the box of [child], a screen's list between its bars, to [areas].
class FloatingMediaAreaBox extends StatefulWidget {
  /// The area [id] at [child].
  const FloatingMediaAreaBox({
    required this.areas,
    required this.id,
    required this.child,
    this.isMain = false,
    super.key,
  });

  /// Where it is told.
  final FloatingMediaAreas areas;

  /// Its name: a column's.
  final String id;

  /// Whether floats come here first.
  final bool isMain;

  /// The list.
  final Widget child;

  @override
  State<FloatingMediaAreaBox> createState() => _FloatingMediaAreaBoxState();
}

class _FloatingMediaAreaBoxState extends State<FloatingMediaAreaBox> {
  bool _isShown = true;
  bool _isWatching = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A screen under another one has no area.
    _isShown = TickerMode.valuesOf(context).enabled;
    _watch();
  }

  @override
  void didUpdateWidget(FloatingMediaAreaBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.areas, widget.areas)) _leave(oldWidget.areas);
  }

  @override
  void dispose() {
    _leave(widget.areas);
    super.dispose();
  }

  // The tree is being built or taken down: who listens hears after it.
  void _leave(FloatingMediaAreas areas) => SchedulerBinding.instance
      .addPostFrameCallback((_) => areas.report(this, null));

  // Looks once a frame, for as long as there are frames: it asks for none.
  void _watch() {
    if (_isWatching) return;
    _isWatching = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _isWatching = false;
      if (!mounted) return;
      final box = context.findRenderObject();
      widget.areas.report(
        this,
        _isShown && box is RenderBox && box.hasSize
            ? FloatingMediaArea(
                id: widget.id,
                rect: MatrixUtils.transformRect(
                  box.getTransformTo(null),
                  Offset.zero & box.size,
                ),
                isMain: widget.isMain,
              )
            : null,
      );
      if (_isShown) _watch();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
