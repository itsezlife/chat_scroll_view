import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart';
import 'package:flutter_test/flutter_test.dart';

/// The mark by the time of the user's own message, for every kind of chat
/// and every state of the message. The message's kind (text, media,
/// sticker, GIF, emoji) is not an input: every kind shows the same mark.
void main() {
  const clock = DeliveryMark.clock;
  const one = DeliveryMark.sent;
  const two = DeliveryMark.read;
  const failed = DeliveryMark.failed;
  const none = DeliveryMark.none;

  const sending = [
    OutgoingStatus.preparing(),
    OutgoingStatus.uploading(),
    OutgoingStatus.publishing(),
  ];
  const sent = OutgoingStatus.sent();
  const notSent = OutgoingStatus.failed(OutgoingFailure.network());

  // chat: (sending, sent and not read, sent and read, failed)
  const table = {
    DeliveryChat.peer: (clock, one, two, failed),
    DeliveryChat.group: (clock, one, two, failed),
    DeliveryChat.self: (clock, two, two, failed),
    DeliveryChat.bot: (clock, two, two, failed),
    DeliveryChat.channel: (clock, none, none, failed),
  };

  for (final MapEntry(key: chat, value: row) in table.entries) {
    group('in a ${chat.name} chat', () {
      for (final status in sending) {
        test('${status.name} shows ${row.$1.name}', () {
          expect(DeliveryMark.of(status, chat: chat, isRead: false), row.$1);
          expect(DeliveryMark.of(status, chat: chat, isRead: true), row.$1);
        });
      }
      test('sent and not read shows ${row.$2.name}', () {
        expect(DeliveryMark.of(sent, chat: chat, isRead: false), row.$2);
      });
      test('sent and read shows ${row.$3.name}', () {
        expect(DeliveryMark.of(sent, chat: chat, isRead: true), row.$3);
      });
      test('failed shows ${row.$4.name}', () {
        expect(DeliveryMark.of(notSent, chat: chat, isRead: false), row.$4);
      });
      test('sent with an edit pending shows the clock, read or not', () {
        for (final isRead in [false, true]) {
          expect(
            DeliveryMark.of(
              sent,
              chat: chat,
              isRead: isRead,
              editPending: true,
            ),
            clock,
          );
        }
      });
      test('cancelled shows nothing', () {
        expect(
          DeliveryMark.of(
            const OutgoingStatus.cancelled(),
            chat: chat,
            isRead: false,
          ),
          none,
        );
      });
    });
  }

  test('a denied message shows failed as any other failure', () {
    expect(
      DeliveryMark.of(
        const OutgoingStatus.failed(
          OutgoingFailure.denied(CapabilityAction.sendText),
        ),
        chat: DeliveryChat.peer,
        isRead: false,
      ),
      failed,
    );
  });
}
