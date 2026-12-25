import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/backend/fake/account_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:mpx_transfer/testing.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

/// The order a chat's messages go out in while a media message is still
/// uploading, over the real transfer engine: a message with nothing to
/// upload is sent at once, and the media message is sent when its upload
/// is done, numbered after it by the server, its row staying where it was.
void main() {
  const chat = ChatId('c1');
  const history = 5;

  late Directory directory;
  late FakeUploadTransport transport;
  late Transfers transfers;
  late ChatServer$Fake server;
  late AppOutbox demo;

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('send_order_');
    // The photo's upload stays open until the test lets it finish.
    transport = FakeUploadTransport(holdFinishes: true);
    transfers = await Transfers.open(
      cache: const TransferBytesCache(keyOf: MpxStack.cacheKeyOf),
      directory: '${directory.path}/transfers',
      lifecycle: ManualPlaybackLifecycleSource(
        initial: AppLifecycleState.resumed,
      ),
      transports: [transport],
      online: true,
    );
    server = ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero);
    demo = TestOutbox.over(
      OutboxTransfers.of(transfers),
      server: server,
      latency: AccountMessages$Fake.defaultLatency,
    );
  });

  tearDown(() async {
    await demo.dispose();
    await transfers.dispose();
    directory.deleteSync(recursive: true);
  });

  OutgoingStatus statusOf(OutgoingMessage message) =>
      demo.outbox.byClientMessageId(chat, message.clientMessageId)!.status;

  Future<void> until(bool Function() done, String what) async {
    for (var i = 0; i < 300; i++) {
      if (done()) return;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('$what did not happen');
  }

  OutgoingMessage sendPhoto(OutboxChat bound) {
    final file = File('${directory.path}/photo.jpg')
      ..writeAsStringSync('0123456789ab');
    return bound
        .sendPlanned(
          [PlannedSend.single(AttachItems.photo('p'), form: SendForm.media)],
          bodies: [''],
          prepared: {
            const AttachItemId('p'): PreparedMedia(
              kind: PreparedKind.photo,
              path: file.path,
              isOriginal: false,
              byteSize: 12,
            ),
          },
        )
        .single!;
  }

  for (final (kind, body) in [('a text', 'after the photo'), ('emoji', '😀')]) {
    test('$kind sent while a photo uploads goes out at once; the photo '
        'follows when its upload ends, numbered after it, and its row stays '
        'above', () async {
      final bound = demo.chat(chat);
      await bound
          .bind(GeneratedChatDataSource(messageCount: history))
          .restore();

      final photo = sendPhoto(bound);
      await until(() => transport.heldFinishes > 0, 'the photo upload');
      final later = bound.sendText(body)!;

      await until(
        () => statusOf(later) == const OutgoingStatus.sent(),
        'the later send',
      );
      expect(statusOf(photo), const OutgoingStatus.uploading());
      expect(bound.binding.deliveryOf(photo.position), DeliveryMark.clock);
      expect(bound.binding.deliveryOf(later.position), DeliveryMark.sent);
      expect(
        [for (final m in server.history(chat)) m.clientMessageId],
        ['${later.clientMessageId}'],
      );

      transport.answerFinish();
      await until(
        () => statusOf(photo) == const OutgoingStatus.sent(),
        'the photo send',
      );

      // The server numbers the photo after the message that overtook it.
      expect(
        [for (final m in server.history(chat)) m.clientMessageId],
        ['${later.clientMessageId}', '${photo.clientMessageId}'],
      );
      expect(bound.binding.serverIdOf(history), history + 1);
      expect(bound.binding.serverIdOf(history + 1), history);
      // Its row stays where the user sent it: above the later message.
      expect(photo.position, history);
      expect(later.position, history + 1);
      expect(bound.binding.deliveryOf(history), DeliveryMark.sent);
      expect(bound.binding.deliveryOf(history + 1), DeliveryMark.sent);
    });
  }
}
