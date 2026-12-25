/// The debug panel's network cut: what follows the device's network reads
/// none while it is on, and requests fail.
library;

import 'dart:io';

import 'package:chat_scroll_view_example/src/backend/fake/upload_transport_fake.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/outbox_debug_actions.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/network_cut.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/app_transfers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

void main() {
  late Transfers transfers;
  late ValueNotifier<NetworkClass> device;
  late NetworkCut cut;
  late DemoUploadTransport transport;
  late VoidCallback stop;

  setUp(() async {
    final directory = Directory.systemTemp.createTempSync('cut_transfers_');
    addTearDown(() => directory.deleteSync(recursive: true));
    transport = DemoUploadTransport(latency: Duration.zero);
    transfers = await Transfers.open(
      cache: const TransferBytesCache(keyOf: MpxStack.cacheKeyOf),
      directory: directory.path,
      lifecycle: ManualPlaybackLifecycleSource(
        initial: AppLifecycleState.resumed,
      ),
      transports: [transport],
      online: true,
    );
    device = ValueNotifier(NetworkClass.unmetered);
    cut = NetworkCut();
    stop = AppTransfers.followNetwork(transfers, cut.over(device));
  });

  tearDown(() async {
    stop();
    cut.dispose();
    device.dispose();
    await transfers.dispose();
  });

  test('a cut reads offline whatever the device says, and its end reads the '
      'device again', () {
    cut.value = true;
    expect(transfers.debugSnapshot().online, isFalse);

    device
      ..value = NetworkClass.none
      ..value = NetworkClass.metered;
    expect(transfers.debugSnapshot().online, isFalse, reason: 'still cut');

    cut.value = false;
    expect(transfers.debugSnapshot().online, isTrue);

    device.value = NetworkClass.none;
    expect(transfers.debugSnapshot().online, isFalse);
  });

  test('the cut fails every request through its middleware, as a dropped '
      'connection would', () async {
    final client = HttpBytesClient(middlewares: [cut.middleware]);
    addTearDown(client.close);
    cut.value = true;

    await expectLater(
      client.send(
        HttpBytesRequest(
          http.Request('GET', Uri.parse('http://localhost:1/x')),
        ),
      ),
      throwsA(isA<http.ClientException>()),
    );
  });

  test("the engine hooks cut the in-process transport and the engine's "
      'connectivity, and act out a system interruption', () {
    final hooks = TransferDebugHooks.engine(
      transfers,
      cut: cut,
      transport: transport,
    );

    hooks.cutNetwork(cut: true);
    expect(transport.offline, isTrue);
    expect(hooks.snapshot()?.online, isFalse);

    hooks.cutNetwork(cut: false);
    expect(transport.offline, isFalse);
    expect(hooks.snapshot()?.online, isTrue);

    expect(hooks.simulateSystemInterruption(), 0, reason: 'no jobs');
  });
}
