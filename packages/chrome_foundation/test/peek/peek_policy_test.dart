/// The peek's gesture as one table: every phase against every trigger, per
/// preset, read from the pure step.
///
/// **Seam:** `PeekPolicy.step` alone; no widget.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// (name, policy, from, trigger, hasMenu, next, effect)
typedef _Row = (
  String,
  PeekPolicy,
  PeekPhase,
  PeekTrigger,
  bool,
  PeekPhase,
  PeekEffect,
);

const _chat = PeekPolicy.chatPreview;
const _passive = PeekPolicy.chatPreviewPassive;
const _sticker = PeekPolicy.sticker;
const _gif = PeekPolicy.gif;
const _mouse = PeekPolicy.contentPointer;

const _idle = PeekPhase.idle();
const _pressing = PeekPhase.pressing();
const _closing = PeekPhase.closing();
const _expanding = PeekPhase.expanding();

const _close = PeekEffect.close();
const _none = PeekEffect.none();
const _refuse = PeekEffect.refuse();

PeekTrigger _move(double dy, {double distance = 0}) =>
    PeekTrigger.move(delta: Offset(0, dy), distance: distance);

final List<_Row> _table = [
  // --- idle and the hold ---
  (
    'a press starts the hold',
    _chat,
    _idle,
    const PeekTrigger.press(),
    true,
    _pressing,
    const PeekEffect.startHold(),
  ),
  (
    'idle ignores a lift',
    _chat,
    _idle,
    const PeekTrigger.lift(),
    true,
    _idle,
    _none,
  ),
  (
    'a move past the slop ends the hold',
    _sticker,
    _pressing,
    _move(0, distance: 11),
    true,
    _idle,
    _none,
  ),
  (
    'a move within the slop keeps it',
    _sticker,
    _pressing,
    _move(0, distance: 9),
    true,
    _pressing,
    _none,
  ),
  (
    'a lift before the hold is a tap',
    _chat,
    _pressing,
    const PeekTrigger.lift(),
    true,
    _idle,
    _none,
  ),
  (
    'a cancel before the hold',
    _chat,
    _pressing,
    const PeekTrigger.cancel(),
    true,
    _idle,
    _none,
  ),
  (
    'the hold shows a waiting card',
    _chat,
    _pressing,
    const PeekTrigger.holdElapsed(),
    true,
    const PeekPhase.opening(ready: false),
    const PeekEffect.show(),
  ),
  (
    'the hold shows a content peek at once',
    _sticker,
    _pressing,
    const PeekTrigger.holdElapsed(),
    true,
    const PeekPhase.peeking(),
    const PeekEffect.show(),
  ),
  // --- opening (guarded) ---
  (
    'ready starts the open',
    _chat,
    const PeekPhase.opening(ready: false),
    const PeekTrigger.ready(),
    true,
    const PeekPhase.opening(),
    const PeekEffect.startOpen(),
  ),
  (
    'a second ready changes nothing',
    _chat,
    const PeekPhase.opening(),
    const PeekTrigger.ready(),
    true,
    const PeekPhase.opening(),
    _none,
  ),
  (
    'a press while opening is refused',
    _chat,
    const PeekPhase.opening(),
    const PeekTrigger.press(),
    true,
    const PeekPhase.opening(),
    _refuse,
  ),
  (
    'back while opening is refused',
    _chat,
    const PeekPhase.opening(),
    const PeekTrigger.back(),
    true,
    const PeekPhase.opening(),
    _refuse,
  ),
  (
    'a press outside while opening is refused',
    _chat,
    const PeekPhase.opening(),
    const PeekTrigger.tapOutside(),
    true,
    const PeekPhase.opening(),
    _refuse,
  ),
  (
    'a lift while opening is remembered',
    _chat,
    const PeekPhase.opening(),
    const PeekTrigger.lift(),
    true,
    const PeekPhase.opening(held: false),
    _none,
  ),
  (
    'the open ends under the finger: peeking',
    _chat,
    const PeekPhase.opening(),
    const PeekTrigger.animationEnd(),
    true,
    const PeekPhase.peeking(up: true),
    _none,
  ),
  (
    'the open ends after a lift: pinned with the menu',
    _chat,
    const PeekPhase.opening(held: false),
    const PeekTrigger.animationEnd(),
    true,
    const PeekPhase.pinned(menu: true),
    _none,
  ),
  (
    'the open ends after a lift, passive: closes',
    _passive,
    const PeekPhase.opening(held: false),
    const PeekTrigger.animationEnd(),
    false,
    _closing,
    _close,
  ),
  (
    'a rotation while opening closes',
    _chat,
    const PeekPhase.opening(),
    const PeekTrigger.metricsChanged(),
    true,
    _closing,
    _close,
  ),
  (
    'the host closes while opening',
    _chat,
    const PeekPhase.opening(),
    const PeekTrigger.close(),
    true,
    _closing,
    _close,
  ),
  // --- peeking: slide, pull, menu, lift ---
  (
    'a sticker slides to the next cell',
    _sticker,
    const PeekPhase.peeking(menu: true, up: true),
    const PeekTrigger.sourceChanged(),
    true,
    const PeekPhase.peeking(up: true),
    const PeekEffect.swap(),
  ),
  (
    'a card does not slide',
    _chat,
    const PeekPhase.peeking(up: true),
    const PeekTrigger.sourceChanged(),
    true,
    const PeekPhase.peeking(up: true),
    _none,
  ),
  (
    'a GIF follows a pull',
    _gif,
    const PeekPhase.peeking(up: true),
    _move(-20),
    true,
    const PeekPhase.peeking(pull: -20, up: true),
    const PeekEffect.track(-20),
  ),
  (
    'a GIF pulled past 55 shows its menu',
    _gif,
    const PeekPhase.peeking(pull: -40, up: true),
    _move(-20),
    true,
    const PeekPhase.peeking(menu: true, up: true),
    const PeekEffect.showMenu(pull: -60),
  ),
  (
    'a GIF with no menu keeps following, to the limit',
    _gif,
    const PeekPhase.peeking(pull: -40, up: true),
    _move(-40),
    false,
    const PeekPhase.peeking(pull: -60, up: true),
    const PeekEffect.track(-60),
  ),
  (
    'a pull down stays at rest',
    _gif,
    const PeekPhase.peeking(up: true),
    _move(30),
    true,
    const PeekPhase.peeking(up: true),
    const PeekEffect.track(0),
  ),
  (
    'a GIF is not pulled before it is up',
    _gif,
    const PeekPhase.peeking(),
    _move(-20),
    true,
    const PeekPhase.peeking(),
    _none,
  ),
  (
    'a passive card pulled past 60 expands',
    _passive,
    const PeekPhase.peeking(pull: -50, up: true),
    _move(-10),
    false,
    _expanding,
    const PeekEffect.expand(pull: -60),
  ),
  (
    'a passive card pulled less follows linearly',
    _passive,
    const PeekPhase.peeking(pull: -10, up: true),
    _move(-10),
    false,
    const PeekPhase.peeking(pull: -20, up: true),
    const PeekEffect.track(-20),
  ),
  (
    'the menu delay brings the menu up',
    _sticker,
    const PeekPhase.peeking(up: true),
    const PeekTrigger.menuDelayElapsed(),
    true,
    const PeekPhase.peeking(menu: true, up: true),
    const PeekEffect.showMenu(),
  ),
  (
    'the menu delay with no menu does nothing',
    _sticker,
    const PeekPhase.peeking(up: true),
    const PeekTrigger.menuDelayElapsed(),
    false,
    const PeekPhase.peeking(up: true),
    _none,
  ),
  (
    'the open ending marks the peek up',
    _sticker,
    const PeekPhase.peeking(),
    const PeekTrigger.animationEnd(),
    true,
    const PeekPhase.peeking(up: true),
    _none,
  ),
  (
    'a lift with no menu closes a sticker',
    _sticker,
    const PeekPhase.peeking(up: true),
    const PeekTrigger.lift(),
    true,
    _closing,
    _close,
  ),
  (
    'a lift with the menu up pins a sticker',
    _sticker,
    const PeekPhase.peeking(menu: true, up: true),
    const PeekTrigger.lift(),
    true,
    const PeekPhase.pinned(menu: true),
    _none,
  ),
  (
    'a lift pins a card with its menu',
    _chat,
    const PeekPhase.peeking(up: true),
    const PeekTrigger.lift(),
    true,
    const PeekPhase.pinned(menu: true),
    _none,
  ),
  (
    'a lift pins a card with no menu',
    _chat,
    const PeekPhase.peeking(up: true),
    const PeekTrigger.lift(),
    false,
    const PeekPhase.pinned(),
    _none,
  ),
  (
    'a lift closes a passive card',
    _passive,
    const PeekPhase.peeking(up: true),
    const PeekTrigger.lift(),
    false,
    _closing,
    _close,
  ),
  (
    'a mouse lift closes',
    _mouse,
    const PeekPhase.peeking(up: true),
    const PeekTrigger.lift(),
    true,
    _closing,
    _close,
  ),
  (
    'back closes a held peek',
    _sticker,
    const PeekPhase.peeking(up: true),
    const PeekTrigger.back(),
    true,
    _closing,
    _close,
  ),
  (
    'a rotation closes a held card',
    _chat,
    const PeekPhase.peeking(up: true),
    const PeekTrigger.metricsChanged(),
    true,
    _closing,
    _close,
  ),
  (
    'a rotation leaves a content peek',
    _sticker,
    const PeekPhase.peeking(up: true),
    const PeekTrigger.metricsChanged(),
    true,
    const PeekPhase.peeking(up: true),
    _none,
  ),
  (
    'a row chosen while held',
    _sticker,
    const PeekPhase.peeking(menu: true, up: true),
    const PeekTrigger.choose(),
    true,
    _closing,
    const PeekEffect.choose(),
  ),
  // --- pinned ---
  (
    'a row chosen closes, then runs',
    _chat,
    const PeekPhase.pinned(menu: true),
    const PeekTrigger.choose(),
    true,
    _closing,
    const PeekEffect.choose(),
  ),
  (
    'a choose with no menu is nothing',
    _chat,
    const PeekPhase.pinned(),
    const PeekTrigger.choose(),
    false,
    const PeekPhase.pinned(),
    _none,
  ),
  (
    'a tap on the card expands',
    _chat,
    const PeekPhase.pinned(menu: true),
    const PeekTrigger.tapContent(),
    true,
    _expanding,
    const PeekEffect.expand(),
  ),
  (
    'a tap on a sticker does not expand',
    _sticker,
    const PeekPhase.pinned(menu: true),
    const PeekTrigger.tapContent(),
    true,
    const PeekPhase.pinned(menu: true),
    _none,
  ),
  (
    'a press outside closes',
    _chat,
    const PeekPhase.pinned(menu: true),
    const PeekTrigger.tapOutside(),
    true,
    _closing,
    _close,
  ),
  (
    'back closes',
    _chat,
    const PeekPhase.pinned(menu: true),
    const PeekTrigger.back(),
    true,
    _closing,
    _close,
  ),
  (
    'a rotation closes a pinned card',
    _chat,
    const PeekPhase.pinned(menu: true),
    const PeekTrigger.metricsChanged(),
    true,
    _closing,
    _close,
  ),
  (
    'a second lift is nothing',
    _chat,
    const PeekPhase.pinned(menu: true),
    const PeekTrigger.lift(),
    true,
    const PeekPhase.pinned(menu: true),
    _none,
  ),
  // --- going ---
  (
    'the expand ends: handed over',
    _chat,
    _expanding,
    const PeekTrigger.animationEnd(),
    true,
    _idle,
    const PeekEffect.expanded(),
  ),
  (
    'a back while expanding is refused',
    _chat,
    _expanding,
    const PeekTrigger.back(),
    true,
    _expanding,
    _refuse,
  ),
  (
    'the close ends: removed',
    _chat,
    _closing,
    const PeekTrigger.animationEnd(),
    true,
    _idle,
    const PeekEffect.remove(),
  ),
  (
    'a close while closing is refused',
    _chat,
    _closing,
    const PeekTrigger.close(),
    true,
    _closing,
    _refuse,
  ),
  (
    'a choose while closing is refused',
    _chat,
    _closing,
    const PeekTrigger.choose(),
    true,
    _closing,
    _refuse,
  ),
  (
    'a press while closing is refused',
    _chat,
    _closing,
    const PeekTrigger.press(),
    true,
    _closing,
    _refuse,
  ),
  (
    'a cancel takes a pinned peek away at once',
    _chat,
    const PeekPhase.pinned(menu: true),
    const PeekTrigger.cancel(),
    true,
    _idle,
    const PeekEffect.remove(),
  ),
  (
    'a cancel takes a closing peek away at once',
    _chat,
    _closing,
    const PeekTrigger.cancel(),
    true,
    _idle,
    const PeekEffect.remove(),
  ),
];

void main() {
  group('the state × trigger table', () {
    for (final (name, policy, from, trigger, hasMenu, next, effect) in _table) {
      test('$name: $from + $trigger → $next, $effect', () {
        final step = policy.step(from, trigger, hasMenu: hasMenu);
        expect(step.phase, next);
        expect(step.effect, effect);
      });
    }
  });

  group('the presets', () {
    test('a chat preview holds for the long press, waits 200 ms for its '
        'content and guards its open', () {
      expect(_chat.holdDelay, const Duration(milliseconds: 400));
      expect(_chat.waitsForReady, const Duration(milliseconds: 200));
      expect(_chat.guardsOpening, isTrue);
      expect(_chat.onLift, PeekLift.pin);
      expect(_chat.tapContentExpands, isTrue);
      expect(_chat.closesOnMetrics, isTrue);
      expect(_chat.replacesOpen, isFalse);
      expect(_chat.closesKeyboard, isTrue);
    });

    test('a passive card expands at a pull of 60, linearly', () {
      expect(_passive.pull, const PeekPull.expand(threshold: 60, limit: 60));
      expect(_passive.pull.visible(-42), -42);
      expect(_passive.onLift, PeekLift.close);
    });

    test('a GIF pulls with a rubber band of 200 to 60, its menu at 55', () {
      expect(
        _gif.pull,
        const PeekPull.pin(threshold: 55, limit: 60, rubber: 200),
      );
      const moved = (1 - 1 / (60 * 0.55 / 200 + 1)) * 200;
      expect(_gif.pull.visible(-60), moreOrLessEquals(-moved));
      expect(_gif.menuDelay, const Duration(milliseconds: 2000));
    });

    test('content peeks hold 200 ms (500 under a mouse), slop 10, replace '
        'the one up and leave the keyboard to the panel', () {
      for (final policy in [_sticker, _gif]) {
        expect(policy.holdDelay, const Duration(milliseconds: 200));
        expect(policy.slop, 10);
        expect(policy.replacesOpen, isTrue);
        expect(policy.closesKeyboard, isFalse);
      }
      expect(_mouse.holdDelay, const Duration(milliseconds: 500));
      expect(_mouse.haptics, isFalse);
      expect(_sticker.menuDelay, const Duration(milliseconds: 1300));
    });

    test('the card motion: 190 ms overshoot up, 150 ms quint down, a 200 ms '
        'bounce', () {
      const motion = PeekMotion.card;
      expect(motion.open.duration, const Duration(milliseconds: 190));
      expect(motion.open.curve, const OvershootCurve(1.02));
      expect(motion.close.duration, const Duration(milliseconds: 150));
      expect(motion.close.curve, Curves.easeOutQuint);
      expect(motion.expand?.duration, const Duration(milliseconds: 200));
      // Going, the value falls from 1 by the quint over the going's time.
      expect(motion.valueOf(1, closing: true), 1);
      expect(motion.valueOf(0, closing: true), 0);
      expect(
        motion.valueOf(0.5, closing: true),
        moreOrLessEquals(1 - Curves.easeOutQuint.transform(0.5)),
      );
      // The open passes 1 before it settles.
      expect(motion.valueOf(0.8, closing: false), greaterThan(1));
    });
  });
}
