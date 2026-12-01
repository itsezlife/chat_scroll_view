import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_connection.dart';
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
      final connection = DemoConnection(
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
      final connection = DemoConnection(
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
      final connection = DemoConnection(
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

  test('a followed link holds the status at connecting while down', () {
    final network = ValueNotifier(NetworkClass.unmetered);
    final connection = DemoConnection(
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
