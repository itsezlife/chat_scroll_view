import 'package:chat_ui/chat_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const idle = HeldOpenPhase.idle;
  const holding = HeldOpenPhase.holding;
  const opening = HeldOpenPhase.opening;

  const open = HeldOpenTrigger.open;
  const ready = HeldOpenTrigger.ready;
  const timeout = HeldOpenTrigger.timeout;
  const back = HeldOpenTrigger.back;
  const transitionEnd = HeldOpenTrigger.transitionEnd;

  const push = HeldOpenEffect.push;
  const start = HeldOpenEffect.startTransition;
  const refuse = HeldOpenEffect.refuse;
  const none = HeldOpenEffect.none;

  // Every phase against every trigger: the phase after it and what the
  // route is asked to do.
  final table = <(HeldOpenPhase, HeldOpenTrigger), HeldOpenStep>{
    // Nothing in flight: an open pushes the page held; the rest are stale.
    (idle, open): (phase: holding, effect: push),
    (idle, ready): (phase: idle, effect: none),
    (idle, timeout): (phase: idle, effect: none),
    (idle, back): (phase: idle, effect: none),
    (idle, transitionEnd): (phase: idle, effect: none),
    // Held: the page's ready or the timeout starts the transition; another
    // open and back are refused; a page removed while held ends the open.
    (holding, open): (phase: holding, effect: refuse),
    (holding, ready): (phase: opening, effect: start),
    (holding, timeout): (phase: opening, effect: start),
    (holding, back): (phase: holding, effect: refuse),
    (holding, transitionEnd): (phase: idle, effect: none),
    // Sliding in: another open and back are refused until the transition
    // ends; a late ready or timeout changes nothing.
    (opening, open): (phase: opening, effect: refuse),
    (opening, ready): (phase: opening, effect: none),
    (opening, timeout): (phase: opening, effect: none),
    (opening, back): (phase: opening, effect: refuse),
    (opening, transitionEnd): (phase: idle, effect: none),
  };

  test('the table covers every phase and trigger', () {
    expect(
      table.length,
      HeldOpenPhase.values.length * HeldOpenTrigger.values.length,
    );
  });

  for (final MapEntry(key: (phase, trigger), value: expected)
      in table.entries) {
    test('$phase + $trigger -> ${expected.phase}, ${expected.effect}', () {
      expect(HeldOpenPolicy.step(phase, trigger), expected);
    });
  }

  test('a page waits at most 200 ms for its first frame', () {
    expect(HeldOpenPolicy.timeout, const Duration(milliseconds: 200));
  });
}
