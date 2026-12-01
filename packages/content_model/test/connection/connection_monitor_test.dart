import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  group('ConnectionStatus.of', () {
    // Every input combination: the network first, then the links, then a
    // catch-up running.
    const table =
        <({bool network, bool reachable, bool catchingUp}), ConnectionStatus>{
          (network: false, reachable: false, catchingUp: false):
              ConnectionStatus.waitingForNetwork,
          (network: false, reachable: false, catchingUp: true):
              ConnectionStatus.waitingForNetwork,
          (network: false, reachable: true, catchingUp: false):
              ConnectionStatus.waitingForNetwork,
          (network: false, reachable: true, catchingUp: true):
              ConnectionStatus.waitingForNetwork,
          (network: true, reachable: false, catchingUp: false):
              ConnectionStatus.connecting,
          (network: true, reachable: false, catchingUp: true):
              ConnectionStatus.connecting,
          (network: true, reachable: true, catchingUp: true):
              ConnectionStatus.updating,
          (network: true, reachable: true, catchingUp: false):
              ConnectionStatus.online,
        };
    for (final MapEntry(key: inputs, value: expected) in table.entries) {
      test('$inputs is ${expected.name}', () {
        expect(
          ConnectionStatus.of(
            network: inputs.network,
            reachable: inputs.reachable,
            catchingUp: inputs.catchingUp,
          ),
          expected,
        );
      });
    }

    test('only online is online', () {
      expect(ConnectionStatus.values.where((status) => status.isOnline), [
        ConnectionStatus.online,
      ]);
    });
  });

  group('ConnectionMonitor', () {
    late ConnectionMonitor monitor;
    late List<ConnectionStatus> seen;

    setUp(() {
      monitor = ConnectionMonitor();
      seen = [];
      monitor.addListener(() => seen.add(monitor.value));
    });

    tearDown(() => monitor.dispose());

    test('with the network and no link it is online', () {
      expect(monitor.value, ConnectionStatus.online);
    });

    test('starts from the network it is given', () {
      final offline = ConnectionMonitor(network: false);
      addTearDown(offline.dispose);
      expect(offline.value, ConnectionStatus.waitingForNetwork);
    });

    test('the network going and coming back', () {
      monitor.networkChanged(online: false);
      monitor.networkChanged(online: false);
      monitor.networkChanged(online: true);
      expect(seen, [
        ConnectionStatus.waitingForNetwork,
        ConnectionStatus.online,
      ]);
    });

    test('a link connects until it reports reachable', () {
      final link = monitor.openLink();
      expect(monitor.value, ConnectionStatus.connecting);
      link.reachable = true;
      expect(monitor.value, ConnectionStatus.online);
      link.reachable = false;
      expect(seen, [
        ConnectionStatus.connecting,
        ConnectionStatus.online,
        ConnectionStatus.connecting,
      ]);
    });

    test('every open link must be reachable', () {
      final first = monitor.openLink(reachable: true);
      final second = monitor.openLink();
      expect(monitor.value, ConnectionStatus.connecting);
      second.reachable = true;
      expect(monitor.value, ConnectionStatus.online);
      first.reachable = false;
      expect(monitor.value, ConnectionStatus.connecting);
      first.close();
      expect(monitor.value, ConnectionStatus.online);
    });

    test('a closed link reports nothing more', () {
      final link = monitor.openLink()..close();
      link.reachable = false;
      link.close();
      expect(monitor.value, ConnectionStatus.online);
      expect(seen, [ConnectionStatus.connecting, ConnectionStatus.online]);
    });

    test('a catch-up reads as updating until every one ends', () {
      final first = monitor.beginCatchUp();
      final second = monitor.beginCatchUp();
      expect(monitor.value, ConnectionStatus.updating);
      first
        ..end()
        ..end();
      expect(monitor.value, ConnectionStatus.updating);
      second.end();
      expect(monitor.value, ConnectionStatus.online);
      expect(seen, [ConnectionStatus.updating, ConnectionStatus.online]);
    });

    test('the network outranks a catch-up and a link', () {
      final link = monitor.openLink(reachable: true);
      monitor.beginCatchUp();
      monitor.networkChanged(online: false);
      expect(monitor.value, ConnectionStatus.waitingForNetwork);
      link.reachable = false;
      expect(monitor.value, ConnectionStatus.waitingForNetwork);
      monitor.networkChanged(online: true);
      expect(monitor.value, ConnectionStatus.connecting);
      link.reachable = true;
      expect(monitor.value, ConnectionStatus.updating);
    });

    test('after dispose it is silent and its commands do nothing', () {
      final link = monitor.openLink(reachable: true);
      final catchUp = monitor.beginCatchUp();
      seen.clear();
      monitor.dispose();
      monitor.networkChanged(online: false);
      link.reachable = false;
      catchUp.end();
      monitor.beginCatchUp().end();
      monitor.openLink().close();
      monitor.dispose();
      expect(seen, isEmpty);
    });
  });
}
