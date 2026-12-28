import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/upload_transport.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:mpx_transfer/testing.dart';

void main() {
  UploadTransportContract.run(
    r'UploadTransport$Fake',
    transport: () =>
        UploadTransport$Fake(ChatServerRequests(), latency: Duration.zero),
  );

  const info = UploadInfo(size: 10, partSize: 10, partCount: 1);

  test('each call takes the latency', () {
    fakeAsync((async) {
      final transport = UploadTransport$Fake(
        ChatServerRequests(),
        latency: const Duration(milliseconds: 300),
      );
      UploadSession? session;
      transport.open(info).then((s) => session = s);

      async.elapse(const Duration(milliseconds: 299));
      expect(session, isNull);
      async.elapse(const Duration(milliseconds: 1));
      expect(session, isNotNull);
    });
  });

  test('with the server not reached every call fails as a transient network '
      'failure until it is back', () async {
    var cut = true;
    final transport = UploadTransport$Fake(
      ChatServerRequests()..isCut = () => cut,
      latency: Duration.zero,
    );

    await expectLater(
      transport.open(info),
      throwsA(
        isA<UploadTransportException>()
            .having((e) => e.transient, 'transient', isTrue)
            .having((e) => e.kind, 'kind', TransferFailureKind.network),
      ),
    );
    cut = false;
    expect(await transport.open(info), isA<UploadSession>());
  });

  test('an upload the server refuses fails for good, by its code', () async {
    final requests = ChatServerRequests()
      ..refusals[ChatServerRequest.upload] = 'too_large';

    await expectLater(
      UploadTransport$Fake(requests).open(info),
      throwsA(
        isA<UploadTransportException>()
            .having((e) => e.code, 'code', 'too_large')
            .having((e) => e.transient, 'transient', isFalse),
      ),
    );
  });

  test('failNext fails that many calls, for good', () async {
    final transport = UploadTransport$Fake(
      ChatServerRequests(),
      latency: Duration.zero,
    )..failNext = 1;

    await expectLater(
      transport.open(info),
      throwsA(
        isA<UploadTransportException>().having(
          (e) => e.transient,
          'transient',
          isFalse,
        ),
      ),
    );
    expect(await transport.open(info), isA<UploadSession>());
  });
}
