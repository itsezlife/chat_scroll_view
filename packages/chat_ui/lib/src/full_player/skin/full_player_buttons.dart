import 'dart:async';

import 'package:chat_ui/src/full_player/full_player_seams.dart';
import 'package:chat_ui/src/full_player/full_player_state.dart';
import 'package:chat_ui/src/full_player/skin/full_player_slots.dart';
import 'package:chat_ui/src/full_player/skin/full_player_specs.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/skin/player_bar_controls.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chat_ui/src/player/skin/player_menu_anchor.dart';
import 'package:chat_ui/src/player/skin/player_order_menu.dart';
import 'package:chat_ui/src/player/skin/player_repeat_menu.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_player/mpx_player.dart'
    show PlaybackItem, PlaybackOrder, PlaybackRepeat;

/// A button of the full player: a glyph in its room, with its press.
class FullPlayerButton extends StatelessWidget {
  /// A button named [label].
  const FullPlayerButton({
    required this.ink,
    required this.label,
    required this.onTap,
    required this.child,
    super.key,
  });

  /// The radius of the press on it.
  final double ink;

  /// What a screen reader says.
  final String label;

  /// Hears a press; null while there is nothing to do.
  final VoidCallback? onTap;

  /// The glyph.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final color = ChromeThemeScope.fullPlayerOf(context).ink;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: ChromeInk(
        color: color,
        hoverColor: color,
        circleRadius: ink,
        onTap: onTap,
        child: Center(child: ExcludeSemantics(child: child)),
      ),
    );
  }
}

/// Play and pause.
class FullPlayerToggleButton extends StatelessWidget {
  /// The button of [view] by [spec].
  const FullPlayerToggleButton({
    required this.view,
    required this.spec,
    super.key,
  });

  /// What it is of.
  final FullPlayerView view;

  /// Its size.
  final FullPlayerButtonSpec spec;

  @override
  Widget build(BuildContext context) {
    final phase = view.shown.phase;
    final strings = ChromeStringsScope.playerControlsOf(context);
    return FullPlayerButton(
      ink: spec.ink,
      label: switch (phase) {
        PlayerBarPhase.playing || PlayerBarPhase.loading => strings.pause,
        PlayerBarPhase.paused => strings.play,
        PlayerBarPhase.failed => strings.retry,
      },
      onTap: view.full.toggle,
      child: OverflowBox(
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        child: PlayerBarToggleGlyph(
          phase: phase,
          spec: view.style.controls.toggle,
          color: ChromeThemeScope.fullPlayerOf(context).icon,
        ),
      ),
    );
  }
}

/// To the next track or the previous: a press steps, a hold runs through the
/// track.
class FullPlayerStepButton extends StatefulWidget {
  /// The button of [view] by [spec].
  const FullPlayerStepButton({
    required this.view,
    required this.spec,
    required this.isForward,
    super.key,
  });

  /// What it is of.
  final FullPlayerView view;

  /// Its size.
  final FullPlayerButtonSpec spec;

  /// Whether it goes to the next one.
  final bool isForward;

  @override
  State<FullPlayerStepButton> createState() => _FullPlayerStepButtonState();
}

class _FullPlayerStepButtonState extends State<FullPlayerStepButton> {
  int? _pointer;

  void _onDown(PointerDownEvent event) {
    if (_pointer != null || event.buttons != kPrimaryButton) return;
    _pointer = event.pointer;
    widget.view.full.pressStep(isForward: widget.isForward);
  }

  void _onUp(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    // The button's own tap comes first, and releases it.
    scheduleMicrotask(widget.view.full.cancelStep);
  }

  // The press left the button: no step comes of it.
  void _onHighlight(bool isShown) {
    if (!isShown && _pointer != null && !widget.view.full.isScanning) {
      widget.view.full.cancelStep();
    }
  }

  void _onTap() {
    final full = widget.view.full;
    if (_isPressed) return full.releaseStep();
    widget.isForward ? full.next() : full.previous();
  }

  bool get _isPressed => _pointer != null || _wasPointer;
  bool _wasPointer = false;

  @override
  void dispose() {
    if (_pointer != null) scheduleMicrotask(widget.view.full.cancelStep);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = widget.view.shown;
    final isOpen = widget.isForward ? shown.hasNext : shown.hasPrevious;
    final tokens = ChromeThemeScope.fullPlayerOf(context);
    final strings = ChromeStringsScope.playerControlsOf(context);
    return Listener(
      onPointerDown: (event) {
        _wasPointer = true;
        _onDown(event);
      },
      onPointerUp: (event) {
        _onUp(event);
        scheduleMicrotask(() => _wasPointer = false);
      },
      onPointerCancel: (event) {
        _onUp(event);
        _wasPointer = false;
      },
      child: Semantics(
        button: true,
        // A greyed one is still held to run through the track.
        enabled: isOpen,
        label: widget.isForward ? strings.next : strings.previous,
        child: ChromeInk(
          color: tokens.ink,
          hoverColor: tokens.ink,
          circleRadius: widget.spec.ink,
          onHighlightChanged: _onHighlight,
          onTap: _onTap,
          child: Center(
            child: ExcludeSemantics(
              child: widget.view.style.controls.transport.hasFullSteps
                  ? FullPlayerStepGlyph(
                      isForward: widget.isForward,
                      size: widget.spec.glyph,
                      color: isOpen ? tokens.icon : tokens.iconOff,
                    )
                  : ChromeIcon(
                      widget.isForward
                          ? ChromeIconId.skipNext
                          : ChromeIconId.skipPrevious,
                      size: widget.spec.glyph,
                      color: isOpen ? tokens.icon : tokens.iconOff,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The full glyph of a step: a triangle against a bar.
class FullPlayerStepGlyph extends StatelessWidget {
  /// The glyph in [color], in a square of [size].
  const FullPlayerStepGlyph({
    required this.isForward,
    required this.size,
    required this.color,
    super.key,
  });

  /// Whether it is that of the next one.
  final bool isForward;

  /// The side of its square.
  final double size;

  /// Its colour.
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _StepPainter(isForward: isForward, color: color),
  );
}

class _StepPainter extends CustomPainter {
  const _StepPainter({required this.isForward, required this.color});

  final bool isForward;
  final Color color;

  // Of the previous one, in a square of 24: the bar at the left, the
  // triangle's tip against it, its corners round.
  static final Path _glyph = Path()
    ..addRRect(
      RRect.fromLTRBR(3.65, 3.65, 6.15, 20.35, const Radius.circular(0.9)),
    )
    ..moveTo(18.9, 5.3)
    ..quadraticBezierTo(20.35, 4.4, 20.35, 6.1)
    ..lineTo(20.35, 17.9)
    ..quadraticBezierTo(20.35, 19.6, 18.9, 18.7)
    ..lineTo(9.1, 12.75)
    ..quadraticBezierTo(7.9, 12, 9.1, 11.25)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    if (isForward) {
      canvas
        ..translate(24, 0)
        ..scale(-1, 1);
    }
    canvas.drawPath(_glyph, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_StepPainter oldDelegate) =>
      oldDelegate.isForward != isForward || oldDelegate.color != color;
}

/// The buttons of repeat and of the order: each goes through what is offered,
/// or one button has a menu of both.
class FullPlayerModeButton extends StatefulWidget {
  /// The button of [view] by [spec], for its part.
  const FullPlayerModeButton({
    required this.view,
    required this.spec,
    this.slots = const FullPlayerSlots(),
    this.opensMenu = false,
    super.key,
  });

  /// What it is of.
  final FullPlayerView view;

  /// Its size, and which part it is.
  final FullPlayerButtonSpec spec;

  /// The host's own menu rows.
  final FullPlayerSlots slots;

  /// Whether a button of one of them has a menu too.
  final bool opensMenu;

  @override
  State<FullPlayerModeButton> createState() => _FullPlayerModeButtonState();
}

class _FullPlayerModeButtonState extends State<FullPlayerModeButton> {
  final GlobalKey<PlayerMenuAnchorState> _menu = GlobalKey();

  PlayerBarMenuSpec get _spec =>
      widget.view.style.modeMenu ?? widget.view.style.menu;

  List<ChromeMenuEntry>? _entries(BuildContext context) {
    final FullPlayerView(:full, :style) = widget.view;
    final shown = full.value;
    if (shown is! FullPlayerState$Open) return null;
    // Where choosing the active one again turns it off, no row is for off.
    final hasOff = !full.policy.resetsWhenChosenAgain;
    final part = widget.spec.part;
    final repeats = [
      if (part != FullPlayerPart.order &&
          shown.controls.contains(FullPlayerControl.repeat))
        for (final repeat in const [
          PlaybackRepeat.off,
          PlaybackRepeat.one,
          PlaybackRepeat.all,
        ])
          if (full.policy.queue.repeats.contains(repeat) &&
              (hasOff || repeat != PlaybackRepeat.off))
            repeat,
    ];
    final orders = [
      if (part != FullPlayerPart.repeat &&
          shown.controls.contains(FullPlayerControl.order))
        for (final order in const [
          PlaybackOrder.normal,
          PlaybackOrder.shuffled,
          PlaybackOrder.reversed,
        ])
          if (full.policy.queue.orders.contains(order) &&
              (hasOff || order != PlaybackOrder.normal))
            order,
    ];
    final groups = [
      if (repeats.isNotEmpty)
        PlayerRepeatMenu.entries(
          context,
          offered: repeats,
          active: shown.repeat,
          menu: _spec,
          onChosen: full.chooseRepeat,
        ),
      for (final order
          in hasOff
              ? [orders]
              : [
                  for (final o in orders) [o],
                ])
        if (order.isNotEmpty)
          PlayerOrderMenu.entries(
            context,
            offered: order,
            active: shown.order,
            menu: _spec,
            onChosen: full.chooseOrder,
          ),
    ];
    final stock = <ChromeMenuEntry>[
      for (final (index, group) in groups.indexed) ...[
        if (index > 0) const ChromeMenuEntry.gap(),
        ...group,
      ],
    ];
    return widget.slots.modeEntries?.call(
          context,
          FullPlayerView(full: full, shown: shown, style: style),
          stock,
        ) ??
        stock;
  }

  void _onTap() {
    final full = widget.view.full;
    switch (widget.spec.part) {
      case FullPlayerPart.repeat when !widget.opensMenu:
        full.cycleRepeat();
      case FullPlayerPart.order when !widget.opensMenu:
        full.cycleOrder();
      default:
        _menu.currentState?.open();
    }
  }

  @override
  Widget build(BuildContext context) {
    final FullPlayerView(:full, :shown) = widget.view;
    final spec = widget.spec;
    final tokens = ChromeThemeScope.fullPlayerOf(context);
    final strings = ChromeStringsScope.playerControlsOf(context);
    final isRepeating = shown.repeat != PlaybackRepeat.off;
    final isOrdered = shown.order != PlaybackOrder.normal;
    final repeat = (
      icon: PlayerRepeatMenu.iconOf(shown.repeat),
      label: PlayerRepeatMenu.labelOf(strings, shown.repeat),
      isOn: isRepeating,
    );
    final order = (
      icon: PlayerOrderMenu.iconOf(shown.order),
      label: PlayerOrderMenu.labelOf(strings, shown.order),
      isOn: isOrdered,
    );
    final said = switch (spec.part) {
      FullPlayerPart.repeat => [repeat],
      FullPlayerPart.order => [order],
      _ => [if (isRepeating || !isOrdered) repeat, if (isOrdered) order],
    };
    // Two of them share the button, each smaller.
    final size = said.length > 1 ? spec.glyph * 0.75 : spec.glyph;
    return PlayerMenuAnchor(
      key: _menu,
      menu: _spec,
      follows: full,
      entries: _entries,
      child: FullPlayerButton(
        ink: spec.ink,
        label: said.map((one) => one.label).join(', '),
        onTap: _onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final one in said)
              ChromeIcon(
                one.icon,
                size: size,
                color: one.isOn
                    ? tokens.active
                    : spec.part == FullPlayerPart.modes
                    ? tokens.icon
                    : tokens.iconIdle,
              ),
          ],
        ),
      ),
    );
  }
}

/// What can be done with a track: in a menu, or by the button itself where it
/// is one thing alone.
class FullPlayerActionsButton extends StatefulWidget {
  /// The button for [item] of [view].
  const FullPlayerActionsButton({
    required this.view,
    required this.item,
    required this.spec,
    this.slots = const FullPlayerSlots(),
    this.isRow = false,
    this.child,
    super.key,
  });

  /// What it is of.
  final FullPlayerView view;

  /// The track.
  final PlaybackItem item;

  /// Its size.
  final FullPlayerButtonSpec spec;

  /// The host's own menu rows.
  final FullPlayerSlots slots;

  /// Whether it is the button of a row, which is quieter and never offers
  /// another device.
  final bool isRow;

  /// What opens the menu in place of a button, by [FullPlayerActionsState.open]
  /// and [FullPlayerActionsState.track].
  final Widget? child;

  @override
  State<FullPlayerActionsButton> createState() => FullPlayerActionsState();
}

/// The state of a [FullPlayerActionsButton].
class FullPlayerActionsState extends State<FullPlayerActionsButton> {
  final GlobalKey<PlayerMenuAnchorState> _menu = GlobalKey();

  /// Opens the menu, unless it is up or there is nothing in it.
  void open() => _menu.currentState?.open();

  static ChromeIconId _iconOf(FullPlayerAction action) => switch (action) {
    FullPlayerAction.forward => ChromeIconId.forward,
    FullPlayerAction.share => ChromeIconId.share,
    FullPlayerAction.save => ChromeIconId.save,
    FullPlayerAction.showInChat => ChromeIconId.preview,
  };

  static String _labelOf(FullPlayerStrings strings, FullPlayerAction action) =>
      switch (action) {
        FullPlayerAction.forward => strings.forward,
        FullPlayerAction.share => strings.share,
        FullPlayerAction.save => strings.save,
        FullPlayerAction.showInChat => strings.showInChat,
      };

  List<ChromeMenuEntry>? _entries(BuildContext context) {
    final full = widget.view.full;
    final shown = full.value;
    if (shown is! FullPlayerState$Open) return null;
    final strings = ChromeStringsScope.fullPlayerOf(context);
    final menu = widget.view.style.menu;
    final open = full.actionsOf(widget.item);
    ChromeMenuEntry row(FullPlayerAction action) => ChromeMenuEntry.action(
      id: 'full-player-${action.name}',
      label: _labelOf(strings, action),
      icon: menu.hasIcons ? ChromeIcon(_iconOf(action)) : null,
      onSelected: () => full.act(action, item: widget.item),
    );
    final rest = [
      for (final action in FullPlayerAction.values)
        if (action != FullPlayerAction.save && open.contains(action))
          row(action),
      if (!widget.isRow)
        if (shown.cast case final cast
            when cast is! PlayerCastState$Unavailable)
          ChromeMenuEntry.action(
            id: 'full-player-cast',
            label: switch (cast) {
              PlayerCastState$Connected(:final device) => strings.castingTo(
                device,
              ),
              _ => strings.cast,
            },
            icon: menu.hasIcons ? const ChromeIcon(ChromeIconId.cast) : null,
            accented: cast is PlayerCastState$Connected,
            onSelected: full.chooseCast,
          ),
    ];
    final stock = <ChromeMenuEntry>[
      if (open.contains(FullPlayerAction.save)) ...[
        row(FullPlayerAction.save),
        if (rest.isNotEmpty) const ChromeMenuEntry.gap(),
      ],
      ...rest,
    ];
    final entries =
        widget.slots.actionEntries?.call(
          context,
          FullPlayerView(full: full, shown: shown, style: widget.view.style),
          widget.item,
          stock,
        ) ??
        stock;
    return entries.isEmpty ? null : entries;
  }

  @override
  Widget build(BuildContext context) {
    final FullPlayerView(:full, :shown) = widget.view;
    final tokens = ChromeThemeScope.fullPlayerOf(context);
    final strings = ChromeStringsScope.fullPlayerOf(context);
    final only =
        !widget.isRow &&
            widget.slots.actionEntries == null &&
            full.policy.actions.length == 1 &&
            shown.cast is PlayerCastState$Unavailable
        ? full.policy.actions.single
        : null;
    final (icon, label, onTap) = switch (only) {
      final action? => (
        _iconOf(action),
        _labelOf(strings, action),
        () => full.act(action, item: widget.item),
      ),
      null => (ChromeIconId.more, strings.more, open),
    };
    return PlayerMenuAnchor(
      key: _menu,
      menu: widget.view.style.menu,
      follows: full,
      entries: _entries,
      child:
          widget.child ??
          FullPlayerButton(
            ink: widget.spec.ink,
            label: label,
            onTap: onTap,
            child: ChromeIcon(
              icon,
              size: widget.spec.glyph,
              color: widget.isRow ? tokens.iconIdle : tokens.icon,
            ),
          ),
    );
  }
}
