import 'package:chat_scroll_view_example/src/feature/account/controller/account_connection.dart';
import 'package:content_model/content_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart' show NetworkClass;

void main() {
  test('the network alone decides while no server has a link: a loss shows '
      'after its grace, a return at once', () {
    fakeAsync((async) {
      final network = ValueNotifier(NetworkClass.unmetered);
      final connection = AccountConnection(
        network: network,
        grace: ConnectionGrace.mobile,
      );
      expect(connection.shown.value, ConnectionStatus.online);

      network.value = NetworkClass.none;
      expect(connection.monitor.value, ConnectionStatus.waitingForNetwork);
      async.elapse(const Duration(milliseconds: 299));
      expect(connection.shown.value, ConnectionStatus.online);
      async.elapse(const Duration(milliseconds: 1));
      expect(connection.shown.value, ConnectionStatus.waitingForNetwork);

      network.value = NetworkClass.metered;
      expect(connection.shown.value, ConnectionStatus.online);

      connection.dispose();
      expect(async.pendingTimers, isEmpty);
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
