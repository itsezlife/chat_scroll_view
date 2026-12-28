/// The in-process server's link: what it acts of a real connection.
///
/// **Seam:** `ChatServerLink` over a `ConnectionMonitor`, whose status is
/// what a header reads.
library;

import 'package:chat_scroll_view_example/src/backend/fake/chat_server_link.dart';
import 'package:content_model/content_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The link on a monitor of its own, and each status it read.
  void run(
    void Function(
      FakeAsync async,
      ConnectionMonitor monitor,
      ChatServerLink link,
      List<ConnectionStatus> statuses,
    )
    body, {
    bool network = true,
    bool actsCatchUp = true,
  }) => fakeAsync((async) {
    final monitor = ConnectionMonitor(network: network);
    final link = ChatServerLink(monitor, actsCatchUp: actsCatchUp);
    final statuses = <ConnectionStatus>[];
    monitor.addListener(() => statuses.add(monitor.value));
    body(async, monitor, link, statuses);
    link.dispose();
    expect(async.pendingTimers, isEmpty);
    monitor.dispose();
  });

  test('up at launch with the network; the network gone and back reads '
      'waiting, connecting for the handshake, updating, online', () {
    run((async, monitor, link, statuses) {
      expect(monitor.value, ConnectionStatus.online);
      monitor.networkChanged(online: false);
      monitor.networkChanged(online: true);
      expect(monitor.value, ConnectionStatus.connecting);
      async.elapse(const Duration(milliseconds: 699));
      expect(monitor.value, ConnectionStatus.connecting);
      async.elapse(const Duration(milliseconds: 1));
      expect(monitor.value, ConnectionStatus.updating);
      async.elapse(const Duration(milliseconds: 900));
      expect(statuses, [
        ConnectionStatus.waitingForNetwork,
        ConnectionStatus.connecting,
        ConnectionStatus.updating,
        ConnectionStatus.online,
      ]);
    });
  });

  test('with a log that catches up itself a reconnect acts no catch-up', () {
    run(actsCatchUp: false, (async, monitor, link, statuses) {
      monitor.networkChanged(online: false);
      monitor.networkChanged(online: true);
      async.elapse(const Duration(milliseconds: 700));
      expect(statuses, [
        ConnectionStatus.waitingForNetwork,
        ConnectionStatus.connecting,
        ConnectionStatus.online,
      ]);
    });
  });

  test('the network gone again before the handshake ends stops the '
      'reconnect', () {
    run(network: false, (async, monitor, link, statuses) {
      expect(monitor.value, ConnectionStatus.waitingForNetwork);
      monitor.networkChanged(online: true);
      expect(monitor.value, ConnectionStatus.connecting);
      monitor.networkChanged(online: false);
      async.elapse(const Duration(seconds: 5));
      expect(monitor.value, ConnectionStatus.waitingForNetwork);
      expect(link.reachable.value, isFalse);
    });
  });

  test('silent: the device keeps its network, the status reads connecting, '
      'and a probe finds the server once it answers again', () {
    run((async, monitor, link, statuses) {
      final reachable = <bool>[];
      link.reachable.addListener(() => reachable.add(link.reachable.value));

      link.silent.value = true;
      expect(monitor.value, ConnectionStatus.connecting);
      // Probes at 1 s and 3 s (each a handshake long) find nothing.
      async.elapse(const Duration(milliseconds: 5300));
      expect(monitor.value, ConnectionStatus.connecting);

      link.silent.value = false;
      expect(
        monitor.value,
        ConnectionStatus.connecting,
        reason: 'nothing tells the app; the next probe finds out',
      );
      // The third probe: 4 s after the second ended.
      async.elapse(const Duration(seconds: 4));
      expect(monitor.value, isNot(ConnectionStatus.connecting));
      async.elapse(const Duration(milliseconds: 900));
      expect(statuses, [
        ConnectionStatus.connecting,
        ConnectionStatus.updating,
        ConnectionStatus.online,
      ]);
      expect(reachable, [false, true]);
    });
  });

  test('silenced while the network is down, it waits for the network, then '
      'stays connecting until the server answers', () {
    run(network: false, (async, monitor, link, statuses) {
      link.silent.value = true;
      monitor.networkChanged(online: true);
      async.elapse(const Duration(seconds: 10));
      expect(monitor.value, ConnectionStatus.connecting);
      link.silent.value = false;
      async.elapse(const Duration(seconds: 20));
      expect(monitor.value, ConnectionStatus.online);
    });
  });
}
