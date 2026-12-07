/// The chrome menu's gesture and dismissal policy: one table of phase by
/// event, read as plain Dart.
///
/// **Seam:** `ChromeMenuGesture.step`, a pure function; every row of the
/// table below is one expectation.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Row = (
  String name,
  ChromeMenuPhase phase,
  ChromeMenuEvent event,
  ChromeMenuPhase next,
  ChromeMenuEffect effect,
);

const _closed = ChromeMenuPhase.closed();
const _open = ChromeMenuPhase.open();
const _held = ChromeMenuPhase.open(held: true);
const _closing = ChromeMenuPhase.closing();

// | phase | event | next | effect |
// |---|---|---|---|
// | closed | open (tap) | open | show |
// | closed | open (held) | open, held | show, held |
// | closed | any other | closed | none |
// | open | open | open | none (a burst opens one menu) |
// | held | slide onto an action / page / back row | held, marked | mark |
// | held | slide onto an inert row or past the rows | held, none marked | unmark |
// | open (not held) | slide | open | none |
// | held, action marked | lift | closing | choose it |
// | held, page marked | lift | open one page deeper | open the page |
// | held, back marked | lift | open one page up | close the page |
// | held, none marked | lift | open | none (the menu stays) |
// | held | cancel | open | unmark |
// | open | tap an action | closing | choose it |
// | open | tap a page row | open one page deeper | open the page |
// | open | tap the back row | open one page up | close the page |
// | open | tap an inert row | open | none |
// | open | the anchor again within the double-tap window | closing | close |
// | open | press outside | closing | close |
// | open, on a page | back | open one page up | close the page |
// | open, on the root | back | closing | close |
// | open | close | closing | close |
// | closing | open, tap, slide, lift, back, outside | closing | none |
// | closing | gone | closed | none |
final List<_Row> _table = [
  (
    'tap opens',
    _closed,
    const ChromeMenuEvent.open(),
    _open,
    const ChromeMenuEffect.show(),
  ),
  (
    'hold opens held',
    _closed,
    const ChromeMenuEvent.open(byHold: true),
    _held,
    const ChromeMenuEffect.show(byHold: true),
  ),
  (
    'closed ignores a tap',
    _closed,
    const ChromeMenuEvent.tap(ChromeMenuHit.action(0)),
    _closed,
    const ChromeMenuEffect.none(),
  ),
  (
    'closed ignores back',
    _closed,
    const ChromeMenuEvent.back(),
    _closed,
    const ChromeMenuEffect.none(),
  ),
  (
    'a second open does nothing',
    _open,
    const ChromeMenuEvent.open(),
    _open,
    const ChromeMenuEffect.none(),
  ),
  (
    'a held open over an open menu does nothing',
    _open,
    const ChromeMenuEvent.open(byHold: true),
    _open,
    const ChromeMenuEffect.none(),
  ),
  (
    'held slide marks an action',
    _held,
    const ChromeMenuEvent.slide(ChromeMenuHit.action(1)),
    const ChromeMenuPhase.open(held: true, marked: ChromeMenuHit.action(1)),
    const ChromeMenuEffect.mark(ChromeMenuHit.action(1)),
  ),
  (
    'held slide marks a page row',
    _held,
    const ChromeMenuEvent.slide(ChromeMenuHit.page(2)),
    const ChromeMenuPhase.open(held: true, marked: ChromeMenuHit.page(2)),
    const ChromeMenuEffect.mark(ChromeMenuHit.page(2)),
  ),
  (
    'held slide marks the back row',
    const ChromeMenuPhase.open(held: true, depth: 1),
    const ChromeMenuEvent.slide(ChromeMenuHit.back()),
    const ChromeMenuPhase.open(
      held: true,
      depth: 1,
      marked: ChromeMenuHit.back(),
    ),
    const ChromeMenuEffect.mark(ChromeMenuHit.back()),
  ),
  (
    'held slide onto an inert row unmarks',
    const ChromeMenuPhase.open(held: true, marked: ChromeMenuHit.action(1)),
    const ChromeMenuEvent.slide(ChromeMenuHit.none()),
    _held,
    const ChromeMenuEffect.mark(ChromeMenuHit.none()),
  ),
  (
    'a slide without a held press does nothing',
    _open,
    const ChromeMenuEvent.slide(ChromeMenuHit.action(0)),
    _open,
    const ChromeMenuEffect.none(),
  ),
  (
    'lift on a marked action chooses it',
    const ChromeMenuPhase.open(held: true, marked: ChromeMenuHit.action(1)),
    const ChromeMenuEvent.lift(),
    _closing,
    const ChromeMenuEffect.choose(1),
  ),
  (
    'lift on a marked page opens it',
    const ChromeMenuPhase.open(held: true, marked: ChromeMenuHit.page(2)),
    const ChromeMenuEvent.lift(),
    const ChromeMenuPhase.open(depth: 1),
    const ChromeMenuEffect.openPage(2),
  ),
  (
    'lift on the marked back row closes the page',
    const ChromeMenuPhase.open(
      held: true,
      depth: 1,
      marked: ChromeMenuHit.back(),
    ),
    const ChromeMenuEvent.lift(),
    _open,
    const ChromeMenuEffect.closePage(),
  ),
  (
    'lift with none marked leaves the menu open',
    _held,
    const ChromeMenuEvent.lift(),
    _open,
    const ChromeMenuEffect.none(),
  ),
  (
    'a cancelled press unmarks',
    const ChromeMenuPhase.open(held: true, marked: ChromeMenuHit.action(0)),
    const ChromeMenuEvent.cancel(),
    _open,
    const ChromeMenuEffect.mark(ChromeMenuHit.none()),
  ),
  (
    'a tap on an action chooses it',
    _open,
    const ChromeMenuEvent.tap(ChromeMenuHit.action(0)),
    _closing,
    const ChromeMenuEffect.choose(0),
  ),
  (
    'a tap on a page row opens the page',
    _open,
    const ChromeMenuEvent.tap(ChromeMenuHit.page(3)),
    const ChromeMenuPhase.open(depth: 1),
    const ChromeMenuEffect.openPage(3),
  ),
  (
    'a tap on the back row closes the page',
    const ChromeMenuPhase.open(depth: 2),
    const ChromeMenuEvent.tap(ChromeMenuHit.back()),
    const ChromeMenuPhase.open(depth: 1),
    const ChromeMenuEffect.closePage(),
  ),
  (
    'a tap on an inert row does nothing',
    _open,
    const ChromeMenuEvent.tap(ChromeMenuHit.none()),
    _open,
    const ChromeMenuEffect.none(),
  ),
  (
    'the anchor again closes',
    _open,
    const ChromeMenuEvent.anchorAgain(),
    _closing,
    const ChromeMenuEffect.close(),
  ),
  (
    'a press outside closes',
    _open,
    const ChromeMenuEvent.outside(),
    _closing,
    const ChromeMenuEffect.close(),
  ),
  (
    'back on a page closes the page',
    const ChromeMenuPhase.open(depth: 1),
    const ChromeMenuEvent.back(),
    _open,
    const ChromeMenuEffect.closePage(),
  ),
  (
    'back on the root closes the menu',
    _open,
    const ChromeMenuEvent.back(),
    _closing,
    const ChromeMenuEffect.close(),
  ),
  (
    'close closes',
    _open,
    const ChromeMenuEvent.close(),
    _closing,
    const ChromeMenuEffect.close(),
  ),
  (
    'close on a page closes the whole menu',
    const ChromeMenuPhase.open(depth: 2),
    const ChromeMenuEvent.close(),
    _closing,
    const ChromeMenuEffect.close(),
  ),
  (
    'closing ignores an open',
    _closing,
    const ChromeMenuEvent.open(),
    _closing,
    const ChromeMenuEffect.none(),
  ),
  (
    'closing ignores a tap',
    _closing,
    const ChromeMenuEvent.tap(ChromeMenuHit.action(0)),
    _closing,
    const ChromeMenuEffect.none(),
  ),
  (
    'closing ignores a lift',
    _closing,
    const ChromeMenuEvent.lift(),
    _closing,
    const ChromeMenuEffect.none(),
  ),
  (
    'closing ignores back',
    _closing,
    const ChromeMenuEvent.back(),
    _closing,
    const ChromeMenuEffect.none(),
  ),
  (
    'closing ignores outside',
    _closing,
    const ChromeMenuEvent.outside(),
    _closing,
    const ChromeMenuEffect.none(),
  ),
  (
    'gone closes',
    _closing,
    const ChromeMenuEvent.gone(),
    _closed,
    const ChromeMenuEffect.none(),
  ),
];

void main() {
  group('ChromeMenuGesture.step', () {
    for (final (name, phase, event, next, effect) in _table) {
      test(name, () {
        final step = ChromeMenuGesture.step(phase, event);
        expect(step.phase, next);
        expect(step.effect, effect);
      });
    }

    test('one row per open: after a choice nothing else is chosen', () {
      var phase = const ChromeMenuPhase.closed();
      final effects = <ChromeMenuEffect>[];
      for (final event in [
        const ChromeMenuEvent.open(),
        const ChromeMenuEvent.tap(ChromeMenuHit.action(0)),
        const ChromeMenuEvent.tap(ChromeMenuHit.action(1)),
        const ChromeMenuEvent.tap(ChromeMenuHit.action(0)),
      ]) {
        final step = ChromeMenuGesture.step(phase, event);
        phase = step.phase;
        effects.add(step.effect);
      }
      expect(effects.whereType<ChromeMenuEffect$Choose>().map((e) => e.row), [
        0,
      ]);
    });
  });
}
