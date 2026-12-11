/// The backend's link on the connection status follows its calls' own
/// answers: a device that reports a network the server cannot be reached
/// over reads connecting, and the probe finds the server again.
///
/// **Seam:** `ObservedBackendTransport` over the in-memory
/// `FakeBackendServer` (and a transport that answers busy), feeding a
/// `TransportLink` on a `ConnectionMonitor`; probes on fake time.
library;

import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_transport.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/observed_backend_transport.dart';
import 'package:content_model/content_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_backend_server.dart';

void main() {
  late FakeBackendServer server;
  late ConnectionMonitor monitor;
  late TransportLink link;
  late ObservedBackendTransport transport;

  // Runs [body] on fake time over a server answering and a link up.
  void run(void Function(FakeAsync async) body) => fakeAsync((async) {
    server = FakeBackendServer();
    monitor = ConnectionMonitor();
    link = TransportLink(monitor, reachable: true, probe: server.probe);
    transport = ObservedBackendTransport(server, link: link);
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

  test('a busy server (a 5xx, a transient slug) is reached: online', () {
    fakeAsync((async) {
      final monitor = ConnectionMonitor();
      final link = TransportLink(
        monitor,
        reachable: true,
        probe: () async => true,
      );
      final busy = ObservedBackendTransport(_Busy(), link: link);
      busy.invoke('get_state', const {}).ignore();
      async.flushMicrotasks();
      expect(monitor.value, ConnectionStatus.online);
      link.dispose();
      monitor.dispose();
    });
  });
}

/// A server that answers every call it is busy.
final class _Busy implements BackendTransport {
  @override
  bool get signedIn => true;

  @override
  Future<void> signInAnonymously() async {}

  @override
  Future<bool> probe() async => true;

  @override
  Future<Map<String, dynamic>> invoke(
    String function,
    Map<String, Object?> body,
  ) async => throw const BackendUnreachable.answered('HTTP 503');

  @override
  Future<Object?> rpc(String function, Map<String, Object?> params) async =>
      throw const BackendUnreachable.answered('HTTP 503');

  @override
  void Function() followInserts({
    required String table,
    required String column,
    required Object value,
    required void Function(Map<String, dynamic> row) onInsert,
    required void Function({required bool up}) onLink,
  }) => () {};

  @override
  void Function() followBroadcast({
    required String topic,
    required void Function(String event, Map<String, dynamic> payload)
    onEvent,
    required void Function({required bool up}) onLink,
  }) => () {};
}
