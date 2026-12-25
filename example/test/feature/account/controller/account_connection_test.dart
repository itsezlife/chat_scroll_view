import 'package:chat_scroll_view_example/src/feature/account/controller/account_connection.dart';
import 'package:content_model/content_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart' show NetworkClass;

void main() {
  test('the network cut, then back: waiting, connecting, updating, online', () {
    fakeAsync((async) {
      final network = ValueNotifier(NetworkClass.unmetered);
      final cut = ValueNotifier(false);
      final connection = AccountConnection(
        network: network,
        cut: cut,
        grace: ConnectionGrace.mobile,
      );
      final raw = <ConnectionStatus>[];
      connection.monitor.addListener(() => raw.add(connection.monitor.value));
      expect(connection.shown.value, ConnectionStatus.online);

      cut.value = true;
      async.elapse(const Duration(milliseconds: 299));
      expect(connection.shown.value, ConnectionStatus.online);
      async.elapse(const Duration(milliseconds: 1));
      expect(connection.shown.value, ConnectionStatus.waitingForNetwork);

      cut.value = false;
      expect(connection.shown.value, ConnectionStatus.connecting);
      async.elapse(connection.handshake);
      expect(connection.shown.value, ConnectionStatus.updating);
      async.elapse(connection.catchUp);
      expect(connection.shown.value, ConnectionStatus.online);
      expect(raw, [
        ConnectionStatus.waitingForNetwork,
        ConnectionStatus.connecting,
        ConnectionStatus.updating,
        ConnectionStatus.online,
      ]);

      connection.dispose();
      expect(async.pendingTimers, isEmpty);
      cut.dispose();
      network.dispose();
    });
  });

  test('a real catch-up runs at launch online and at each reconnect, begun '
      'before the link is up, and holds Updating until it ends', () {
    fakeAsync((async) {
      final network = ValueNotifier(NetworkClass.unmetered);
      final cut = ValueNotifier(false);
      final connection = AccountConnection(
        network: network,
        cut: cut,
        grace: ConnectionGrace.mobile,
      );
      final raw = <ConnectionStatus>[];
      connection.monitor.addListener(() => raw.add(connection.monitor.value));
      var runs = 0;
      var fail = false;
      connection.addCatchUp(() async {
        runs++;
        await Future<void>.delayed(const Duration(seconds: 3));
        if (fail) throw StateError('server error');
      });

      expect(runs, 1, reason: 'the app started online');
      expect(connection.monitor.value, ConnectionStatus.updating);
      async.elapse(const Duration(seconds: 3));
      expect(connection.monitor.value, ConnectionStatus.online);

      raw.clear();
      fail = true;
      cut.value = true;
      cut.value = false;
      async.elapse(connection.handshake);
      expect(runs, 2);
      async.elapse(connection.catchUp);
      expect(
        connection.monitor.value,
        ConnectionStatus.updating,
        reason: 'the acted catch-up ended; the real one has not',
      );
      async.elapse(const Duration(seconds: 3));
      expect(connection.monitor.value, ConnectionStatus.online);
      expect(raw, [
        ConnectionStatus.waitingForNetwork,
        ConnectionStatus.connecting,
        ConnectionStatus.updating,
        ConnectionStatus.online,
      ]);

      connection.dispose();
      cut.dispose();
      network.dispose();
    });
  });

  test('the device losing its network mid-reconnect stops the reconnect', () {
    fakeAsync((async) {
      final network = ValueNotifier(NetworkClass.none);
      final connection = AccountConnection(
        network: network,
        grace: ConnectionGrace.mobile,
      );
      expect(connection.monitor.value, ConnectionStatus.waitingForNetwork);
      network.value = NetworkClass.metered;
      expect(connection.monitor.value, ConnectionStatus.connecting);
      network.value = NetworkClass.none;
      async.elapse(const Duration(seconds: 5));
      expect(connection.monitor.value, ConnectionStatus.waitingForNetwork);
      connection.dispose();
      network.dispose();
    });
  });

  test('a silent server: the device keeps its network, the status reads '
      'connecting, and a probe finds the server once it answers again', () {
    fakeAsync((async) {
      final network = ValueNotifier(NetworkClass.metered);
      final silent = ValueNotifier(false);
      final connection = AccountConnection(
        network: network,
        serverSilent: silent,
        grace: ConnectionGrace.mobile,
      );
      final raw = <ConnectionStatus>[];
      connection.monitor.addListener(() => raw.add(connection.monitor.value));
      final reachable = <bool>[];
      connection.serverReachable.addListener(
        () => reachable.add(connection.serverReachable.value),
      );

      silent.value = true;
      expect(connection.monitor.value, ConnectionStatus.connecting);
      async.elapse(const Duration(milliseconds: 300));
      expect(connection.shown.value, ConnectionStatus.connecting);
      // Probes at 1 s and 3 s (each a handshake long) find nothing.
      async.elapse(const Duration(seconds: 5));
      expect(connection.shown.value, ConnectionStatus.connecting);

      silent.value = false;
      expect(
        connection.monitor.value,
        ConnectionStatus.connecting,
        reason: 'nothing tells the app; the next probe finds out',
      );
      // The third probe: 4 s after the second ended.
      async.elapse(const Duration(seconds: 4));
      expect(connection.monitor.value, isNot(ConnectionStatus.connecting));
      async.elapse(connection.catchUp);
      expect(connection.monitor.value, ConnectionStatus.online);
      expect(raw, [
        ConnectionStatus.connecting,
        ConnectionStatus.updating,
        ConnectionStatus.online,
      ]);
      expect(raw, isNot(contains(ConnectionStatus.waitingForNetwork)));
      expect(reachable, [false, true]);

      connection.dispose();
      expect(async.pendingTimers, isEmpty);
      silent.dispose();
      network.dispose();
    });
  });

  test('silenced while the network is down, it waits for the network, then '
      'stays connecting until the server answers', () {
    fakeAsync((async) {
      final network = ValueNotifier(NetworkClass.none);
      final silent = ValueNotifier(true);
      final connection = AccountConnection(
        network: network,
        serverSilent: silent,
        grace: ConnectionGrace.mobile,
      );
      expect(connection.monitor.value, ConnectionStatus.waitingForNetwork);
      network.value = NetworkClass.unmetered;
      async.elapse(const Duration(seconds: 10));
      expect(connection.monitor.value, ConnectionStatus.connecting);
      silent.value = false;
      async.elapse(const Duration(seconds: 20));
      expect(connection.monitor.value, ConnectionStatus.online);
      connection.dispose();
      silent.dispose();
      network.dispose();
    });
  });

  test('a followed link holds the status at connecting while down', () {
    final network = ValueNotifier(NetworkClass.unmetered);
    final connection = AccountConnection(
      network: network,
      grace: ConnectionGrace.mobile,
    );
    final live = ValueNotifier(false);
    final close = connection.followLink(live);
    expect(connection.monitor.value, ConnectionStatus.connecting);
    live.value = true;
    expect(connection.monitor.value, ConnectionStatus.online);
    live.value = false;
    close();
    expect(connection.monitor.value, ConnectionStatus.online);
    live.dispose();
    connection.dispose();
    network.dispose();
  });
}
