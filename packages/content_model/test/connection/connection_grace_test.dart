import 'package:content_model/content_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:listen/listen.dart';
import 'package:test/test.dart';

/// One row of the grace table: the raw status set at each time (in ms from
/// the follow's start), and the shown status expected at each time.
typedef _Row = ({
  String name,
  ConnectionGrace grace,
  ConnectionStatus start,
  Map<int, ConnectionStatus> raw,
  Map<int, ConnectionStatus> shown,
});

const _waiting = ConnectionStatus.waitingForNetwork;
const _connecting = ConnectionStatus.connecting;
const _updating = ConnectionStatus.updating;
const _online = ConnectionStatus.online;

// State × trigger × platform. Mobile: a status other than online shows
// 0.3 s after it began. Desktop: 1 s after, never in the first 3 s, and
// updating is never shown. Web: 0.4 s after, never in the first 2 s.
// Everywhere: back to online, and from one status other than online to
// another, at once.
final List<_Row> _table = [
  (
    name: 'mobile: online to waiting shows after 0.3 s',
    grace: ConnectionGrace.mobile,
    start: _online,
    raw: {0: _waiting},
    shown: {0: _online, 299: _online, 300: _waiting},
  ),
  (
    name: 'mobile: a blip shorter than the grace never shows',
    grace: ConnectionGrace.mobile,
    start: _online,
    raw: {0: _connecting, 200: _online},
    shown: {299: _online, 1000: _online},
  ),
  (
    name: 'mobile: the grace starts again after a blip',
    grace: ConnectionGrace.mobile,
    start: _online,
    raw: {0: _connecting, 100: _online, 200: _connecting},
    shown: {300: _online, 499: _online, 500: _connecting},
  ),
  (
    name: 'mobile: the grace shows the status at its end',
    grace: ConnectionGrace.mobile,
    start: _online,
    raw: {0: _connecting, 100: _waiting},
    shown: {300: _waiting},
  ),
  (
    name: 'mobile: from one shown status to another, and to online, at once',
    grace: ConnectionGrace.mobile,
    start: _online,
    raw: {0: _waiting, 1000: _connecting, 2000: _updating, 3000: _online},
    shown: {300: _waiting, 1000: _connecting, 2000: _updating, 3000: _online},
  ),
  (
    name: 'mobile: updating shows after the grace',
    grace: ConnectionGrace.mobile,
    start: _online,
    raw: {0: _updating},
    shown: {299: _online, 300: _updating},
  ),
  (
    name: 'mobile: offline at the start shows after the grace',
    grace: ConnectionGrace.mobile,
    start: _waiting,
    raw: {},
    shown: {0: _online, 300: _waiting},
  ),
  (
    name: 'desktop: nothing shows in the first 3 s',
    grace: ConnectionGrace.desktop,
    start: _connecting,
    raw: {},
    shown: {2999: _online, 3000: _connecting},
  ),
  (
    name: 'desktop: a status due in the first 3 s shows at 3 s',
    grace: ConnectionGrace.desktop,
    start: _online,
    raw: {500: _connecting},
    shown: {1500: _online, 2999: _online, 3000: _connecting},
  ),
  (
    name: 'desktop: later, connecting shows after 1 s',
    grace: ConnectionGrace.desktop,
    start: _online,
    raw: {5000: _connecting, 7000: _online},
    shown: {5999: _online, 6000: _connecting, 7000: _online},
  ),
  (
    name: 'desktop: updating never shows',
    grace: ConnectionGrace.desktop,
    start: _online,
    raw: {5000: _updating},
    shown: {9000: _online},
  ),
  (
    name: 'desktop: shown connecting to updating reads online at once',
    grace: ConnectionGrace.desktop,
    start: _online,
    raw: {5000: _connecting, 7000: _updating},
    shown: {6000: _connecting, 7000: _online},
  ),
  (
    name: 'web: nothing shows in the first 2 s',
    grace: ConnectionGrace.web,
    start: _waiting,
    raw: {},
    shown: {1999: _online, 2000: _waiting},
  ),
  (
    name: 'web: later, a status shows after 0.4 s and hides at once',
    grace: ConnectionGrace.web,
    start: _online,
    raw: {3000: _connecting, 4000: _online},
    shown: {3399: _online, 3400: _connecting, 4000: _online},
  ),
  (
    name: 'web: updating shows',
    grace: ConnectionGrace.web,
    start: _online,
    raw: {3000: _updating},
    shown: {3400: _updating},
  ),
];

void main() {
  group('ShownConnectionStatus table', () {
    for (final row in _table) {
      test(row.name, () {
        fakeAsync((async) {
          final raw = ValueNotifier<ConnectionStatus>(row.start);
          final shown = ShownConnectionStatus(raw, grace: row.grace);
          final times = {...row.raw.keys, ...row.shown.keys}.toList()..sort();
          var now = 0;
          for (final time in times) {
            async.elapse(Duration(milliseconds: time - now));
            now = time;
            if (row.raw[time] case final status?) raw.value = status;
            if (row.shown[time] case final expected?) {
              expect(shown.value, expected, reason: 'at $time ms');
            }
          }
          shown.dispose();
          raw.dispose();
        });
      });
    }
  });

  group('ShownConnectionStatus', () {
    test('notifies once per shown change', () {
      fakeAsync((async) {
        final raw = ValueNotifier<ConnectionStatus>(_online);
        final shown = ShownConnectionStatus(raw, grace: ConnectionGrace.mobile);
        final seen = <ConnectionStatus>[];
        shown.addListener(() => seen.add(shown.value));
        raw.value = _connecting;
        raw.value = _waiting;
        async.elapse(const Duration(seconds: 1));
        raw.value = _online;
        expect(seen, [_waiting, _online]);
        shown.dispose();
        raw.dispose();
      });
    });

    test('after dispose it stops following and its timers end', () {
      fakeAsync((async) {
        final raw = ValueNotifier<ConnectionStatus>(_online);
        final shown = ShownConnectionStatus(
          raw,
          grace: ConnectionGrace.desktop,
        );
        final seen = <ConnectionStatus>[];
        shown.addListener(() => seen.add(shown.value));
        raw.value = _connecting;
        shown.dispose();
        expect(async.pendingTimers, isEmpty);
        raw.value = _waiting;
        async.elapse(const Duration(seconds: 5));
        expect(seen, isEmpty);
        raw.dispose();
      });
    });
  });
}
