import 'dart:async';

import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// The menu of a player's button, [child]: one at a time, opened by
/// [PlayerMenuAnchorState.open].
///
/// A finger that held the button goes on over the rows and picks the one it is
/// lifted on. A menu that a resting pointer opened goes once the pointer has
/// left it and the button.
class PlayerMenuAnchor extends StatefulWidget {
  /// The menu of [entries] at [child].
  const PlayerMenuAnchor({
    required this.menu,
    required this.follows,
    required this.entries,
    required this.child,
    this.onHold,
    this.onHover,
    this.onPressUnder,
    this.onClosed,
    super.key,
  });

  /// How it looks and where it stands.
  final PlayerBarMenuSpec menu;

  /// Tells that [entries] may have changed.
  final Listenable follows;

  /// Its rows now; null while there can be no menu, which closes one that is
  /// up.
  final List<ChromeMenuEntry>? Function(BuildContext context) entries;

  /// The button is held.
  final VoidCallback? onHold;

  /// A pointer rests on the button.
  final VoidCallback? onHover;

  /// The button was pressed while the menu that hovering opened lies over it.
  final VoidCallback? onPressUnder;

  /// The menu closed.
  final VoidCallback? onClosed;

  /// The button.
  final Widget child;

  @override
  State<PlayerMenuAnchor> createState() => PlayerMenuAnchorState();
}

/// The state of a [PlayerMenuAnchor].
class PlayerMenuAnchorState extends State<PlayerMenuAnchor> {
  ChromeMenuHandle? _menu;
  bool _isHeld = false;
  bool _isHovered = false;
  bool _isWatching = false;
  Timer? _leaving;

  /// Whether the menu is up.
  bool get isOpen => _menu != null;

  @override
  void initState() {
    super.initState();
    widget.follows.addListener(_onChange);
  }

  @override
  void didUpdateWidget(PlayerMenuAnchor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.follows == widget.follows) return;
    oldWidget.follows.removeListener(_onChange);
    close();
    widget.follows.addListener(_onChange);
  }

  @override
  void dispose() {
    widget.follows.removeListener(_onChange);
    _watchPointer(on: false);
    // Not while the tree is being taken down: the menu is in it.
    if (_menu case final menu?) scheduleMicrotask(menu.close);
    super.dispose();
  }

  void _onChange() {
    final menu = _menu;
    if (menu == null) return;
    final entries = widget.entries(context);
    entries == null ? menu.close() : menu.replaceEntries(entries);
  }

  Rect _anchor() {
    final button = context.findRenderObject()! as RenderBox;
    final page = Overlay.of(context).context.findRenderObject();
    return button.localToGlobal(Offset.zero, ancestor: page) & button.size;
  }

  /// Opens the menu, unless it is up or another page lies over the button.
  void open() {
    if (_menu != null || !(ModalRoute.isCurrentOf(context) ?? true)) return;
    final entries = widget.entries(context);
    if (entries == null) return;
    final menu = _menu = ChromeMenu.show(
      context,
      anchor: _anchor(),
      entries: entries,
      look: widget.menu.look,
      placement: widget.menu.placement,
      byHold: _isHeld,
    );
    _watchPointer(on: _isHovered);
    final onClosed = widget.onClosed;
    unawaited(
      menu.closed.then((_) {
        _menu = null;
        _watchPointer(on: false);
        onClosed?.call();
      }),
    );
  }

  /// Closes the menu.
  void close() => _menu?.close();

  void _watchPointer({required bool on}) {
    if (!on) _leaving?.cancel();
    if (on == _isWatching) return;
    _isWatching = on;
    final router = GestureBinding.instance.pointerRouter;
    on
        ? router.addGlobalRoute(_onPointer)
        : router.removeGlobalRoute(_onPointer);
  }

  void _onPointer(PointerEvent event) {
    final menu = _menu;
    if (menu == null) return;
    final isOnButton = _anchor().contains(event.position);
    if (event is PointerDownEvent && isOnButton) {
      return widget.onPressUnder?.call();
    }
    if (event is! PointerHoverEvent) return;
    if (isOnButton || menu.bounds.contains(event.position)) {
      _leaving?.cancel();
      _leaving = null;
    } else {
      _leaving ??= Timer(widget.menu.leaveAfter, () {
        _leaving = null;
        menu.close();
      });
    }
  }

  void _onHold(LongPressStartDetails details) {
    _isHeld = true;
    widget.onHold!();
    _isHeld = false;
  }

  void _onEnter(PointerEnterEvent event) {
    _isHovered = true;
    widget.onHover!();
    _isHovered = false;
  }

  @override
  Widget build(BuildContext context) {
    var button = widget.child;
    if (widget.onHold != null) {
      button = GestureDetector(
        onLongPressStart: _onHold,
        onLongPressMoveUpdate: (details) =>
            _menu?.track(details.globalPosition),
        onLongPressEnd: (_) => _menu?.release(),
        onLongPressCancel: () => _menu?.cancel(),
        child: button,
      );
    }
    if (widget.onHover == null) return button;
    // Not `opaque: false`: it lets the press through to what is under it too.
    return MouseRegion(onEnter: _onEnter, child: button);
  }
}
