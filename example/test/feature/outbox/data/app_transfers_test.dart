import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/upload_transport.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/app_transfers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

void main() {
  test('uploads go to the in-process transport unless a dev server is named, '
      'which then comes first over tus', () {
    final transport = UploadTransport$Fake(
      ChatServerRequests(),
      latency: Duration.zero,
    );
    final client = HttpBytesClient();
    addTearDown(client.close);

    expect(AppTransfers.transportsFor(backend: transport), [transport]);

    final [first, second] = AppTransfers.transportsFor(
      backend: transport,
      devServer: Uri.parse('http://192.168.1.5:8090'),
      client: client,
    );
    expect(first, isA<TusUploadTransport>());
    expect(first.id, AppTransfers.devServerTransportId);
    expect(
      (first as TusUploadTransport).endpoint,
      Uri.parse('http://192.168.1.5:8090/tus/'),
    );
    expect(second, same(transport));
  });
}
