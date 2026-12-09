import 'dart:ui' show Offset;

import 'package:chrome_foundation/src/motion/peek_timing.dart';
import 'package:meta/meta.dart';

/// The gesture rules of one kind of **peek**: a press held on a source
/// shows it large over the window, and the finger then slides, pulls or
/// lifts. A value with open fields; the presets are the sites that peek.
///
/// [step] is the whole behaviour, pure: from a phase and a trigger to the
/// next phase and the effect the runtime plays. The session, a host's own
/// skin and the table test read the same function.
///
/// | phase | trigger | effect → next |
/// |---|---|---|
/// | idle | press | startHold → pressing |
/// | pressing | move past [slop], lift, cancel | none → idle (a tap or a scroll goes on) |
/// | pressing | holdElapsed | show → opening (guarded or waiting), else peeking |
/// | opening, not ready | ready | startOpen → opening (ready) |
/// | opening | animationEnd | held: none → peeking; lifted: as [onLift] |
/// | opening, guarded | press, back, tapOutside, move | refuse |
/// | opening, guarded | lift | none → opening (lifted, applied at the end) |
/// | peeking | sourceChanged, [slidesBetweenSources] | swap → peeking (menu cleared) |
/// | peeking, up, no menu | move up, [pull] expand | track; past the threshold expand → expanding |
/// | peeking, up, no menu | move up, [pull] pin | track; past the threshold showMenu → peeking (menu) |
/// | peeking, no menu | menuDelayElapsed, a menu offered | showMenu → peeking (menu) |
/// | peeking | lift | [onLift]: pin → pinned (its menu, up from the open, takes taps); close (or pinIfMenu with no menu up) → closing |
/// | peeking (menu), pinned (menu) | choose | choose → closing |
/// | pinned | tapContent, [tapContentExpands] | expand → expanding |
/// | peeking, pinned | back, tapOutside, close | close → closing |
/// | opening, peeking, pinned | metricsChanged, [closesOnMetrics] | close → closing |
/// | expanding | animationEnd | expanded → idle |
/// | closing | animationEnd | remove → idle |
/// | closing, expanding | anything else | refuse (already going) |
/// | any but idle | cancel | remove → idle (at once) |
@immutable
final class PeekPolicy {
  /// A policy; see the fields.
  const PeekPolicy({
    required this.holdDelay,
    this.slop = 18,
    this.onLift = PeekLift.pin,
    this.pull = const PeekPull.none(),
    this.slidesBetweenSources = false,
    this.menuDelay,
    this.tapContentExpands = false,
    this.closesOnMetrics = false,
    this.waitsForReady,
    this.guardsOpening = false,
    this.replacesOpen = false,
    this.closesKeyboard = true,
    this.haptics = true,
  });

  /// A chat (or any screen) in a card with its menu under it: held for the
  /// long press, it comes up while touches and back are refused, waits up
  /// to [PeekTiming.readyTimeout] for its content's first frame, stays on
  /// the lift with its menu, and a tap on the card expands it. A change of
  /// the window's metrics (a rotation) closes it; a press while one is up
  /// opens no second.
  static const PeekPolicy chatPreview = PeekPolicy(
    holdDelay: PeekTiming.cardHold,
    tapContentExpands: true,
    closesOnMetrics: true,
    waitsForReady: PeekTiming.readyTimeout,
    guardsOpening: true,
  );

  /// The card with no menu (landscape, a site with no actions): it lives
  /// while held, a pull up of 60 expands it (the card follows, clamped
  /// there, with no rubber), and the lift closes it.
  static const PeekPolicy chatPreviewPassive = PeekPolicy(
    holdDelay: PeekTiming.cardHold,
    onLift: PeekLift.close,
    pull: PeekPull.expand(threshold: 60, limit: 60),
    closesOnMetrics: true,
    waitsForReady: PeekTiming.readyTimeout,
    guardsOpening: true,
  );

  /// A sticker: follows the finger from cell to cell, its menu comes up by
  /// itself after [PeekTiming.stickerMenu], and the lift keeps it only when
  /// the menu is up. A new peek replaces one still up (a sheet's over the
  /// panel's); the keyboard is the panel's business, not the peek's.
  static const PeekPolicy sticker = PeekPolicy(
    holdDelay: PeekTiming.contentHold,
    slop: 10,
    onLift: PeekLift.pinIfMenu,
    slidesBetweenSources: true,
    menuDelay: PeekTiming.stickerMenu,
    replacesOpen: true,
    closesKeyboard: false,
  );

  /// A custom emoji: as [sticker].
  static const PeekPolicy customEmoji = sticker;

  /// A GIF under a finger: it does not slide; a pull up drags it with a
  /// rubber band up to 60 and opens its menu at 55, and the menu comes up by
  /// itself after [PeekTiming.gifMenu].
  static const PeekPolicy gif = PeekPolicy(
    holdDelay: PeekTiming.contentHold,
    slop: 10,
    onLift: PeekLift.pinIfMenu,
    pull: PeekPull.pin(threshold: 55, limit: 60, rubber: 200),
    menuDelay: PeekTiming.gifMenu,
    replacesOpen: true,
    closesKeyboard: false,
  );

  /// Any content under a mouse: it slides from cell to cell, has no menu by
  /// itself (the cell's context menu has the actions; a peek opened with its
  /// menu keeps it on the lift), the lift closes it, and nothing is felt.
  static const PeekPolicy contentPointer = PeekPolicy(
    holdDelay: PeekTiming.contentPointerHold,
    slop: 10,
    onLift: PeekLift.pinIfMenu,
    slidesBetweenSources: true,
    replacesOpen: true,
    closesKeyboard: false,
    haptics: false,
  );

  /// How long the press is held before the peek opens.
  final Duration holdDelay;

  /// How far the press may move before the hold ends: it is a drag then.
  final double slop;

  /// What the lift of the press that opened the peek does.
  final PeekLift onLift;

  /// What a pull up while held does.
  final PeekPull pull;

  /// Whether the held finger moves the peek to the source under it.
  final bool slidesBetweenSources;

  /// When the menu comes up by itself while held; null: with the pin only.
  final Duration? menuDelay;

  /// Whether a tap on the pinned peek's content expands it.
  final bool tapContentExpands;

  /// Whether a change of the window's metrics (a rotation, a resize)
  /// closes the peek.
  final bool closesOnMetrics;

  /// How long the peek waits for its content's first frame before it comes
  /// up all the same; null: it comes up at once.
  final Duration? waitsForReady;

  /// Whether presses, back and moves are refused while the peek comes up,
  /// the lift remembered and applied once it is up.
  final bool guardsOpening;

  /// Whether a new peek replaces one still up (true) or is refused (false).
  final bool replacesOpen;

  /// Whether opening closes the keyboard (never given back: think §10.2).
  /// Off for a peek over a panel that replaces the keyboard.
  final bool closesKeyboard;

  /// Whether the peek is felt: the open, the menu, a slide and the expand.
  final bool haptics;

  /// The step from [phase] on [trigger]. [hasMenu] says whether the source
  /// shown now offers a menu.
  PeekStep step(PeekPhase phase, PeekTrigger trigger, {bool hasMenu = true}) {
    PeekStep go(PeekPhase next, PeekEffect effect) =>
        (phase: next, effect: effect);
    PeekStep stay() => go(phase, const PeekEffect.none());
    PeekStep refuse() => go(phase, const PeekEffect.refuse());
    final close = go(const PeekPhase.closing(), const PeekEffect.close());
    // The lift of the holding finger, once the peek is up.
    PeekStep lifted({required bool menu}) => switch (onLift) {
      PeekLift.close => close,
      PeekLift.pinIfMenu when !menu => close,
      PeekLift.pinIfMenu => go(
        const PeekPhase.pinned(menu: true),
        const PeekEffect.none(),
      ),
      // The menu stood with the peek from its open (a card's): pinned, it
      // takes taps. Nothing is felt.
      PeekLift.pin => go(
        PeekPhase.pinned(menu: menu || hasMenu),
        const PeekEffect.none(),
      ),
    };

    if (trigger case PeekTrigger$Cancel()) {
      return switch (phase) {
        PeekPhase$Idle() => stay(),
        PeekPhase$Pressing() => go(
          const PeekPhase.idle(),
          const PeekEffect.none(),
        ),
        _ => go(const PeekPhase.idle(), const PeekEffect.remove()),
      };
    }
    switch (phase) {
      case PeekPhase$Idle():
        return switch (trigger) {
          PeekTrigger$Press() => go(
            const PeekPhase.pressing(),
            const PeekEffect.startHold(),
          ),
          _ => stay(),
        };
      case PeekPhase$Pressing():
        return switch (trigger) {
          PeekTrigger$HoldElapsed()
              when guardsOpening || waitsForReady != null =>
            go(
              PeekPhase.opening(ready: waitsForReady == null),
              const PeekEffect.show(),
            ),
          PeekTrigger$HoldElapsed() => go(
            const PeekPhase.peeking(),
            const PeekEffect.show(),
          ),
          PeekTrigger$Move(:final distance) when distance > slop => go(
            const PeekPhase.idle(),
            const PeekEffect.none(),
          ),
          PeekTrigger$Lift() => go(
            const PeekPhase.idle(),
            const PeekEffect.none(),
          ),
          _ => stay(),
        };
      case PeekPhase$Opening(:final ready, :final held):
        return switch (trigger) {
          PeekTrigger$Ready() when !ready => go(
            PeekPhase.opening(ready: true, held: held),
            const PeekEffect.startOpen(),
          ),
          PeekTrigger$Ready() => stay(),
          PeekTrigger$AnimationEnd() when ready && held => go(
            const PeekPhase.peeking(up: true),
            const PeekEffect.none(),
          ),
          PeekTrigger$AnimationEnd() when ready => lifted(menu: false),
          PeekTrigger$AnimationEnd() => stay(),
          PeekTrigger$Lift() when guardsOpening => go(
            PeekPhase.opening(ready: ready, held: false),
            const PeekEffect.none(),
          ),
          PeekTrigger$Lift() => lifted(menu: false),
          PeekTrigger$MetricsChanged() when closesOnMetrics => close,
          PeekTrigger$Close() => close,
          PeekTrigger$Press() ||
          PeekTrigger$Back() ||
          PeekTrigger$TapOutside() ||
          PeekTrigger$Move() ||
          PeekTrigger$SourceChanged() ||
          PeekTrigger$TapContent() ||
          PeekTrigger$Choose() when guardsOpening => refuse(),
          PeekTrigger$Back() || PeekTrigger$TapOutside() => close,
          _ => stay(),
        };
      case PeekPhase$Peeking(:final menu, :final pull, :final up):
        return switch (trigger) {
          PeekTrigger$AnimationEnd() => go(
            PeekPhase.peeking(menu: menu, pull: pull, up: true),
            const PeekEffect.none(),
          ),
          PeekTrigger$SourceChanged() when slidesBetweenSources => go(
            PeekPhase.peeking(up: up),
            const PeekEffect.swap(),
          ),
          PeekTrigger$Move(:final delta) when up && !menu => _pulled(
            pull,
            delta.dy,
            hasMenu: hasMenu,
          ),
          PeekTrigger$MenuDelayElapsed() when !menu && hasMenu => go(
            PeekPhase.peeking(menu: true, pull: pull, up: up),
            const PeekEffect.showMenu(),
          ),
          PeekTrigger$Lift() => lifted(menu: menu),
          PeekTrigger$Choose() when menu => go(
            const PeekPhase.closing(),
            const PeekEffect.choose(),
          ),
          PeekTrigger$Back() ||
          PeekTrigger$TapOutside() ||
          PeekTrigger$Close() => close,
          PeekTrigger$MetricsChanged() when closesOnMetrics => close,
          _ => stay(),
        };
      case PeekPhase$Pinned(:final menu):
        return switch (trigger) {
          PeekTrigger$Choose() when menu => go(
            const PeekPhase.closing(),
            const PeekEffect.choose(),
          ),
          PeekTrigger$TapContent() when tapContentExpands => go(
            const PeekPhase.expanding(),
            const PeekEffect.expand(),
          ),
          PeekTrigger$MenuDelayElapsed() when !menu && hasMenu => go(
            const PeekPhase.pinned(menu: true),
            const PeekEffect.showMenu(),
          ),
          PeekTrigger$Back() ||
          PeekTrigger$TapOutside() ||
          PeekTrigger$Close() => close,
          PeekTrigger$MetricsChanged() when closesOnMetrics => close,
          _ => stay(),
        };
      case PeekPhase$Expanding():
        return switch (trigger) {
          PeekTrigger$AnimationEnd() => go(
            const PeekPhase.idle(),
            const PeekEffect.expanded(),
          ),
          _ => refuse(),
        };
      case PeekPhase$Closing():
        return switch (trigger) {
          PeekTrigger$AnimationEnd() => go(
            const PeekPhase.idle(),
            const PeekEffect.remove(),
          ),
          _ => refuse(),
        };
    }
  }

  // A move of [dy] while held and up, with no menu: the pull follows it
  // (only upward, within the limit) and crosses into the pull's outcome.
  PeekStep _pulled(double pull, double dy, {required bool hasMenu}) {
    final rule = this.pull;
    final (threshold, limit) = switch (rule) {
      PeekPull$None() => (0.0, 0.0),
      PeekPull$Pin(:final threshold, :final limit) ||
      PeekPull$Expand(:final threshold, :final limit) => (threshold, limit),
    };
    if (rule case PeekPull$None()) {
      return (
        phase: const PeekPhase.peeking(up: true),
        effect: const PeekEffect.none(),
      );
    }
    final next = (pull + dy).clamp(-limit, 0.0);
    final crossed = next <= -threshold;
    return switch (rule) {
      PeekPull$Expand() when crossed => (
        phase: const PeekPhase.expanding(),
        effect: PeekEffect.expand(pull: next),
      ),
      PeekPull$Pin() when crossed && hasMenu => (
        phase: const PeekPhase.peeking(menu: true, up: true),
        effect: PeekEffect.showMenu(pull: next),
      ),
      _ => (
        phase: PeekPhase.peeking(pull: next, up: true),
        effect: PeekEffect.track(next),
      ),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is PeekPolicy &&
      other.holdDelay == holdDelay &&
      other.slop == slop &&
      other.onLift == onLift &&
      other.pull == pull &&
      other.slidesBetweenSources == slidesBetweenSources &&
      other.menuDelay == menuDelay &&
      other.tapContentExpands == tapContentExpands &&
      other.closesOnMetrics == closesOnMetrics &&
      other.waitsForReady == waitsForReady &&
      other.guardsOpening == guardsOpening &&
      other.replacesOpen == replacesOpen &&
      other.closesKeyboard == closesKeyboard &&
      other.haptics == haptics;

  @override
  int get hashCode => Object.hash(
    holdDelay,
    slop,
    onLift,
    pull,
    slidesBetweenSources,
    menuDelay,
    tapContentExpands,
    closesOnMetrics,
    waitsForReady,
    guardsOpening,
    replacesOpen,
    closesKeyboard,
    haptics,
  );
}

/// One step of [PeekPolicy.step]: the next phase and the effect to play.
typedef PeekStep = ({PeekPhase phase, PeekEffect effect});

/// What the lift of the finger that opened a peek does.
enum PeekLift {
  /// The peek closes.
  close,

  /// The peek stays (pinned), its menu brought up if it has one.
  pin,

  /// The peek stays only when its menu is already up; it closes otherwise.
  pinIfMenu,
}

// --- Pull ----------------------------------------------------------------------

/// What a pull up on a held peek does.
@immutable
sealed class PeekPull {
  const PeekPull._();

  /// Nothing: the peek does not follow the finger up.
  const factory PeekPull.none() = PeekPull$None;

  /// The peek follows up to [limit], drawn through a rubber band of
  /// [rubber] (none when null), and its menu comes up at [threshold].
  const factory PeekPull.pin({
    required double threshold,
    required double limit,
    double? rubber,
  }) = PeekPull$Pin;

  /// The peek follows up to [limit], linearly, and expands at [threshold].
  const factory PeekPull.expand({
    required double threshold,
    required double limit,
  }) = PeekPull$Expand;

  /// Where a peek pulled [pull] (0 or less) is drawn, its rubber band
  /// applied.
  double visible(double pull) => switch (this) {
    PeekPull$Pin(rubber: final factor?) => _rubber(pull, factor),
    _ => pull,
  };

  static double _rubber(double offset, double factor) {
    final moved = (1 - 1 / (offset.abs() * 0.55 / factor + 1)) * factor;
    return offset < 0 ? -moved : moved;
  }
}

/// [PeekPull.none].
final class PeekPull$None extends PeekPull {
  /// No pull.
  const PeekPull$None() : super._();

  @override
  bool operator ==(Object other) => other is PeekPull$None;

  @override
  int get hashCode => (PeekPull$None).hashCode;
}

/// [PeekPull.pin].
final class PeekPull$Pin extends PeekPull {
  /// A pull to the menu.
  const PeekPull$Pin({
    required this.threshold,
    required this.limit,
    this.rubber,
  }) : super._();

  /// How far up the menu comes up.
  final double threshold;

  /// How far up the peek follows.
  final double limit;

  /// The rubber band's factor, or null for a linear follow.
  final double? rubber;

  @override
  bool operator ==(Object other) =>
      other is PeekPull$Pin &&
      other.threshold == threshold &&
      other.limit == limit &&
      other.rubber == rubber;

  @override
  int get hashCode => Object.hash(threshold, limit, rubber);
}

/// [PeekPull.expand].
final class PeekPull$Expand extends PeekPull {
  /// A pull to expand.
  const PeekPull$Expand({required this.threshold, required this.limit})
    : super._();

  /// How far up the peek expands.
  final double threshold;

  /// How far up the peek follows.
  final double limit;

  @override
  bool operator ==(Object other) =>
      other is PeekPull$Expand &&
      other.threshold == threshold &&
      other.limit == limit;

  @override
  int get hashCode => Object.hash(threshold, limit);
}

// --- Phase ---------------------------------------------------------------------

/// Where a peek is. Each phase carries only what is true in it.
@immutable
sealed class PeekPhase {
  const PeekPhase._();

  /// No peek.
  const factory PeekPhase.idle() = PeekPhase$Idle;

  /// A press is held; the hold has not elapsed.
  const factory PeekPhase.pressing() = PeekPhase$Pressing;

  /// The peek is shown and coming up: waiting for its content ([ready]
  /// false) or playing its open. [held] while the finger is down.
  const factory PeekPhase.opening({bool ready, bool held}) = PeekPhase$Opening;

  /// Up (or coming up, [up] false) under a held finger: [menu] when its
  /// menu is up, [pull] how far it is pulled (0 or less).
  const factory PeekPhase.peeking({bool menu, double pull, bool up}) =
      PeekPhase$Peeking;

  /// Up with the finger lifted: it takes taps; [menu] when its menu is up.
  const factory PeekPhase.pinned({bool menu}) = PeekPhase$Pinned;

  /// Expanding into the screen it previews.
  const factory PeekPhase.expanding() = PeekPhase$Expanding;

  /// Going: it takes no input.
  const factory PeekPhase.closing() = PeekPhase$Closing;

  /// Whether the peek is up or coming up and takes input.
  bool get isLive => switch (this) {
    PeekPhase$Opening() || PeekPhase$Peeking() || PeekPhase$Pinned() => true,
    _ => false,
  };

  /// Whether a menu is up.
  bool get menuShown => switch (this) {
    PeekPhase$Peeking(:final menu) || PeekPhase$Pinned(:final menu) => menu,
    _ => false,
  };
}

/// [PeekPhase.idle].
final class PeekPhase$Idle extends PeekPhase {
  /// Idle.
  const PeekPhase$Idle() : super._();

  @override
  bool operator ==(Object other) => other is PeekPhase$Idle;

  @override
  int get hashCode => (PeekPhase$Idle).hashCode;

  @override
  String toString() => 'idle';
}

/// [PeekPhase.pressing].
final class PeekPhase$Pressing extends PeekPhase {
  /// Pressing.
  const PeekPhase$Pressing() : super._();

  @override
  bool operator ==(Object other) => other is PeekPhase$Pressing;

  @override
  int get hashCode => (PeekPhase$Pressing).hashCode;

  @override
  String toString() => 'pressing';
}

/// [PeekPhase.opening].
final class PeekPhase$Opening extends PeekPhase {
  /// Opening.
  const PeekPhase$Opening({this.ready = true, this.held = true}) : super._();

  /// Whether the content is ready and the open plays.
  final bool ready;

  /// Whether the finger that opened the peek is down.
  final bool held;

  @override
  bool operator ==(Object other) =>
      other is PeekPhase$Opening && other.ready == ready && other.held == held;

  @override
  int get hashCode => Object.hash(ready, held);

  @override
  String toString() => 'opening(ready: $ready, held: $held)';
}

/// [PeekPhase.peeking].
final class PeekPhase$Peeking extends PeekPhase {
  /// Peeking.
  const PeekPhase$Peeking({this.menu = false, this.pull = 0, this.up = false})
    : super._();

  /// Whether the menu is up.
  final bool menu;

  /// How far the peek is pulled up (0 or less), before any rubber band.
  final double pull;

  /// Whether the open is over.
  final bool up;

  @override
  bool operator ==(Object other) =>
      other is PeekPhase$Peeking &&
      other.menu == menu &&
      other.pull == pull &&
      other.up == up;

  @override
  int get hashCode => Object.hash(menu, pull, up);

  @override
  String toString() => 'peeking(menu: $menu, pull: $pull, up: $up)';
}

/// [PeekPhase.pinned].
final class PeekPhase$Pinned extends PeekPhase {
  /// Pinned.
  const PeekPhase$Pinned({this.menu = false}) : super._();

  /// Whether the menu is up.
  final bool menu;

  @override
  bool operator ==(Object other) =>
      other is PeekPhase$Pinned && other.menu == menu;

  @override
  int get hashCode => menu.hashCode;

  @override
  String toString() => 'pinned(menu: $menu)';
}

/// [PeekPhase.expanding].
final class PeekPhase$Expanding extends PeekPhase {
  /// Expanding.
  const PeekPhase$Expanding() : super._();

  @override
  bool operator ==(Object other) => other is PeekPhase$Expanding;

  @override
  int get hashCode => (PeekPhase$Expanding).hashCode;

  @override
  String toString() => 'expanding';
}

/// [PeekPhase.closing].
final class PeekPhase$Closing extends PeekPhase {
  /// Closing.
  const PeekPhase$Closing() : super._();

  @override
  bool operator ==(Object other) => other is PeekPhase$Closing;

  @override
  int get hashCode => (PeekPhase$Closing).hashCode;

  @override
  String toString() => 'closing';
}

// --- Trigger -------------------------------------------------------------------

/// What happened to a peek.
@immutable
sealed class PeekTrigger {
  const PeekTrigger._();

  /// A press went down on a source that may be peeked.
  const factory PeekTrigger.press() = PeekTrigger$Press;

  /// The press was held for the policy's hold.
  const factory PeekTrigger.holdElapsed() = PeekTrigger$HoldElapsed;

  /// The content drew its first frame, or the wait for it timed out.
  const factory PeekTrigger.ready() = PeekTrigger$Ready;

  /// The held finger moved by [delta], [distance] from where it went down.
  const factory PeekTrigger.move({required Offset delta, double distance}) =
      PeekTrigger$Move;

  /// The held finger moved onto another source.
  const factory PeekTrigger.sourceChanged() = PeekTrigger$SourceChanged;

  /// The held finger lifted.
  const factory PeekTrigger.lift() = PeekTrigger$Lift;

  /// The gesture was interrupted: the peek goes at once.
  const factory PeekTrigger.cancel() = PeekTrigger$Cancel;

  /// The menu's own delay elapsed (or a peek opened with its menu asked
  /// for it).
  const factory PeekTrigger.menuDelayElapsed() = PeekTrigger$MenuDelayElapsed;

  /// A tap on the pinned peek's content.
  const factory PeekTrigger.tapContent() = PeekTrigger$TapContent;

  /// A press outside the peek and its menu.
  const factory PeekTrigger.tapOutside() = PeekTrigger$TapOutside;

  /// The system back, or Escape.
  const factory PeekTrigger.back() = PeekTrigger$Back;

  /// A menu row was chosen.
  const factory PeekTrigger.choose() = PeekTrigger$Choose;

  /// The host closed the peek.
  const factory PeekTrigger.close() = PeekTrigger$Close;

  /// The window's metrics changed (a rotation, a resize).
  const factory PeekTrigger.metricsChanged() = PeekTrigger$MetricsChanged;

  /// The animation playing (open, close, expand) ended.
  const factory PeekTrigger.animationEnd() = PeekTrigger$AnimationEnd;
}

/// [PeekTrigger.press].
final class PeekTrigger$Press extends PeekTrigger {
  /// A press.
  const PeekTrigger$Press() : super._();

  @override
  String toString() => 'press';
}

/// [PeekTrigger.holdElapsed].
final class PeekTrigger$HoldElapsed extends PeekTrigger {
  /// The hold elapsed.
  const PeekTrigger$HoldElapsed() : super._();

  @override
  String toString() => 'holdElapsed';
}

/// [PeekTrigger.ready].
final class PeekTrigger$Ready extends PeekTrigger {
  /// Ready.
  const PeekTrigger$Ready() : super._();

  @override
  String toString() => 'ready';
}

/// [PeekTrigger.move].
final class PeekTrigger$Move extends PeekTrigger {
  /// A move.
  const PeekTrigger$Move({required this.delta, this.distance = 0}) : super._();

  /// How far the finger moved since the last move.
  final Offset delta;

  /// How far the finger is from where it went down.
  final double distance;

  @override
  String toString() => 'move($delta, $distance)';
}

/// [PeekTrigger.sourceChanged].
final class PeekTrigger$SourceChanged extends PeekTrigger {
  /// Another source.
  const PeekTrigger$SourceChanged() : super._();

  @override
  String toString() => 'sourceChanged';
}

/// [PeekTrigger.lift].
final class PeekTrigger$Lift extends PeekTrigger {
  /// A lift.
  const PeekTrigger$Lift() : super._();

  @override
  String toString() => 'lift';
}

/// [PeekTrigger.cancel].
final class PeekTrigger$Cancel extends PeekTrigger {
  /// A cancel.
  const PeekTrigger$Cancel() : super._();

  @override
  String toString() => 'cancel';
}

/// [PeekTrigger.menuDelayElapsed].
final class PeekTrigger$MenuDelayElapsed extends PeekTrigger {
  /// The menu's delay elapsed.
  const PeekTrigger$MenuDelayElapsed() : super._();

  @override
  String toString() => 'menuDelayElapsed';
}

/// [PeekTrigger.tapContent].
final class PeekTrigger$TapContent extends PeekTrigger {
  /// A tap on the content.
  const PeekTrigger$TapContent() : super._();

  @override
  String toString() => 'tapContent';
}

/// [PeekTrigger.tapOutside].
final class PeekTrigger$TapOutside extends PeekTrigger {
  /// A press outside.
  const PeekTrigger$TapOutside() : super._();

  @override
  String toString() => 'tapOutside';
}

/// [PeekTrigger.back].
final class PeekTrigger$Back extends PeekTrigger {
  /// A back.
  const PeekTrigger$Back() : super._();

  @override
  String toString() => 'back';
}

/// [PeekTrigger.choose].
final class PeekTrigger$Choose extends PeekTrigger {
  /// A row chosen.
  const PeekTrigger$Choose() : super._();

  @override
  String toString() => 'choose';
}

/// [PeekTrigger.close].
final class PeekTrigger$Close extends PeekTrigger {
  /// The host's close.
  const PeekTrigger$Close() : super._();

  @override
  String toString() => 'close';
}

/// [PeekTrigger.metricsChanged].
final class PeekTrigger$MetricsChanged extends PeekTrigger {
  /// The metrics changed.
  const PeekTrigger$MetricsChanged() : super._();

  @override
  String toString() => 'metricsChanged';
}

/// [PeekTrigger.animationEnd].
final class PeekTrigger$AnimationEnd extends PeekTrigger {
  /// The animation ended.
  const PeekTrigger$AnimationEnd() : super._();

  @override
  String toString() => 'animationEnd';
}

// --- Effect --------------------------------------------------------------------

/// What the runtime plays for one step.
@immutable
sealed class PeekEffect {
  const PeekEffect._();

  /// Nothing.
  const factory PeekEffect.none() = PeekEffect$None;

  /// The trigger was refused (the peek is opening and guarded, or going).
  const factory PeekEffect.refuse() = PeekEffect$Refuse;

  /// Start the hold timer.
  const factory PeekEffect.startHold() = PeekEffect$StartHold;

  /// Show the peek (felt as a long press); its open plays now unless it
  /// waits for its content.
  const factory PeekEffect.show() = PeekEffect$Show;

  /// The content is ready: play the open.
  const factory PeekEffect.startOpen() = PeekEffect$StartOpen;

  /// Show the source under the finger (a light tick), the menu cleared and
  /// its delay started again.
  const factory PeekEffect.swap() = PeekEffect$Swap;

  /// Draw the peek pulled to [pull].
  const factory PeekEffect.track(double pull) = PeekEffect$Track;

  /// Bring the menu up (felt); a pull of [pull] settles back to rest.
  const factory PeekEffect.showMenu({double pull}) = PeekEffect$ShowMenu;

  /// Expand into the screen the peek previews, from a pull of [pull].
  const factory PeekEffect.expand({double pull}) = PeekEffect$Expand;

  /// The expand is over: hand the content to the site.
  const factory PeekEffect.expanded() = PeekEffect$Expanded;

  /// Close, then do the chosen row's work.
  const factory PeekEffect.choose() = PeekEffect$Choose;

  /// Play the close.
  const factory PeekEffect.close() = PeekEffect$Close;

  /// Take the peek away now.
  const factory PeekEffect.remove() = PeekEffect$Remove;
}

/// [PeekEffect.none].
final class PeekEffect$None extends PeekEffect {
  /// Nothing.
  const PeekEffect$None() : super._();

  @override
  bool operator ==(Object other) => other is PeekEffect$None;

  @override
  int get hashCode => (PeekEffect$None).hashCode;

  @override
  String toString() => 'none';
}

/// [PeekEffect.refuse].
final class PeekEffect$Refuse extends PeekEffect {
  /// Refused.
  const PeekEffect$Refuse() : super._();

  @override
  bool operator ==(Object other) => other is PeekEffect$Refuse;

  @override
  int get hashCode => (PeekEffect$Refuse).hashCode;

  @override
  String toString() => 'refuse';
}

/// [PeekEffect.startHold].
final class PeekEffect$StartHold extends PeekEffect {
  /// Start the hold.
  const PeekEffect$StartHold() : super._();

  @override
  bool operator ==(Object other) => other is PeekEffect$StartHold;

  @override
  int get hashCode => (PeekEffect$StartHold).hashCode;

  @override
  String toString() => 'startHold';
}

/// [PeekEffect.show].
final class PeekEffect$Show extends PeekEffect {
  /// Show.
  const PeekEffect$Show() : super._();

  @override
  bool operator ==(Object other) => other is PeekEffect$Show;

  @override
  int get hashCode => (PeekEffect$Show).hashCode;

  @override
  String toString() => 'show';
}

/// [PeekEffect.startOpen].
final class PeekEffect$StartOpen extends PeekEffect {
  /// Start the open.
  const PeekEffect$StartOpen() : super._();

  @override
  bool operator ==(Object other) => other is PeekEffect$StartOpen;

  @override
  int get hashCode => (PeekEffect$StartOpen).hashCode;

  @override
  String toString() => 'startOpen';
}

/// [PeekEffect.swap].
final class PeekEffect$Swap extends PeekEffect {
  /// Swap.
  const PeekEffect$Swap() : super._();

  @override
  bool operator ==(Object other) => other is PeekEffect$Swap;

  @override
  int get hashCode => (PeekEffect$Swap).hashCode;

  @override
  String toString() => 'swap';
}

/// [PeekEffect.track].
final class PeekEffect$Track extends PeekEffect {
  /// Track.
  const PeekEffect$Track(this.pull) : super._();

  /// How far the peek is pulled (0 or less).
  final double pull;

  @override
  bool operator ==(Object other) =>
      other is PeekEffect$Track && other.pull == pull;

  @override
  int get hashCode => pull.hashCode;

  @override
  String toString() => 'track($pull)';
}

/// [PeekEffect.showMenu].
final class PeekEffect$ShowMenu extends PeekEffect {
  /// Show the menu.
  const PeekEffect$ShowMenu({this.pull = 0}) : super._();

  /// The pull the menu came up at, which settles back to 0.
  final double pull;

  @override
  bool operator ==(Object other) =>
      other is PeekEffect$ShowMenu && other.pull == pull;

  @override
  int get hashCode => pull.hashCode;

  @override
  String toString() => 'showMenu($pull)';
}

/// [PeekEffect.expand].
final class PeekEffect$Expand extends PeekEffect {
  /// Expand.
  const PeekEffect$Expand({this.pull = 0}) : super._();

  /// The pull the expand started at.
  final double pull;

  @override
  bool operator ==(Object other) =>
      other is PeekEffect$Expand && other.pull == pull;

  @override
  int get hashCode => pull.hashCode;

  @override
  String toString() => 'expand($pull)';
}

/// [PeekEffect.expanded].
final class PeekEffect$Expanded extends PeekEffect {
  /// Expanded.
  const PeekEffect$Expanded() : super._();

  @override
  bool operator ==(Object other) => other is PeekEffect$Expanded;

  @override
  int get hashCode => (PeekEffect$Expanded).hashCode;

  @override
  String toString() => 'expanded';
}

/// [PeekEffect.choose].
final class PeekEffect$Choose extends PeekEffect {
  /// Choose.
  const PeekEffect$Choose() : super._();

  @override
  bool operator ==(Object other) => other is PeekEffect$Choose;

  @override
  int get hashCode => (PeekEffect$Choose).hashCode;

  @override
  String toString() => 'choose';
}

/// [PeekEffect.close].
final class PeekEffect$Close extends PeekEffect {
  /// Close.
  const PeekEffect$Close() : super._();

  @override
  bool operator ==(Object other) => other is PeekEffect$Close;

  @override
  int get hashCode => (PeekEffect$Close).hashCode;

  @override
  String toString() => 'close';
}

/// [PeekEffect.remove].
final class PeekEffect$Remove extends PeekEffect {
  /// Remove.
  const PeekEffect$Remove() : super._();

  @override
  bool operator ==(Object other) => other is PeekEffect$Remove;

  @override
  int get hashCode => (PeekEffect$Remove).hashCode;

  @override
  String toString() => 'remove';
}
