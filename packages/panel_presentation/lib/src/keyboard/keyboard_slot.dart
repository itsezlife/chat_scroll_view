import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/foundation.dart';
import 'package:panel_presentation/src/diagnostics/panel_presentation_op.dart';
import 'package:panel_presentation/src/ime/ime_input_port.dart';
import 'package:panel_presentation/src/ime/ime_sample.dart';
import 'package:panel_presentation/src/keyboard/keyboard_height_store.dart';
import 'package:panel_presentation/src/keyboard/keyboard_replacement_tuning.dart';
import 'package:panel_presentation/src/keyboard/keyboard_slot_state.dart';
import 'package:panel_presentation/src/kind/panel_occupancy.dart';
import 'package:panel_presentation/src/policy/panel_window.dart';
import 'package:panel_presentation/src/time/panel_clock.dart';

/// The bottom slot of the window, shared by the soft keyboard and the panel
/// that replaces it: the **hand-off state machine** of the keyboard-replacement
/// presentation, with the animated extent it publishes.
///
/// ## Ownership
///
/// **Owns:** the sealed [KeyboardSlotState], the animated panel extent, the
/// bottom space published as [occupancy], the safe-area band left to the
/// composer ([composerSafeInset]) and the fallback timeout of a hand-off to
/// the keyboard.
///
/// **Does not own:** drawing (the strategy does), the clock of animation
/// frames (the strategy's view forwards elapsed time to [advance]), the
/// panel's page or search state, or where the keyboard readings come from
/// (the [ImeInputPort]).
///
/// ## Occupancy
///
/// The published bottom space is always `max(keyboard, panel extent)`: the
/// keyboard and the panel share the slot instead of taking turns, so a
/// keyboard that collapses beneath a panel that just replaced it, or that
/// glitches to zero and back, changes nothing. It includes the bottom safe
/// area, as the keyboard height does, and so the panel extent is its content
/// height plus the safe area.
///
/// ## The panel's height
///
/// The panel opens at the keyboard height remembered for the orientation,
/// else the tuning's fallback for the window and platform
/// ([KeyboardReplacementTuning.fallbackHeight]), raised to a keyboard that
/// is up beneath it. A content height above
/// [KeyboardReplacementTuning.keyboardCeilingShare] of the window's height is
/// not a keyboard: it is not remembered, a stored one is passed over, and one
/// standing beneath the panel does not size it. Each resolution is reported
/// with its source (`PanelPresentationOp.slotHeight`), each refused reading
/// once (`PanelPresentationOp.keyboardRefused`).
///
/// ## Hand-offs
///
/// * **Keyboard to panel** ([open] with the keyboard up): the panel takes the
///   slot at once, at least as tall as the keyboard ([KeyboardSlotState.replacing]).
/// * **Panel to keyboard** ([close] with `waitForIme`): the panel keeps the
///   slot, emptied, until the keyboard is *confirmed up*
///   ([KeyboardSlotState.handOffToIme]): a sample whose `animating` is false
///   and whose height is up has stood for
///   [KeyboardReplacementTuning.settleConfirmation] with no other sample
///   after it. Samples that are animating never release it, and neither does
///   a settled spike that the next sample contradicts: a hide and a show that
///   cross report one at the keyboard's full height between zeros. A keyboard
///   confirmed up before the close takes the slot at once, unless the panel
///   has replaced it since: that keyboard was asked down and must read up
///   again. When the keyboard is not confirmed up within
///   [KeyboardReplacementTuning.handOffTimeout] the panel closes cold, or
///   hands over to a keyboard that still reads settled up.
///
/// Hosts must therefore report `animating` honestly: a settled sample that
/// stands is taken at its word.
///
/// ## Occupancy hold
///
/// [holdOccupancy] keeps the occupancy at its height (the keyboard's, for a
/// surface that hides the keyboard while it is up) with no motion, whatever
/// the keyboard reads, until the last hold is released. Released, the slot
/// follows the keyboard again: a keyboard rising under the held height takes
/// it over once it reaches it; one that settles lower, stays down, or is
/// still moving after [KeyboardReplacementTuning.handOffTimeout] lets the
/// held height shrink to it over the hold's motion ([advanceHold]). The
/// hold is beside the hand-offs, not one of them: [state] does not change.
///
/// ## Time
///
/// All motion is driven by [advance]; all waiting by the [PanelClock]. Nothing
/// here reads a ticker or `DateTime.now`.
final class KeyboardSlot {
  /// A slot fed by [ime], measured against [window], remembering keyboard
  /// heights in [heights].
  KeyboardSlot({
    required ImeInputPort ime,
    required KeyboardHeightStore heights,
    required ValueListenable<PanelWindow> window,
    required PanelClock clock,
    this.tuning = const KeyboardReplacementTuning(),
  }) : _ime = ime,
       _heights = heights,
       _window = window,
       _clock = clock {
    _sample = ime.samples.value;
    // A keyboard that is up before the slot exists has stood long enough.
    _keyboardConfirmedUp = _keyboardSettledUp;
    _orientation = _orientationOf(window.value);
    _ime.samples.addListener(_onSample);
    _window.addListener(_onWindow);
    _publish();
  }

  /// The numbers the slot is tuned with.
  final KeyboardReplacementTuning tuning;

  final ImeInputPort _ime;
  final KeyboardHeightStore _heights;
  final ValueListenable<PanelWindow> _window;
  final PanelClock _clock;

  final _state = ValueNotifier<KeyboardSlotState>(KeyboardSlotState.idle);
  final _occupancy = ValueNotifier<PanelOccupancy>(PanelOccupancy.zero);
  final _composerSafeInset = ValueNotifier<double>(0);
  final _animating = ValueNotifier<bool>(false);
  final _holdAnimating = ValueNotifier<bool>(false);
  final _changes = _ChangeSignal();

  late ImeSample _sample;
  late PanelOrientation _orientation;

  /// The panel's content height at rest, without the safe area and without
  /// the search expansion.
  double _base = 0;

  /// The content height while search is open, or null.
  double? _expanded;

  /// The animated panel extent, safe area included.
  double _extent = 0;

  /// The sheet height held while the extent grows or shrinks, or null.
  double? _fixedLayout;

  /// The height the keyboard is held at after a hand-off, or 0.
  double _sticky = 0;

  _Tween? _tween;
  var _delayed = false;
  PanelTimer? _delayTimer;
  PanelTimer? _handOffTimer;

  /// Whether the latest settled reading of a raised keyboard has stood for
  /// the confirmation time, and the timer that confirms it meanwhile.
  var _keyboardConfirmedUp = false;
  PanelTimer? _confirmTimer;
  MotionSpec _closeSpec = const MotionSpec(Duration.zero, Curves.linear);

  /// The occupancy holds not yet released, the height they hold (also while
  /// a released hold hands it to the keyboard or shrinks), the motion a
  /// release shrinks over, the shrink itself, and whether a released hold
  /// waits for a moving keyboard to reach it, with its timeout.
  var _holds = 0;
  double _held = 0;

  /// The last settled reading refused as no keyboard, so a reading that
  /// repeats is reported once.
  double? _refused;
  MotionSpec _holdShrink = const MotionSpec(Duration.zero, Curves.linear);
  _Tween? _holdTween;
  var _awaitingKeyboard = false;
  PanelTimer? _holdTimer;
  var _disposed = false;

  // --- Published ------------------------------------------------------------

  /// Who holds the slot, and in which phase.
  ValueListenable<KeyboardSlotState> get state => _state;

  /// The space taken at the bottom of the window: the larger of the keyboard
  /// and the panel, safe area included. [PanelOccupancy.inlineEnd] is always
  /// zero.
  ValueListenable<PanelOccupancy> get occupancy => _occupancy;

  /// The part of the bottom safe area the occupancy has not covered yet: what
  /// the composer still pads itself with.
  ///
  /// `max(0, safeBottom - occupancy.bottom)`, so the bottom of the window is
  /// `max(safeBottom, occupancy)` throughout, with no step and no double
  /// count.
  ValueListenable<double> get composerSafeInset => _composerSafeInset;

  /// Whether a motion is running, and so whether [advance] should be called
  /// every frame. False while a cold open waits for its start delay.
  ValueListenable<bool> get animating => _animating;

  /// Whether a released occupancy hold is shrinking, and so whether
  /// [advanceHold] should be called every frame.
  ValueListenable<bool> get holdAnimating => _holdAnimating;

  /// Signals whenever the extent, the state or the layout height changed.
  Listenable get changes => _changes;

  /// The height the sheet is laid out at: fixed while the slot grows or
  /// shrinks, so the content never reflows mid-motion, and equal to the
  /// extent while search expands or collapses it.
  double get layoutHeight => _fixedLayout ?? _extent;

  /// The height the sheet would open at now, for laying it out before the
  /// first motion.
  double get restingHeight =>
      (_state.value.holdsSlot ? _contentTarget : _resolveBase()) + safeBottom;

  /// The bottom safe area, as the latest reading reports it.
  double get safeBottom => _sample.safeAreaBottom;

  /// Whether the latest reading has the soft keyboard up (animating or not):
  /// the condition under which [open] replaces the keyboard instead of
  /// growing into a free slot.
  bool get keyboardIsUp => _keyboardUp;

  // --- Intents --------------------------------------------------------------

  /// Takes the slot for the panel.
  ///
  /// With the keyboard up the panel claims the slot at once and is
  /// [KeyboardSlotState.replacing]. Otherwise it grows from where the slot is
  /// over [spec]: from nothing after the cold-open delay, or from the current
  /// extent when it turns a close or a hand-off back. A zero-duration [spec]
  /// or `animate: false` lands [KeyboardSlotState.open] at once. Does nothing
  /// when the panel already holds the slot.
  void open(MotionSpec spec, {bool animate = true}) {
    if (_disposed) return;
    final current = _state.value;
    if (current
        case KeyboardSlotState$Open() ||
            KeyboardSlotState$Replacing() ||
            KeyboardSlotState$Opening()) {
      return;
    }
    _cancelTimers();
    _sticky = 0;
    if (current case KeyboardSlotState$Idle()) {
      _takeBase();
      _expanded = null;
    }
    final goal = _contentTarget + safeBottom;
    if (_keyboardUp) {
      // The keyboard the panel replaces is on its way down: what it read
      // before no longer says it stays up.
      _confirmTimer?.cancel();
      _confirmTimer = null;
      _keyboardConfirmedUp = false;
      _land(KeyboardSlotState.replacing, goal);
    } else if (!animate || spec.duration == Duration.zero) {
      _land(KeyboardSlotState.open, goal);
    } else if (current case KeyboardSlotState$Idle()) {
      _extent = 0;
      _fixedLayout = goal;
      _state.value = KeyboardSlotState.opening;
      _delayed = tuning.coldOpenDelay > Duration.zero;
      if (_delayed) {
        _delayTimer = _clock.after(tuning.coldOpenDelay, _startMotion);
      }
      _retarget(goal, spec);
    } else if (_extent >= goal - _epsilon) {
      _land(KeyboardSlotState.open, goal);
    } else {
      _fixedLayout = goal;
      _state.value = KeyboardSlotState.opening;
      _retarget(goal, spec);
    }
    _publish();
  }

  /// Gives the slot back.
  ///
  /// With [waitForIme] the panel keeps the slot, emptied, until the keyboard
  /// has risen to take it (see the class documentation), so the composer does
  /// not drop and rise again; a keyboard that is already up takes it at once.
  /// Otherwise the panel shrinks to nothing over [spec]. Closing also ends the
  /// search expansion. Does nothing for an idle slot, a slot already closing
  /// or a hand-off that is already waiting.
  void close(MotionSpec spec, {bool waitForIme = false}) {
    if (_disposed) return;
    final current = _state.value;
    final nothingToClose = switch (current) {
      KeyboardSlotState$Idle() || KeyboardSlotState$Closing() => true,
      KeyboardSlotState$HandOffToIme() => waitForIme,
      KeyboardSlotState$Opening() ||
      KeyboardSlotState$Replacing() ||
      KeyboardSlotState$Open() => false,
    };
    if (nothingToClose) return;
    _cancelTimers();
    _expanded = null;
    if (waitForIme) {
      if (_keyboardConfirmedUp) {
        _handOver();
      } else {
        _state.value = KeyboardSlotState.handOffToIme;
        _fixedLayout = null;
        _closeSpec = spec;
        _retarget(_base + safeBottom, spec);
        _handOffTimer = _clock.after(tuning.handOffTimeout, _handOffTimedOut);
      }
    } else {
      _beginClose(spec);
    }
    _publish();
  }

  /// Grows the panel for search, or shrinks it back.
  ///
  /// The panel grows by [KeyboardReplacementTuning.searchExpansion], but never
  /// beyond [availableMax] (the content height the window leaves) and never
  /// below its keyboard-sized height; a non-finite or non-positive
  /// [availableMax] means the space is unknown and the full expansion
  /// applies. Ignored unless the panel is opening or at rest.
  void setSearch({
    required bool open,
    required double availableMax,
    required MotionSpec spec,
  }) {
    if (_disposed) return;
    final current = _state.value;
    if (current
        case KeyboardSlotState$Idle() ||
            KeyboardSlotState$Closing() ||
            KeyboardSlotState$HandOffToIme()) {
      return;
    }
    final before = _expanded;
    if (open) {
      final cap = availableMax.isFinite && availableMax > 0
          ? availableMax
          : _base + tuning.searchExpansion;
      _expanded = math.max(
        _base,
        math.min(cap, _base + tuning.searchExpansion),
      );
    } else {
      _expanded = null;
    }
    if (_expanded == before) return;
    final goal = _contentTarget + safeBottom;
    if (current case KeyboardSlotState$Opening()) _fixedLayout = goal;
    _retarget(goal, spec);
    _publish();
  }

  /// Holds the occupancy at its current height, with no motion, until the
  /// returned hold is released (see the class documentation); [shrink] is
  /// the motion a release shrinks the held height over when the keyboard
  /// does not take it.
  ///
  /// Holds are counted: the slot follows the keyboard again once the last
  /// is released. A hold taken while a released one shrinks holds where the
  /// shrink stands. After [dispose] a hold is inert.
  KeyboardOccupancyHold holdOccupancy(MotionSpec shrink) {
    final hold = _OccupancyHold(this);
    if (_disposed) return hold;
    _holdShrink = shrink;
    if (_holds++ == 0) {
      if (_holdTween == null && !_awaitingKeyboard) {
        _held = _occupancy.value.bottom;
      }
      _holdTween = null;
      _awaitingKeyboard = false;
      _holdTimer?.cancel();
      _holdTimer = null;
      _syncHoldAnimating();
      _emitHold('start');
      _publish();
    }
    return hold;
  }

  /// Moves a released hold's shrink forward by [elapsed]. Does nothing
  /// unless [holdAnimating].
  void advanceHold(Duration elapsed) {
    final tween = _holdTween;
    if (_disposed || tween == null) return;
    final next = tween.advanced(elapsed);
    if (next.done) {
      _held = 0;
      _holdTween = null;
    } else {
      _held = next.value;
      _holdTween = next;
    }
    _syncHoldAnimating();
    _publish();
  }

  /// Moves the running motion forward by [elapsed]. Does nothing unless
  /// [animating].
  void advance(Duration elapsed) {
    final tween = _tween;
    if (_disposed || tween == null || _delayed) return;
    final next = tween.advanced(elapsed);
    _extent = next.value;
    if (next.done) {
      _finishTween();
    } else {
      _tween = next;
    }
    _syncAnimating();
    _publish();
  }

  /// Puts the slot back to the keyboard alone, cancelling every motion and
  /// timer. For a view that went away.
  void reset() {
    if (_disposed) return;
    _cancelTimers();
    _tween = null;
    _delayed = false;
    _extent = 0;
    _fixedLayout = null;
    _expanded = null;
    _sticky = 0;
    _state.value = KeyboardSlotState.idle;
    _syncAnimating();
    _publish();
  }

  /// Stops listening and drops every observer and timer. Idempotent.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _cancelTimers();
    _confirmTimer?.cancel();
    _confirmTimer = null;
    _holdTimer?.cancel();
    _holdTimer = null;
    _ime.samples.removeListener(_onSample);
    _window.removeListener(_onWindow);
    _state.dispose();
    _occupancy.dispose();
    _composerSafeInset.dispose();
    _animating.dispose();
    _holdAnimating.dispose();
    _changes.dispose();
  }

  // --- Inputs ---------------------------------------------------------------

  void _onSample() {
    if (_disposed) return;
    final before = _sample;
    _sample = _ime.samples.value;
    _confirm(before);
    switch (_state.value) {
      case KeyboardSlotState$HandOffToIme() when _keyboardConfirmedUp:
        _handOver();
      case KeyboardSlotState$Replacing() when _keyboardSettledGone:
        _state.value = KeyboardSlotState.open;
      case _:
        break;
    }
    if (_state.value case KeyboardSlotState$Idle()) _measure();
    _updateSticky();
    if (_awaitingKeyboard) _followHeldKeyboard();
    if (_sample.safeAreaBottom != before.safeAreaBottom) _refreshGoal();
    _publish();
  }

  void _onWindow() {
    if (_disposed) return;
    final next = _orientationOf(_window.value);
    if (next == _orientation) return;
    _orientation = next;
    final current = _state.value;
    if (current case KeyboardSlotState$Idle() || KeyboardSlotState$Closing()) {
      return;
    }
    final grown = (_expanded ?? _base) - _base;
    _takeBase();
    if (_expanded != null) _expanded = _base + grown;
    _refreshGoal();
    _publish();
  }

  /// Starts confirming a settled reading of a raised keyboard, keeps a
  /// confirmation that the same height continues, and drops it on any other
  /// reading.
  void _confirm(ImeSample before) {
    if (!_keyboardSettledUp) {
      _confirmTimer?.cancel();
      _confirmTimer = null;
      _keyboardConfirmedUp = false;
      return;
    }
    final continues =
        !before.animating &&
        before.height > tuning.settleTolerance &&
        (before.height - _sample.height).abs() <= tuning.settleTolerance;
    if (continues && (_keyboardConfirmedUp || _confirmTimer != null)) return;
    _confirmTimer?.cancel();
    _confirmTimer = null;
    _keyboardConfirmedUp = tuning.settleConfirmation <= Duration.zero;
    if (!_keyboardConfirmedUp) {
      _confirmTimer = _clock.after(tuning.settleConfirmation, _confirmed);
    }
  }

  void _confirmed() {
    _confirmTimer = null;
    if (_disposed) return;
    _keyboardConfirmedUp = true;
    if (_state.value case KeyboardSlotState$HandOffToIme()) {
      _handOver();
      _publish();
    }
  }

  // --- Occupancy hold -------------------------------------------------------

  void _releaseHold() {
    if (_disposed || _holds == 0) return;
    if (--_holds > 0) return;
    _emitHold('end');
    if (_sample.animating) {
      _awaitingKeyboard = true;
      _holdTimer = _clock.after(tuning.handOffTimeout, () {
        _holdTimer = null;
        if (_disposed || !_awaitingKeyboard) return;
        _shrinkHeld();
        _publish();
      });
    } else {
      _settleHeld();
    }
    _publish();
  }

  /// A released hold waiting for the keyboard: a keyboard that reached the
  /// held height takes it over, one that came to rest anywhere settles it.
  void _followHeldKeyboard() {
    if (_sample.height >= _held - tuning.settleTolerance) {
      _endHeld();
    } else if (!_sample.animating) {
      _settleHeld();
    }
  }

  /// The keyboard is at rest: it takes the held height over if it stands at
  /// it, otherwise the held height shrinks to it.
  void _settleHeld() {
    if (_sample.height >= _held - tuning.settleTolerance) {
      _endHeld();
    } else {
      _shrinkHeld();
    }
  }

  void _shrinkHeld() {
    _awaitingKeyboard = false;
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_holdShrink.duration == Duration.zero) {
      _endHeld();
      return;
    }
    _holdTween = _Tween(from: _held, to: 0, spec: _holdShrink);
    _syncHoldAnimating();
  }

  void _endHeld() {
    _awaitingKeyboard = false;
    _holdTimer?.cancel();
    _holdTimer = null;
    _holdTween = null;
    _held = 0;
    _syncHoldAnimating();
  }

  void _syncHoldAnimating() {
    _holdAnimating.value = _holdTween != null;
  }

  void _emitHold(String phase) {
    final height = _held.round();
    ChatDiagnostics.current.emit(
      ChatEventLevel.debug,
      ChatEventCategory.overlay,
      PanelPresentationOp.occupancyHold,
      fields: () => {'phase': phase, 'heightPx': height},
    );
  }

  // --- Transitions ----------------------------------------------------------

  /// Hands the slot to the keyboard that has risen.
  void _handOver() {
    final floor = _base + safeBottom;
    _cancelTimers();
    _tween = null;
    _extent = 0;
    _fixedLayout = null;
    _sticky = _sample.height >= floor - tuning.settleTolerance ? floor : 0;
    _state.value = KeyboardSlotState.idle;
    _syncAnimating();
    _measure();
  }

  void _handOffTimedOut() {
    _handOffTimer = null;
    if (_state.value case KeyboardSlotState$HandOffToIme()) {
      // A keyboard that never moved again (its hide and show cancelled each
      // other before either showed) has been up all along.
      if (_keyboardSettledUp) {
        _handOver();
      } else {
        _beginClose(_closeSpec);
      }
      _publish();
    }
  }

  void _beginClose(MotionSpec spec) {
    _fixedLayout = layoutHeight;
    _state.value = KeyboardSlotState.closing;
    _retarget(0, spec);
  }

  void _land(KeyboardSlotState state, double extent) {
    _tween = null;
    _delayed = false;
    _extent = extent;
    _fixedLayout = null;
    _state.value = state;
    _syncAnimating();
  }

  void _startMotion() {
    _delayTimer = null;
    _delayed = false;
    _syncAnimating();
    _publish();
  }

  /// Aims the extent at [to] over [spec], from where it is.
  void _retarget(double to, MotionSpec spec) {
    if (spec.duration == Duration.zero || (to - _extent).abs() < _epsilon) {
      _extent = to;
      _tween = null;
      _finishTween();
    } else {
      _tween = _Tween(from: _extent, to: to, spec: spec);
    }
    _syncAnimating();
  }

  void _finishTween() {
    _tween = null;
    switch (_state.value) {
      case KeyboardSlotState$Opening():
        _fixedLayout = null;
        _delayed = false;
        _delayTimer?.cancel();
        _delayTimer = null;
        _state.value = _keyboardUp
            ? KeyboardSlotState.replacing
            : KeyboardSlotState.open;
      case KeyboardSlotState$Closing():
        _extent = 0;
        _fixedLayout = null;
        _state.value = KeyboardSlotState.idle;
      case _:
        break;
    }
  }

  /// Re-aims at the goal of the current state after the target changed under
  /// it (a rotation, a new safe area): a running motion is re-pointed, a
  /// resting panel snaps.
  void _refreshGoal() {
    final current = _state.value;
    if (!current.holdsSlot) return;
    if (current case KeyboardSlotState$Closing()) return;
    final goal = switch (current) {
      KeyboardSlotState$HandOffToIme() => _base + safeBottom,
      _ => _contentTarget + safeBottom,
    };
    final tween = _tween;
    if (tween != null) {
      _tween = _Tween(from: _extent, to: goal, spec: tween.spec);
      if (current case KeyboardSlotState$Opening()) _fixedLayout = goal;
    } else {
      _extent = goal;
    }
  }

  // --- Derived --------------------------------------------------------------

  double get _contentTarget => _expanded ?? _base;

  bool get _keyboardUp => _sample.height > tuning.settleTolerance;

  bool get _keyboardSettledUp => _keyboardUp && !_sample.animating;

  bool get _keyboardSettledGone =>
      _sample.height <= tuning.settleTolerance && !_sample.animating;

  /// The content height of the keyboard up now, or 0 when it is down or its
  /// reading is too tall for the window to be one.
  double get _imeContent {
    if (!_keyboardUp) return 0;
    final double content = math.max(0, _sample.height - safeBottom);
    return _fits(content) ? content : 0;
  }

  /// The tallest content height a keyboard can have in the current window;
  /// unbounded while the window has no height yet.
  double get _ceiling {
    final height = _window.value.height;
    return height > 0 ? height * tuning.keyboardCeilingShare : double.infinity;
  }

  bool _fits(double content) => content <= _ceiling;

  /// The panel's resting content height and where it came from: the
  /// keyboard remembered for the orientation (unless too tall for the
  /// window, then [_BaseHeight.refused]) or else the tuning's fallback, raised
  /// to a keyboard that is up beneath the panel now.
  _BaseHeight _baseHeight() {
    final stored = _heights.heightFor(_orientation);
    final trusted = switch (stored) {
      final height? when _fits(height) => height,
      _ => null,
    };
    final refused = trusted == null ? stored : null;
    final (remembered, source) = switch (trusted) {
      final height? => (height, _HeightSource.stored),
      null => (
        tuning.fallbackHeight.contentHeight(
          _window.value,
          safeBottom: safeBottom,
        ),
        _HeightSource.fallback,
      ),
    };
    final live = _imeContent;
    return live > remembered
        ? (height: live, source: _HeightSource.keyboard, refused: refused)
        : (height: remembered, source: source, refused: refused);
  }

  double _resolveBase() => _baseHeight().height;

  /// Takes the resting content height for the panel, and reports it with its
  /// source.
  void _takeBase() {
    final base = _baseHeight();
    _base = base.height;
    final window = _window.value.height.round();
    final safe = safeBottom.round();
    ChatDiagnostics.current.emit(
      ChatEventLevel.debug,
      ChatEventCategory.presentation,
      PanelPresentationOp.slotHeight,
      fields: () => {
        'heightPx': base.height.round(),
        'safePx': safe,
        'source': base.source.name,
        'refusedPx': ?base.refused?.round(),
        'windowHeightPx': window,
      },
    );
  }

  static PanelOrientation _orientationOf(PanelWindow window) =>
      window.width > window.height
      ? PanelOrientation.landscape
      : PanelOrientation.portrait;

  /// Remembers a settled keyboard as the height to open the panel at.
  void _measure() {
    if (_sample.animating || !_keyboardUp) return;
    final content = _sample.height - safeBottom;
    if (!_fits(content)) {
      _refuse(content);
      return;
    }
    // The store drops what is too short to be a keyboard; it never throws.
    _heights.record(_orientation, content);
  }

  /// Reports a settled reading too tall for the window to be a keyboard,
  /// once per distinct reading.
  void _refuse(double content) {
    if (_refused == content) return;
    _refused = content;
    final ceiling = _ceiling.round();
    final window = _window.value.height.round();
    ChatDiagnostics.current.emit(
      ChatEventLevel.warning,
      ChatEventCategory.presentation,
      PanelPresentationOp.keyboardRefused,
      fields: () => {
        'heightPx': content.round(),
        'ceilingPx': ceiling,
        'windowHeightPx': window,
      },
    );
  }

  /// Ends the hold on a height once the keyboard has left it by more than the
  /// tolerance.
  void _updateSticky() {
    if (_sticky > 0 && _sample.height < _sticky - tuning.settleTolerance) {
      _sticky = 0;
    }
  }

  void _syncAnimating() {
    _animating.value = _tween != null && !_delayed;
  }

  void _cancelTimers() {
    _delayTimer?.cancel();
    _delayTimer = null;
    _handOffTimer?.cancel();
    _handOffTimer = null;
    _delayed = false;
  }

  void _publish() {
    final keyboard = math.max(_sample.height, _sticky);
    final bottom = math.max(math.max(keyboard, _extent), _held);
    _occupancy.value = PanelOccupancy(bottom: bottom);
    _composerSafeInset.value = math.max(0, safeBottom - bottom);
    _changes.signal();
  }

  static const double _epsilon = 0.01;
}

/// Where the panel's resting content height came from, as the
/// `PanelPresentationOp.slotHeight` event names it.
enum _HeightSource {
  /// The keyboard height remembered for the orientation.
  stored,

  /// The keyboard up beneath the panel as it opens.
  keyboard,

  /// The tuning's fallback for the window: no keyboard height known.
  fallback,
}

/// A resting content height, its source, and a stored height passed over as
/// too tall for the window.
typedef _BaseHeight = ({double height, _HeightSource source, double? refused});

/// One running extent animation: from, to and how long it has run.
@immutable
final class _Tween {
  const _Tween({
    required this.from,
    required this.to,
    required this.spec,
    this.elapsed = Duration.zero,
  });

  final double from;
  final double to;
  final MotionSpec spec;
  final Duration elapsed;

  bool get done => elapsed >= spec.duration;

  double get value {
    if (done) return to;
    final t = elapsed.inMicroseconds / spec.duration.inMicroseconds;
    return from + (to - from) * spec.curve.transform(t);
  }

  _Tween advanced(Duration by) =>
      _Tween(from: from, to: to, spec: spec, elapsed: elapsed + by);
}

/// A claim that keeps the keyboard slot's occupancy at the height it had
/// when it was taken: see [KeyboardSlot.holdOccupancy].
abstract interface class KeyboardOccupancyHold {
  /// Releases the claim: the slot follows the keyboard again once no hold
  /// is left. Idempotent.
  void release();
}

final class _OccupancyHold implements KeyboardOccupancyHold {
  _OccupancyHold(this._slot);

  final KeyboardSlot _slot;
  var _released = false;

  @override
  void release() {
    if (_released) return;
    _released = true;
    _slot._releaseHold();
  }
}

/// The signal behind [KeyboardSlot.changes]: `notifyListeners` is protected,
/// so the slot reaches it through this subclass.
final class _ChangeSignal extends ChangeNotifier {
  void signal() => notifyListeners();
}
