import 'package:content_model/content_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';

/// One input to a link over time, and what the status reads after it.
sealed class _Step {
  const _Step();
}

/// The device's network changes.
final class _Network extends _Step {
  const _Network({required this.online});
  final bool online;
}

/// A request of the owner's was answered or went unanswered.
final class _Request extends _Step {
  const _Request({required this.answered});
  final bool answered;
}

/// Time passes.
final class _Elapse extends _Step {
  const _Elapse(this.duration);
  final Duration duration;
}

/// The status reads [status], after [probes] probes so far.
final class _Expect extends _Step {
  const _Expect(this.status, {this.probes});
  final ConnectionStatus status;
  final int? probes;
}

const _waiting = ConnectionStatus.waitingForNetwork;
const _connecting = ConnectionStatus.connecting;
const _online = ConnectionStatus.online;

Duration _s(num seconds) => Duration(milliseconds: (seconds * 1000).round());

/// A scenario: the network and link at the start, how each probe answers
/// (true answered; the last value repeats), how long a probe takes, and the
/// steps.
typedef _Scenario = ({
  bool network,
  bool reachable,
  List<bool> probeAnswers,
  Duration probeTakes,
  LinkProbePolicy policy,
  List<_Step> steps,
});

_Scenario _scenario(
  List<_Step> steps, {
  bool network = true,
  bool reachable = true,
  List<bool> probeAnswers = const [false],
  Duration probeTakes = Duration.zero,
  LinkProbePolicy policy = LinkProbePolicy.standard,
}) => (
  network: network,
  reachable: reachable,
  probeAnswers: probeAnswers,
  probeTakes: probeTakes,
  policy: policy,
  steps: steps,
);

void main() {
  // Device network × the transport's evidence × time → status. The
  // standard policy: one unanswered request drops the link; probes after
  // 1 s, then 2, 4, 8, 16, 16 s.
  final table = <String, _Scenario>{
    'a network that answers reads online': _scenario([
      const _Request(answered: true),
      const _Expect(_online, probes: 0),
    ]),
    'a network that carries nothing: an unanswered request reads '
        'connecting while the device still reports a network': _scenario([
      const _Request(answered: false),
      const _Expect(_connecting, probes: 0),
      _Elapse(_s(0.999)),
      const _Expect(_connecting, probes: 0),
      _Elapse(_s(0.001)),
      const _Expect(_connecting, probes: 1),
    ]),
    'probes back off 1, 2, 4, 8, 16 s and stay at 16 s': _scenario([
      const _Request(answered: false),
      _Elapse(_s(1)),
      const _Expect(_connecting, probes: 1),
      _Elapse(_s(2)),
      const _Expect(_connecting, probes: 2),
      _Elapse(_s(4)),
      const _Expect(_connecting, probes: 3),
      _Elapse(_s(8)),
      const _Expect(_connecting, probes: 4),
      _Elapse(_s(16)),
      const _Expect(_connecting, probes: 5),
      _Elapse(_s(15.9)),
      const _Expect(_connecting, probes: 5),
      _Elapse(_s(0.1)),
      const _Expect(_connecting, probes: 6),
    ]),
    'a probe answered brings it back online': _scenario(
      probeAnswers: [false, true],
      [
        const _Request(answered: false),
        _Elapse(_s(1)),
        const _Expect(_connecting, probes: 1),
        _Elapse(_s(2)),
        const _Expect(_online, probes: 2),
        _Elapse(_s(60)),
        const _Expect(_online, probes: 2),
      ],
    ),
    'a request answered meanwhile brings it back and stops the probes':
        _scenario([
          const _Request(answered: false),
          _Elapse(_s(0.5)),
          const _Request(answered: true),
          const _Expect(_online, probes: 0),
          _Elapse(_s(60)),
          const _Expect(_online, probes: 0),
        ]),
    'no network outranks the evidence, and nothing probes without one':
        _scenario([
          const _Network(online: false),
          const _Request(answered: false),
          const _Expect(_waiting, probes: 0),
          _Elapse(_s(60)),
          const _Expect(_waiting, probes: 0),
        ]),
    'the network coming back reads connecting and probes at once': _scenario(
      probeAnswers: [true],
      probeTakes: _s(0.7),
      [
        const _Network(online: false),
        const _Expect(_waiting),
        const _Network(online: true),
        const _Expect(_connecting, probes: 1),
        _Elapse(_s(0.7)),
        const _Expect(_online, probes: 1),
      ],
    ),
    'the network going stops the probes; back, they start over at once':
        _scenario([
          const _Request(answered: false),
          _Elapse(_s(3)),
          const _Expect(_connecting, probes: 2),
          const _Network(online: false),
          _Elapse(_s(60)),
          const _Expect(_waiting, probes: 2),
          const _Network(online: true),
          const _Expect(_connecting, probes: 3),
          _Elapse(_s(1)),
          const _Expect(_connecting, probes: 4),
        ]),
    'a probe running when the network went is not heard': _scenario(
      probeAnswers: [true],
      probeTakes: _s(2),
      [
        const _Request(answered: false),
        _Elapse(_s(1.5)),
        const _Network(online: false),
        _Elapse(_s(2)),
        const _Expect(_waiting, probes: 1),
      ],
    ),
    'the network going and back while a probe runs: that probe is not '
        'heard, and a new one runs on the network back': _scenario(
      probeAnswers: [false, true],
      probeTakes: _s(2),
      [
        const _Request(answered: false),
        _Elapse(_s(1.5)),
        const _Network(online: false),
        const _Network(online: true),
        const _Expect(_connecting, probes: 1),
        _Elapse(_s(1.5)),
        const _Expect(_connecting, probes: 2),
        _Elapse(_s(2)),
        const _Expect(_online, probes: 2),
      ],
    ),
    'starting down with a network probes at once': _scenario(
      reachable: false,
      probeAnswers: [true],
      [const _Expect(_online, probes: 1)],
    ),
    'starting down without a network waits for it': _scenario(
      reachable: false,
      network: false,
      [_Elapse(_s(60)), const _Expect(_waiting, probes: 0)],
    ),
    'a threshold of two: one unanswered request is not enough, and an '
            'answer in between starts the count over':
        _scenario(policy: const LinkProbePolicy(unansweredToDrop: 2), [
          const _Request(answered: false),
          const _Expect(_online),
          const _Request(answered: true),
          const _Request(answered: false),
          const _Expect(_online),
          const _Request(answered: false),
          const _Expect(_connecting, probes: 0),
        ]),
  };

  group('TransportLink', () {
    for (final MapEntry(key: name, value: scenario) in table.entries) {
      test(name, () {
        fakeAsync((async) {
          final monitor = ConnectionMonitor(network: scenario.network);
          var probes = 0;
          final link = TransportLink(
            monitor,
            reachable: scenario.reachable,
            policy: scenario.policy,
            probe: () async {
              final answer =
                  scenario.probeAnswers[probes.clamp(
                    0,
                    scenario.probeAnswers.length - 1,
                  )];
              probes++;
              if (scenario.probeTakes > Duration.zero) {
                await Future<void>.delayed(scenario.probeTakes);
              }
              return answer;
            },
          );
          async.flushMicrotasks();
          for (final step in scenario.steps) {
            switch (step) {
              case _Network(:final online):
                monitor.networkChanged(online: online);
              case _Request(answered: true):
                link.answered();
              case _Request(answered: false):
                link.unanswered();
              case _Elapse(:final duration):
                async.elapse(duration);
              case _Expect(:final status, probes: final expected):
                async.flushMicrotasks();
                expect(monitor.value, status);
                if (expected != null) expect(probes, expected);
            }
          }
          link.dispose();
          async.flushTimers();
          monitor.dispose();
        });
      });
    }

    test('a probe that throws counts as unanswered', () {
      fakeAsync((async) {
        final monitor = ConnectionMonitor();
        var probes = 0;
        final link = TransportLink(
          monitor,
          reachable: true,
          probe: () async {
            probes++;
            throw StateError('lookup failed');
          },
        )..unanswered();
        async.elapse(_s(3));
        expect(probes, 2);
        expect(monitor.value, ConnectionStatus.connecting);
        link.dispose();
        monitor.dispose();
      });
    });

    test('its value follows the link, heard once per change', () {
      fakeAsync((async) {
        final monitor = ConnectionMonitor();
        final link = TransportLink(
          monitor,
          reachable: true,
          probe: () async => false,
        );
        final seen = <bool>[];
        link.addListener(() => seen.add(link.value));
        link
          ..unanswered()
          ..unanswered()
          ..answered()
          ..answered();
        expect(seen, [false, true]);
        link.dispose();
        monitor.dispose();
      });
    });

    test('disposing it takes the link out of the status and leaves no '
        'timer', () {
      fakeAsync((async) {
        final monitor = ConnectionMonitor();
        final link = TransportLink(
          monitor,
          reachable: true,
          probe: () async => false,
        )..unanswered();
        expect(monitor.value, ConnectionStatus.connecting);
        link
          ..dispose()
          ..dispose()
          ..answered();
        expect(monitor.value, ConnectionStatus.online);
        expect(async.pendingTimers, isEmpty);
        monitor.dispose();
      });
    });
  });

  group('LinkProbePolicy', () {
    test('doubles from the first delay up to the longest', () {
      const policy = LinkProbePolicy.standard;
      expect(
        [for (var failed = 0; failed < 7; failed++) policy.probeDelay(failed)],
        [_s(1), _s(2), _s(4), _s(8), _s(16), _s(16), _s(16)],
      );
      expect(policy.probeDelay(1000), _s(16));
    });
  });
}
