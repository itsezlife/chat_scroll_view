import 'package:chat_ui/src/player/player_bar_controller.dart';
import 'package:chat_ui/src/player/skin/player_bar_panel.dart';
import 'package:chat_ui/src/player/skin/player_bar_slots.dart';
import 'package:chat_ui/src/player/skin/player_bar_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/scheduler.dart' show SchedulerPhase;
import 'package:flutter/widgets.dart';

/// Lays [stack], which holds the player bar, out with [child].
typedef PlayerBarShellBuilder =
    Widget Function(BuildContext context, Widget stack, Widget child);

/// The player bar once over a whole app or window, on a header panel stack of
/// its own: a desktop's window, a browser's app. A phone's screens have a
/// stack each instead, and give it a `PlayerBarPanel`'s rows.
///
/// [child] is laid out in what the bar leaves it, all of the room while
/// nothing plays.
class PlayerBarShell extends StatefulWidget {
  /// The bar over [child].
  const PlayerBarShell({
    required this.bar,
    required this.style,
    required this.panels,
    required this.child,
    this.panelStyle,
    this.slots = const PlayerBarSlots(),
    this.builder,
    super.key,
  });

  /// The bar.
  final PlayerBarController bar;

  /// How its row looks.
  final PlayerBarStyle style;

  /// The rules of the stack.
  final HeaderPanelPolicy panels;

  /// How the stack looks; null for the platform's.
  final HeaderPanelStyle? panelStyle;

  /// The parts the host draws.
  final PlayerBarSlots slots;

  /// Lays the two out; null puts the bar on top.
  final PlayerBarShellBuilder? builder;

  /// The app.
  final Widget child;

  @override
  State<PlayerBarShell> createState() => _PlayerBarShellState();
}

class _PlayerBarShellState extends State<PlayerBarShell>
    with SingleTickerProviderStateMixin {
  late PlayerBarPanel _panel;
  HeaderPanelController? _stack;

  @override
  void initState() {
    super.initState();
    _panel = _makePanel();
  }

  PlayerBarPanel _makePanel() =>
      PlayerBarPanel(bar: widget.bar, style: widget.style, slots: widget.slots)
        ..addListener(_onPanel);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _panel.width = ChromeWidthClass.of(context);
    // What plays already stands there from the first frame.
    _stack ??= HeaderPanelController(
      vsync: this,
      policy: widget.panels,
      rows: _panel.rows,
    );
  }

  @override
  void didUpdateWidget(PlayerBarShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bar != widget.bar || oldWidget.slots != widget.slots) {
      final width = _panel.width;
      _panel.dispose();
      _panel = _makePanel()..width = width;
      _onPanel();
    } else {
      _panel.style = widget.style;
    }
    if (oldWidget.panels != widget.panels) {
      _afterBuild(() => _stack?.policy = widget.panels);
    }
  }

  void _onPanel() {
    if (_stack == null) return;
    // A stack is not changed while widgets are built.
    WidgetsBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks
        ? _afterBuild(() => _stack?.update(_panel.rows, animate: false))
        : _stack!.update(_panel.rows);
  }

  void _afterBuild(VoidCallback act) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) act();
      });

  @override
  void dispose() {
    _panel.dispose();
    _stack?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stack = HeaderPanelStack(
      controller: _stack!,
      style: widget.panelStyle,
    );
    return widget.builder?.call(context, stack, widget.child) ??
        Column(
          children: [
            stack,
            Expanded(child: widget.child),
          ],
        );
  }
}
