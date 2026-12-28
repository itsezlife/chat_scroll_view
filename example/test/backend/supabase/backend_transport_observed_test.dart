/// The backend's link on the connection status follows its calls' own
/// answers: a device that reports a network the server cannot be reached
/// over reads connecting, and the probe finds the server again.
///
/// **Seam:** `BackendTransport$Observed` over the in-memory
/// `BackendServer$Fake` (and a transport that answers busy), feeding a
/// `TransportLink` on a `ConnectionMonitor`; probes on fake time.
library;

import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport_observed.dart';
import 'package:content_model/content_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/backend_server_fake.dart';
import '../../support/backend_transport_fake.dart';

void main() {
  late BackendServer$Fake server;
  late ConnectionMonitor monitor;
  late TransportLink link;
  late BackendTransport$Observed transport;

  // Runs [body] on fake time over a server answering and a link up.
  void run(void Function(FakeAsync async) body) => fakeAsync((async) {
    server = BackendServer$Fake();
    monitor = ConnectionMonitor();
    link = TransportLink(monitor, reachable: true, probe: server.probe);
    transport = BackendTransport$Observed(server, link: link);
    body(async);
    link.dispose();
    monitor.dispose();
  });

  // Calls `get_state`, swallowing what it throws: only the link matters.
  void call(FakeAsync async) {
    transport.invoke('get_state', const {}).ignore();
    async.flushMicrotasks();
  }

  test('a call nothing came back for reads connecting while the device '
      'keeps its network; the probe finds the server again', () {
    run((async) {
      server.reachable = false;
      call(async);
      expect(monitor.value, ConnectionStatus.connecting);
      async.elapse(const Duration(seconds: 3));
      expect(server.probes, 2, reason: 'at 1 s, then 2 s after');
      expect(monitor.value, ConnectionStatus.connecting);

      server.reachable = true;
      async.elapse(const Duration(seconds: 4));
      expect(monitor.value, ConnectionStatus.online);
      expect(server.probes, 3);
    });
  });

  test('an answer of any kind is the server reached: a refusal keeps it '
      'online, and a call answered brings it back before a probe', () {
    run((async) {
      server.refuse['get_state'] = 'forbidden';
      call(async);
      expect(monitor.value, ConnectionStatus.online);

      server.reachable = false;
      call(async);
      expect(monitor.value, ConnectionStatus.connecting);
      server
        ..reachable = true
        ..refuse.clear();
      call(async);
      expect(monitor.value, ConnectionStatus.online);
      expect(server.probes, 0);
    });
  });

  test('a file is a call like the others: one nothing came back for reads '
      'connecting, one that is not there is the server reached', () {
    run((async) {
      void read() {
        transport.download('library', 'a.webp', end: 4).ignore();
        async.flushMicrotasks();
      }

      server.reachable = false;
      read();
      expect(monitor.value, ConnectionStatus.connecting);

      server
        ..reachable = true
        ..refuse['download'] = 'not_found';
      read();
      expect(monitor.value, ConnectionStatus.online);
      expect(server.probes, 0);
    });
  });

  test('a busy server (a 5xx, a transient slug) is reached: online', () {
    fakeAsync((async) {
      final monitor = ConnectionMonitor();
      final link = TransportLink(
        monitor,
        reachable: true,
        probe: () async => true,
      );
      final busy = BackendTransport$Observed(
        BackendTransport$Fake(
          invoke: (_, _) => throw const BackendFailure.busy('HTTP 503'),
        ),
        link: link,
      );
      busy.invoke('get_state', const {}).ignore();
      async.flushMicrotasks();
      expect(monitor.value, ConnectionStatus.online);
      link.dispose();
      monitor.dispose();
    });
  });
}
