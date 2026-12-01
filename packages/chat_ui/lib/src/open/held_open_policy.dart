/// Where a held open stands.
///
/// A held open pushes its page at once, so the page prepares itself from
/// the tap on, but keeps the page's open transition at its start until the
/// page says its first frame is ready, or [HeldOpenPolicy.timeout] passes.
enum HeldOpenPhase {
  /// No open in flight: the next one goes through.
  idle,

  /// The page is pushed and preparing; its transition has not started.
  holding,

  /// The transition runs, until the page has fully opened.
  opening,
}

/// What reaches a held open.
enum HeldOpenTrigger {
  /// The user asks for a page to open (a tap on a row).
  open,

  /// The pushed page says its first frame is ready.
  ready,

  /// [HeldOpenPolicy.timeout] passed since the push.
  timeout,

  /// The user asks to go back (the system back, an edge swipe).
  back,

  /// The transition ended, or the page went away before it could.
  transitionEnd,
}

/// What a step asks of the open.
enum HeldOpenEffect {
  /// Nothing to do.
  none,

  /// Push the page, its transition held.
  push,

  /// Start the held transition.
  startTransition,

  /// Refuse the trigger: no second open, no back while one is in flight.
  refuse,
}

/// One step of [HeldOpenPolicy]: the phase after a trigger and what it asks.
typedef HeldOpenStep = ({HeldOpenPhase phase, HeldOpenEffect effect});

/// The rules of a held open: phase × trigger → [HeldOpenStep].
///
/// One open is in flight at a time. While a page is held or slides in, a
/// second open (the same row again, another row) is refused rather than
/// queued or swapped in, and back is refused: the wait is short and ends on
/// its own. The page's ready or the [timeout] starts the transition,
/// whichever comes first; the other then changes nothing.
abstract final class HeldOpenPolicy {
  /// The longest a page holds its transition for its first frame: past it
  /// the page slides in with whatever it shows by then.
  static const Duration timeout = Duration(milliseconds: 200);

  /// The step [trigger] takes from [phase].
  static HeldOpenStep step(HeldOpenPhase phase, HeldOpenTrigger trigger) =>
      switch ((phase, trigger)) {
        (HeldOpenPhase.idle, HeldOpenTrigger.open) => (
          phase: HeldOpenPhase.holding,
          effect: HeldOpenEffect.push,
        ),
        (HeldOpenPhase.idle, _) => (
          phase: HeldOpenPhase.idle,
          effect: HeldOpenEffect.none,
        ),
        (HeldOpenPhase.holding, HeldOpenTrigger.ready) ||
        (HeldOpenPhase.holding, HeldOpenTrigger.timeout) => (
          phase: HeldOpenPhase.opening,
          effect: HeldOpenEffect.startTransition,
        ),
        (_, HeldOpenTrigger.transitionEnd) => (
          phase: HeldOpenPhase.idle,
          effect: HeldOpenEffect.none,
        ),
        (final busy, HeldOpenTrigger.open) ||
        (
          final busy,
          HeldOpenTrigger.back,
        ) => (phase: busy, effect: HeldOpenEffect.refuse),
        (final busy, HeldOpenTrigger.ready) ||
        (
          final busy,
          HeldOpenTrigger.timeout,
        ) => (phase: busy, effect: HeldOpenEffect.none),
      };
}
