import 'dart:math' as math;

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reaction_support.dart';

const _slot = Rect.fromLTWH(100, 100, 34, 34);
const _place = Rect.fromLTWH(20, 400, 20, 20);
const _message = 7;

/// A chip of the user's, new, at [place].
final class _Chip {
  _Chip(this.flight, {int message = _message, Reaction reaction = thumb}) {
    target = ReactionFlightTarget(
      message: message,
      reaction: reaction,
      picture: () => place,
      mine: true,
    );
    flight.attach(target);
  }

  final ReactionFlight flight;
  late final ReactionFlightTarget target;
  Rect place = _place;

  bool get waits => target.value.flying;

  void leave() => flight.detach(target);
}

void main() {
  var effects = 0;
  late ReactionFlight flight;

  setUp(() {
    effects = 0;
    flight = ReactionFlight(
      set: reactionSet,
      onEffect: () => effects++,
      random: math.Random(1),
    );
  });

  void phone({bool animates = true}) => flight.configure(
    policy: const ReactionFlightPolicy.mobile(),
    animates: animates,
  );
  void desktop({bool animates = true}) => flight.configure(
    policy: const ReactionFlightPolicy.desktop(),
    animates: animates,
  );

  ReactionFlightRun run() => flight.runs.value.single;

  Future<void> after(WidgetTester tester, int ms) =>
      tester.pump(Duration(milliseconds: ms));

  /// The body, then a frame that ends every run; the flight is let go.
  void flightTest(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, (tester) async {
        addTearDown(() => flight.dispose());
        await body(tester);
        flight.clear();
        await tester.pump();
      });

  group('a phone', () {
    setUp(phone);

    flightTest('goes from the slot to the chip, then plays around it', (
      tester,
    ) async {
      final chip = _Chip(flight);
      flight.start(_message, thumb, origin: _slot);
      expect(chip.waits, isTrue, reason: 'left out from the first frame');

      await after(tester, 0);
      expect(run().picture, _slot, reason: 'with the message');
      expect(flight.isOut(thumb), isTrue);

      await after(tester, 240);
      expect(run().effect, isNull);
      expect(effects, 0);

      await after(tester, 10);
      expect(
        run().effect!.box,
        Rect.fromCenter(center: _place.center, width: 80, height: 80),
      );
      expect(effects, 1);
      expect(chip.waits, isTrue);

      await after(tester, 100);
      expect(run().picture, isNull);
      expect(chip.waits, isFalse);
      expect(flight.isOut(thumb), isFalse);

      await after(tester, 1200);
      expect(flight.runs.value, isEmpty);
    });

    flightTest('without an origin plays in place at once', (tester) async {
      final chip = _Chip(flight);
      flight.start(_message, thumb);
      expect(chip.waits, isFalse);

      await after(tester, 0);
      expect(run().picture, isNull);
      expect(run().effect!.box.center, _place.center);
      expect(effects, 1);
    });

    flightTest('tells the chip to play what the reaction does once, as the '
        'picture lands', (tester) async {
      final chip = _Chip(flight);
      flight.start(_message, thumb, origin: _slot);
      await after(tester, 0);
      await after(tester, 340);
      expect(run().effect, isNotNull);
      expect(chip.target.takeActivation(), isFalse);
      await after(tester, 10);
      expect(chip.target.takeActivation(), isTrue);
      expect(chip.target.takeActivation(), isFalse);
      await after(tester, 100);
      expect(chip.target.takeActivation(), isFalse);
    });

    flightTest('in place the chip plays with the effect', (tester) async {
      final chip = _Chip(flight);
      flight.start(_message, thumb);
      expect(chip.target.takeActivation(), isFalse);
      await after(tester, 0);
      expect(run().effect, isNotNull);
      expect(chip.target.takeActivation(), isTrue);
    });

    flightTest('a run that gives way on its way plays nothing', (tester) async {
      final chip = _Chip(flight);
      flight.start(_message, thumb, origin: _slot);
      await after(tester, 0);
      await after(tester, 100);
      flight.cancel(_message);
      await after(tester, 100);
      await after(tester, 100);
      expect(chip.target.takeActivation(), isFalse);
    });

    flightTest('a quick reaction plays 50 ms after the message changed, its '
        'picture with it', (tester) async {
      final chip = _Chip(flight);
      flight.start(_message, thumb, quick: true);
      expect(chip.waits, isFalse);
      await after(tester, 0);
      await after(tester, 49);
      expect(run().effect, isNull);
      expect(chip.target.takeActivation(), isFalse);
      await after(tester, 1);
      expect(run().effect!.elapsed, Duration.zero);
      expect(chip.target.takeActivation(), isTrue);
      expect(effects, 1);
    });

    for (final (thrown, ofSet, ofCustom) in <(ReactionThrow, Matcher, Matcher)>[
      (
        ReactionThrow.burst,
        isA<ReactionSwarm$Burst>(),
        isA<ReactionSwarm$Mobile>(),
      ),
      (
        ReactionThrow.spread,
        isA<ReactionSwarm$Mobile>(),
        isA<ReactionSwarm$Mobile>(),
      ),
    ]) {
      flightTest('throws the copies the host chose: ${thrown.name}', (
        tester,
      ) async {
        flight.configure(
          policy: ReactionFlightPolicy.mobile(thrown: thrown),
          animates: true,
        );
        _Chip(flight);
        flight.start(_message, thumb);
        expect(run().swarm, ofSet);
        flight
          ..clear()
          ..start(_message, custom);
        expect(run().swarm, ofCustom);
      });
    }

    test('throws the burst unless told', () {
      expect(const ReactionStyle().mobileFlight.thrown, ReactionThrow.burst);
    });

    flightTest('waits for a chip that comes late', (tester) async {
      flight.start(_message, thumb, origin: _slot);
      await after(tester, 0);
      await after(tester, 100);
      expect(run().picture, isNull);

      final chip = _Chip(flight);
      expect(chip.waits, isTrue);
      await after(tester, 16);
      expect(run().picture, _slot, reason: 'the whole way is still ahead');
    });

    flightTest('gives up on a chip that never comes', (tester) async {
      flight.start(_message, thumb, origin: _slot);
      await after(tester, 0);
      await after(tester, 499);
      expect(flight.runs.value, hasLength(1));
      await after(tester, 1);
      expect(flight.runs.value, isEmpty);
    });

    flightTest('ends when its chip goes', (tester) async {
      final chip = _Chip(flight);
      flight.start(_message, thumb, origin: _slot);
      await after(tester, 0);
      await after(tester, 150);
      chip.leave();
      await after(tester, 16);

      expect(flight.runs.value, isEmpty);
      expect(effects, 0);
    });

    flightTest('goes on when the chip is made again in the frame', (
      tester,
    ) async {
      final chip = _Chip(flight);
      flight.start(_message, thumb, origin: _slot);
      await after(tester, 0);
      await after(tester, 150);
      chip.leave();
      final again = _Chip(flight);
      expect(again.waits, isTrue);
      await after(tester, 16);

      expect(run().picture, isNotNull);
    });

    flightTest('ends when the choice is refused and the chip stays', (
      tester,
    ) async {
      final chip = _Chip(flight);
      flight.start(_message, thumb, origin: _slot);
      await after(tester, 0);
      await after(tester, 150);
      chip.target.mine = false;
      await after(tester, 16);

      expect(flight.runs.value, isEmpty);
      expect(chip.waits, isFalse);
    });

    flightTest('plays around a chip that is not the user\'s', (tester) async {
      _Chip(flight).target.mine = false;
      flight.start(_message, thumb);
      await after(tester, 0);
      await after(tester, 100);

      expect(run().effect, isNotNull);
    });

    flightTest('a second run fades the first out in 150 ms', (tester) async {
      final first = _Chip(flight);
      final second = _Chip(flight, message: 8, reaction: heart);
      flight.start(_message, thumb, origin: _slot);
      await after(tester, 0);
      await after(tester, 150);

      flight.start(8, heart, origin: _slot);
      expect(first.waits, isFalse, reason: 'its chip has its picture back');
      expect(second.waits, isTrue);
      await after(tester, 75);
      expect(flight.runs.value.first.opacity, 0.5);
      expect(flight.runs.value.last.opacity, 1);
      await after(tester, 75);
      expect(run().reaction, heart);
    });

    flightTest('a sent message fades every run out', (tester) async {
      final chip = _Chip(flight);
      flight.start(_message, thumb, origin: _slot);
      await after(tester, 0);
      await after(tester, 150);

      flight.cancelAll();
      expect(chip.waits, isFalse);
      expect(flight.runs.value, hasLength(1));
      await after(tester, 150);
      expect(flight.runs.value, isEmpty);
    });

    flightTest('a cancel of one message leaves the others', (tester) async {
      _Chip(flight);
      flight.start(_message, thumb);
      await after(tester, 0);
      flight.cancel(8);
      expect(run().opacity, 1);
      await after(tester, 100);
      expect(run().opacity, 1);
    });

    flightTest('leaving the chat drops it at once', (tester) async {
      final chip = _Chip(flight);
      flight.start(_message, thumb, origin: _slot);
      await after(tester, 0);
      await after(tester, 150);

      flight.clear();
      expect(flight.runs.value, isEmpty);
      expect(chip.waits, isFalse);
    });

    flightTest('lands where the chat has scrolled the chip to', (tester) async {
      final chip = _Chip(flight);
      flight.start(_message, thumb, origin: _slot);
      await after(tester, 0);
      chip.place = _place.translate(0, -60);
      await after(tester, 349);

      expect(run().picture!.center.dy, closeTo(350, 1));
      expect(run().effect!.box.center, chip.place.center);
    });

    flightTest('a burst of choices is one run and one tick', (tester) async {
      _Chip(flight);
      for (var i = 0; i < 5; i++) {
        flight.start(_message, thumb);
        await after(tester, 20);
      }
      expect(effects, 1);
      await after(tester, 150);
      expect(flight.runs.value, hasLength(1));
    });

    flightTest('the tick is guarded for 200 ms from the last one', (
      tester,
    ) async {
      _Chip(flight);
      flight.start(_message, thumb);
      await after(tester, 0);
      expect(effects, 1);
      await after(tester, 199);
      flight.start(_message, thumb);
      await after(tester, 0);
      expect(effects, 1);

      await after(tester, 1);
      flight.start(_message, thumb);
      await after(tester, 0);
      expect(effects, 2);
    });

    flightTest('an effect ends at 2000 ms, whatever its content', (
      tester,
    ) async {
      flight.dispose();
      flight = ReactionFlight(set: _AroundSet());
      phone();
      _Chip(flight);
      flight.start(_message, thumb);
      await after(tester, 0);
      expect(run().swarm, isNull);
      expect(run().content, _AroundSet.effect);
      await after(tester, 1999);
      expect(flight.runs.value, hasLength(1));
      await after(tester, 1);
      expect(flight.runs.value, isEmpty);
    });
  });

  group('motion off', () {
    setUp(() => phone(animates: false));

    flightTest('nothing runs and nothing is left out', (tester) async {
      final chip = _Chip(flight);
      flight.start(_message, thumb, origin: _slot);

      expect(flight.runs.value, isEmpty);
      expect(chip.waits, isFalse);
    });

    flightTest('drops what runs', (tester) async {
      phone();
      final chip = _Chip(flight);
      flight.start(_message, thumb, origin: _slot);
      await after(tester, 0);
      phone(animates: false);

      expect(flight.runs.value, isEmpty);
      expect(chip.waits, isFalse);
    });
  });

  group('a desktop', () {
    setUp(desktop);

    flightTest('goes on an arc 50 above its higher end, then plays', (
      tester,
    ) async {
      _Chip(flight);
      flight.start(_message, thumb, origin: _slot);
      await after(tester, 0);
      expect(run().picture, _slot);

      var top = double.infinity;
      for (var ms = 0; ms < 295; ms += 5) {
        await after(tester, 5);
        top = math.min(top, run().picture!.top);
      }
      expect(top, closeTo(50, 0.5));
      expect(effects, 0);
      await after(tester, 5);
      expect(run().picture, isNull);
      expect(run().effect!.box.size, const Size.square(64));
      expect(effects, 1);
    });

    flightTest('lands where the chat has scrolled the chip to', (tester) async {
      final chip = _Chip(flight);
      flight.start(_message, thumb, origin: _slot);
      await after(tester, 0);
      await after(tester, 100);
      chip.place = _place.translate(0, -60);
      await after(tester, 199);
      expect(run().picture!.center.dy, closeTo(350, 3));

      await after(tester, 1);
      expect(run().effect!.box.center, chip.place.center);
      chip.place = _place;
      await after(tester, 16);
      expect(run().effect!.box.center, _place.center);
    });

    flightTest('runs nothing with motion off, from a slot or in place', (
      tester,
    ) async {
      desktop(animates: false);
      final chip = _Chip(flight);
      flight
        ..start(_message, thumb, origin: _slot)
        ..start(_message, thumb);
      await after(tester, 0);

      expect(flight.runs.value, isEmpty);
      expect(chip.waits, isFalse);
      expect(effects, 0);
    });

    flightTest('runs one on each chip', (tester) async {
      _Chip(flight);
      _Chip(flight, message: 8, reaction: heart);
      flight
        ..start(_message, thumb, origin: _slot)
        ..start(8, heart, origin: _slot);
      await after(tester, 0);
      await after(tester, 100);

      expect(flight.runs.value, hasLength(2));
      expect(flight.runs.value.map((run) => run.opacity), everyElement(1));
    });

    flightTest('a new run on a chip takes the old one\'s place', (
      tester,
    ) async {
      _Chip(flight);
      flight.start(_message, thumb);
      await after(tester, 0);
      final first = run();
      flight.start(_message, thumb);

      expect(run(), isNot(same(first)));
    });
  });

  group('a swarm', () {
    test('of a phone rises, falls past the box and is gone', () {
      final swarm = ReactionSwarm.mobile(extent: 80, random: math.Random(3));
      for (var i = 0; i < swarm.count; i++) {
        final top = swarm.copyAt(i, const Duration(milliseconds: 309));
        expect(top.center.dy, inInclusiveRange(0, 41));
        expect(top.center.dx, inInclusiveRange(0, 80));
        expect(top.size, inInclusiveRange(4, swarm.largest));
        expect(top.angle.abs(), lessThanOrEqualTo(20 * math.pi / 180));
        expect(swarm.copyAt(i, Duration.zero).opacity, 0);
        expect(swarm.copyAt(i, swarm.duration).opacity, 0);
      }
    });

    test('a burst starts in the picture, spreads 22 to each side, and falls '
        'past the chip, the lowest copy first', () {
      final swarm = ReactionSwarm.burst(extent: 80, random: math.Random(3));
      expect(swarm.count, 12);
      final ends = <int>{};
      for (var i = 0; i < swarm.count; i++) {
        final first = swarm.copyAt(i, const Duration(milliseconds: 1));
        expect((first.center - const Offset(40, 40)).distance, lessThan(1));
        final top = swarm.copyAt(i, const Duration(milliseconds: 230));
        expect(top.center.dy, inInclusiveRange(6, 29));
        expect(top.center.dx, inInclusiveRange(17, 63));
        expect(top.size, inInclusiveRange(8.8, 13.6));
        var gone = 230;
        while (swarm.copyAt(i, Duration(milliseconds: gone)).size > 0) {
          gone += 10;
        }
        ends.add(gone);
        expect(gone, inInclusiveRange(620, 1200));
        final last = swarm.copyAt(i, Duration(milliseconds: gone - 10));
        expect(last.center.dy, inInclusiveRange(64, 70));
        expect(last.opacity, lessThan(0.2));
      }
      expect(ends.length, greaterThan(6));
    });

    test('of a desktop scales in, ends below the chip and is gone', () {
      final swarm = ReactionSwarm.desktop(extent: 64, random: math.Random(3));
      for (var i = 0; i < swarm.count; i++) {
        expect(swarm.copyAt(i, Duration.zero).size, 0);
        final whole = swarm.copyAt(i, const Duration(milliseconds: 300));
        expect(whole.size, inInclusiveRange(12, 18));
        expect(swarm.copyAt(i, swarm.duration).size, 0);
      }
    });
  });
}

final class _AroundSet implements ReactionSet {
  static const effect = ContentKey.document('around');

  @override
  List<Reaction> get order => reactionSet.order;

  @override
  bool contains(Reaction reaction) => reactionSet.contains(reaction);

  @override
  ContentKey? contentOf(Reaction reaction, ReactionRole role) =>
      role == ReactionRole.around ? effect : null;
}
