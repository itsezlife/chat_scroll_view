import 'dart:async';

import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/player_controls.dart';
import 'package:chat_ui/src/player/skin/player_bar_clock.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Takes hold of a player's position by a press anywhere on [child], the line,
/// and tells it to assistive technology.
///
/// The line runs from left to right in every language.
class PlayerSeekArea extends StatefulWidget {
  /// The area of [player]'s line over [child].
  const PlayerSeekArea({
    required this.player,
    required this.reading,
    required this.clock,
    required this.child,
    this.overhang = 0,
    this.onHover,
    this.onHold,
    super.key,
  });

  /// How much of the item a screen reader's step goes.
  static const double step = 0.05;

  /// Takes what the user does.
  final PlayerControls player;

  /// What the line shows.
  final PlayerReading reading;

  /// The item's position.
  final PlayerBarClock clock;

  /// How far the line starts and ends outside of this area; less than zero
  /// for a line shorter than it.
  final double overhang;

  /// A pointer came over it, or left it.
  final ValueChanged<bool>? onHover;

  /// It was taken hold of, or let go.
  final ValueChanged<bool>? onHold;

  /// The line.
  final Widget child;

  @override
  State<PlayerSeekArea> createState() => _PlayerSeekAreaState();
}

class _PlayerSeekAreaState extends State<PlayerSeekArea> {
  int? _pointer;

  @override
  void dispose() {
    if (_pointer != null) {
      // Not while the tree is being taken down: the player tells its listeners.
      scheduleMicrotask(widget.player.cancelSeek);
    }
    super.dispose();
  }

  Duration _positionAt(double dx) {
    final overhang = widget.overhang;
    final width = context.size!.width;
    final share = (dx + overhang) / (width + overhang * 2);
    return widget.reading.duration! * share.clamp(0.0, 1.0);
  }

  void _onDown(PointerDownEvent event) {
    if (_pointer != null || event.buttons != kPrimaryButton) return;
    _pointer = event.pointer;
    widget.player
      ..beginSeek()
      ..seekTo(_positionAt(event.localPosition.dx));
    widget.onHold?.call(true);
  }

  void _onMove(PointerMoveEvent event) {
    if (event.pointer == _pointer && widget.reading.canSeek) {
      widget.player.seekTo(_positionAt(event.localPosition.dx));
    }
  }

  void _onEnd(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    event is PointerUpEvent
        ? widget.player.endSeek()
        : widget.player.cancelSeek();
    widget.onHold?.call(false);
  }

  Duration _stepped(int steps) {
    final length = widget.reading.duration!;
    final to = widget.clock.position + length * (PlayerSeekArea.step * steps);
    return to < Duration.zero
        ? Duration.zero
        : to > length
        ? length
        : to;
  }

  void _stepBy(int steps) => widget.player
    ..beginSeek()
    ..seekTo(_stepped(steps))
    ..endSeek();

  @override
  Widget build(BuildContext context) {
    if (!widget.reading.canSeek) return IgnorePointer(child: widget.child);
    final media = ChromeStringsScope.mediaOf(context);
    return Semantics(
      slider: true,
      label: ChromeStringsScope.playerControlsOf(context).position,
      value: media.duration(widget.clock.position),
      increasedValue: media.duration(_stepped(1)),
      decreasedValue: media.duration(_stepped(-1)),
      onIncrease: () => _stepBy(1),
      onDecrease: () => _stepBy(-1),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => widget.onHover?.call(true),
        onExit: (_) => widget.onHover?.call(false),
        // The press is the line's at once: neither a swipe over the page nor
        // the text under it has a share in it.
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            EagerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                  () => EagerGestureRecognizer(
                    allowedButtonsFilter: (buttons) =>
                        buttons == kPrimaryButton,
                  ),
                  (_) {},
                ),
          },
          child: Listener(
            onPointerDown: _onDown,
            onPointerMove: _onMove,
            onPointerUp: _onEnd,
            onPointerCancel: _onEnd,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
