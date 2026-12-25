import 'dart:async';
import 'dart:math' as math;

import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart'
    show ValueChanged, clampDouble, immutable;
import 'package:flutter/rendering.dart';

/// How much of the quick reaction's control shows.
enum QuickReactionStage {
  /// None.
  hidden(1 / 3),

  /// At rest, the pointer in the message.
  shown(2 / 3),

  /// The pointer is by it.
  near(1),

  /// Grown into the list of reactions.
  open(1);

  const QuickReactionStage(this.scale);

  /// The control's size, as a part of its full one.
  final double scale;
}

/// A message the pointer is in, for its quick reaction control. Places are
/// from the bubble's top left.
@immutable
final class QuickReactionSpot {
  /// The spot of [message], its bubble [bubble] large.
  const QuickReactionSpot({
    required this.message,
    required this.bubble,
    required this.bounds,
    required this.reactions,
    required this.onLeft,
    this.link,
  });

  /// The message.
  final Object message;

  /// The bubble's size.
  final Size bubble;

  /// What of the chat is seen.
  final Rect bounds;

  /// What the control offers, the quick reaction first.
  final List<Reaction> reactions;

  /// Whether the control is at the bubble's left edge: a bubble laid at the
  /// right.
  final bool onLeft;

  /// What the drawn control follows; none in a test of the rules alone.
  final LayerLink? link;
}

/// The **quick reaction control** of a chat under a pointer: a round button
/// at a message's corner that grows into the list of reactions it offers.
///
/// | The pointer | The control |
/// | --- | --- |
/// | rests in a message for [showDelay] | shows |
/// | is within [reach] of it | at full size |
/// | rests on it for [openDelay] | grows into the list |
/// | is out of the message and of the control for [hideDelay] | goes |
/// | leaves the list | goes at once |
/// | is in another message | goes at once, and waits [showDelay] there |
/// | presses a reaction | chooses it, and the control goes |
///
/// It draws nothing: `QuickReactionLayer` does, and `QuickReactionArea`
/// reports the pointer. A second press of a burst finds the control gone.
///
/// Who creates it MUST [dispose] it; every call after that is a silent no-op.
/// A listener is told once however often it was added, MAY add and remove
/// listeners while told, and hears nothing of a call that changes nothing.
final class QuickReactionController {
  /// A control telling [onChosen] what was pressed.
  QuickReactionController({required this.onChosen});

  /// Called with the message, the reaction and where its picture was on the
  /// screen.
  final void Function(Object message, Reaction reaction, Rect picture) onChosen;

  /// The control at rest and full size.
  static const Size size = Size(36, 32);

  /// The side of a reaction's picture.
  static const double picture = 22;

  /// From one reaction of the list to the next.
  static const double step = 28;

  /// The room at each end of the list.
  static const double endRoom = 2;

  /// The most the list adds to the control's height; the rest is scrolled
  /// to.
  static const double maxAdded = 100;

  /// How far around the control the pointer is by it.
  static const double reach = 10;

  /// The most one turn of the wheel scrolls.
  static const double maxTurn = 2 * step;

  /// How far past the bubble's side edge its centre is.
  static const double pastSide = 7;

  /// How far above the bubble's bottom its centre is.
  static const double aboveBottom = 9;

  /// The least room between its edge and the side of the chat.
  static const double sideRoom = 4;

  /// See the table.
  static const Duration showDelay = Duration(milliseconds: 300);

  /// See the table.
  static const Duration openDelay = Duration(milliseconds: 25);

  /// See the table.
  static const Duration hideDelay = Duration(milliseconds: 300);

  QuickReactionSpot? _spot;
  QuickReactionSpot? _next;
  Offset? _pointer;
  Timer? _$show;
  Timer? _$open;
  Timer? _$hide;
  QuickReactionStage _stage = QuickReactionStage.hidden;
  bool _up = false;
  bool _onControl = false;
  double _scroll = 0;

  final List<ValueChanged<QuickReactionStage>> _stageListeners = [];
  final List<ValueChanged<double>> _scrollListeners = [];
  bool _isDisposed = false;

  /// Whether [dispose] was called.
  bool get isDisposed => _isDisposed;

  /// Calls [listener] with each new [stage]; [spot] and the places are those
  /// of it by then.
  void addStageListener(ValueChanged<QuickReactionStage> listener) =>
      _add(_stageListeners, listener);

  /// Stops [addStageListener].
  void removeStageListener(ValueChanged<QuickReactionStage> listener) =>
      _stageListeners.remove(listener);

  /// Calls [listener] with each new [scroll] of the open list.
  void addScrollListener(ValueChanged<double> listener) =>
      _add(_scrollListeners, listener);

  /// Stops [addScrollListener].
  void removeScrollListener(ValueChanged<double> listener) =>
      _scrollListeners.remove(listener);

  void _add<T>(List<ValueChanged<T>> listeners, ValueChanged<T> listener) {
    if (_isDisposed || listeners.contains(listener)) return;
    listeners.add(listener);
  }

  static void _tell<T>(List<ValueChanged<T>> listeners, T value) {
    for (final listener in List.of(listeners, growable: false)) {
      listener(value);
    }
  }

  /// The message the control is at, or was before it went.
  QuickReactionSpot? get spot => _spot;

  /// How much of it shows.
  QuickReactionStage get stage => _stage;

  /// Whether the list grows upwards, its first reaction at the bottom.
  bool get up => _up;

  /// How far the list is scrolled from its first reaction.
  double get scroll => _scroll;

  /// The most [scroll] is.
  double get maxScroll => math.max(0, _wanted - maxAdded);

  double get _wanted => switch (_spot?.reactions.length ?? 0) {
    < 2 => 0,
    final count => (count - 1) * step + 2 * endRoom,
  };

  /// The control at rest, from the bubble's top left.
  Rect get resting => switch (_spot) {
    final spot? => Rect.fromCenter(
      center: Offset(
        clampDouble(
          spot.onLeft ? -pastSide : spot.bubble.width + pastSide,
          spot.bounds.left + sideRoom + size.width / 2,
          math.max(
            spot.bounds.left + sideRoom + size.width / 2,
            spot.bounds.right - sideRoom - size.width / 2,
          ),
        ),
        spot.bubble.height - aboveBottom,
      ),
      width: size.width,
      height: size.height,
    ),
    null => Rect.zero,
  };

  /// The control grown into its list.
  Rect get grown {
    final rest = resting;
    final added = math.min(_wanted, maxAdded);
    return _up
        ? Rect.fromLTRB(rest.left, rest.top - added, rest.right, rest.bottom)
        : Rect.fromLTRB(rest.left, rest.top, rest.right, rest.bottom + added);
  }

  /// What takes the pointer now.
  Rect get rect => _stage == QuickReactionStage.open ? grown : resting;

  /// The pointer moved to [pointer] in the message of [spot]; by the control
  /// there when [onControl], where it may be out of the message.
  void pointerAt(
    QuickReactionSpot spot,
    Offset pointer, {
    bool onControl = false,
  }) {
    if (_isDisposed) return;
    if (onControl) _onControl = true;
    final moved = pointer != _pointer;
    _pointer = pointer;
    if (spot.reactions.isEmpty) return hide();
    if (_stage == QuickReactionStage.hidden || _spot?.message != spot.message) {
      final same = _next?.message == spot.message;
      if (_stage != QuickReactionStage.hidden) _go();
      _next = spot;
      if (same && !moved && (_$show?.isActive ?? false)) return;
      _$show?.cancel();
      _$show = Timer(showDelay, _show);
      return;
    }
    _spot = spot;
    _update(moved: moved);
  }

  /// The pointer left [message]; the control there when [onControl]. While
  /// it is by the control, leaving the message is nothing.
  void pointerGone(Object message, {bool onControl = false}) {
    if (_next?.message == message) {
      _$show?.cancel();
      _next = null;
    }
    if (_spot?.message != message || _stage == QuickReactionStage.hidden) {
      return;
    }
    if (onControl) _onControl = false;
    if (_onControl) return;
    _pointer = null;
    _update(moved: true);
  }

  /// The wheel turned by [delta] over the list; whether it scrolled it.
  bool turn(double delta) {
    if (_isDisposed || _stage != QuickReactionStage.open || maxScroll == 0) {
      return false;
    }
    final by = clampDouble(delta, -maxTurn, maxTurn);
    final to = clampDouble(_scroll + (_up ? -by : by), 0, maxScroll);
    if (to != _scroll) {
      _scroll = to;
      _tell(_scrollListeners, to);
    }
    return true;
  }

  /// [reaction] was pressed, its picture at [picture] on the screen.
  void choose(Reaction reaction, Rect picture) {
    final spot = _spot;
    if (spot == null || _stage == QuickReactionStage.hidden) return;
    hide();
    onChosen(spot.message, reaction, picture);
  }

  /// Takes the control away at once: a drag, a selection, a scroll.
  void hide() {
    _$show?.cancel();
    _next = null;
    if (_stage != QuickReactionStage.hidden) _go();
  }

  /// [message] is no longer in the chat's tree.
  void forget(Object message) {
    if (holds(message)) hide();
  }

  /// Whether the control is at [message], or is about to be.
  bool holds(Object message) =>
      _next?.message == message ||
      (_stage != QuickReactionStage.hidden && _spot?.message == message);

  void _show() {
    _spot = _next;
    _next = null;
    _scroll = 0;
    final rest = resting;
    final added = math.min(_wanted, maxAdded);
    final bounds = _spot!.bounds;
    // Up where there is room, and where there is none below either.
    _up = rest.top - added >= bounds.top || rest.bottom + added > bounds.bottom;
    _update(moved: true);
  }

  void _go() {
    _$open?.cancel();
    _$hide?.cancel();
    _onControl = false;
    _to(QuickReactionStage.hidden);
  }

  void _update({required bool moved}) {
    final pointer = _pointer;
    final opened = _stage == QuickReactionStage.open;
    final near = pointer != null && rect.inflate(reach).contains(pointer);
    final over = pointer != null && rect.contains(pointer);
    if (opened && near) return;
    if (opened && pointer == null) return _go();
    if (!over) {
      _$open?.cancel();
    } else if (moved || !(_$open?.isActive ?? false)) {
      _$open?.cancel();
      _$open = Timer(openDelay, () => _to(QuickReactionStage.open));
    }
    _to(near ? QuickReactionStage.near : QuickReactionStage.shown);
    _$hide?.cancel();
    if (pointer == null) _$hide = Timer(hideDelay, _go);
  }

  void _to(QuickReactionStage stage) {
    if (_isDisposed || stage == _stage) return;
    _stage = stage;
    _tell(_stageListeners, stage);
  }

  /// Takes the control away for good; nobody is told.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _next = null;
    _stage = QuickReactionStage.hidden;
    _$show?.cancel();
    _$open?.cancel();
    _$hide?.cancel();
    _stageListeners.clear();
    _scrollListeners.clear();
  }
}
