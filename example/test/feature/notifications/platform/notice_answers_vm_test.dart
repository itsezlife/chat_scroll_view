import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:chat_scroll_view_example/src/feature/notifications/platform/notice_answers_vm.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/platform/notification_sink_vm.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const chat = CachedChatId('backend.42');
  final payload = const NoticePayload(chat, 17).encode();

  NotificationResponse response({
    NotificationResponseType type =
        NotificationResponseType.selectedNotification,
    String? action,
    String? input,
    String? payload,
    Map<String, dynamic> data = const {},
  }) => NotificationResponse(
    notificationResponseType: type,
    actionId: action,
    input: input,
    payload: payload,
    data: data,
  );

  group('NoticePayload', () {
    test('round-trips, with an action or without', () {
      final plain = NoticePayload.decode(payload)!;
      expect((plain.chat, plain.messageId, plain.action), (chat, 17, null));

      final read = NoticePayload.decode(
        const NoticePayload(chat, 17, action: 'read').encode(),
      )!;
      expect(read.action, 'read');
    });

    test('a payload of another kind reads as none', () {
      expect(NoticePayload.decode(null), isNull);
      expect(NoticePayload.decode(''), isNull);
      expect(NoticePayload.decode('not json'), isNull);
      expect(NoticePayload.decode('{"c": 1}'), isNull);
    });
  });

  group('NoticeAnswers.responseOf', () {
    test('a tap opens the chat at its newest message', () {
      expect(
        NoticeAnswers.responseOf(response(payload: payload)),
        const NoticeResponse.opened(chat, messageId: 17),
      );
    });

    test('Reply sends its words, Mark as read reads', () {
      expect(
        NoticeAnswers.responseOf(
          response(
            type: NotificationResponseType.selectedNotificationAction,
            action: 'reply',
            input: '  on my way ',
            payload: payload,
          ),
        ),
        const NoticeResponse.replied(chat, text: 'on my way', toMessage: 17),
      );
      expect(
        NoticeAnswers.responseOf(
          response(
            type: NotificationResponseType.selectedNotificationAction,
            action: 'read',
            payload: payload,
          ),
        ),
        const NoticeResponse.markedRead(chat, maxId: 17),
      );
    });

    test('an empty reply does nothing', () {
      expect(
        NoticeAnswers.responseOf(
          response(
            type: NotificationResponseType.selectedNotificationAction,
            action: 'reply',
            input: '  ',
            payload: payload,
          ),
        ),
        isNull,
      );
    });

    test('a swipe is the chat dismissed up to its newest message', () {
      expect(
        NoticeAnswers.responseOf(
          response(
            type: NotificationResponseType.notificationDismissed,
            payload: payload,
          ),
        ),
        const NoticeResponse.swiped(chat, upTo: 17),
      );
    });

    test('a Windows action names itself in the payload, its input in the '
        'data', () {
      expect(
        NoticeAnswers.responseOf(
          response(
            type: NotificationResponseType.selectedNotificationAction,
            payload: const NoticePayload(chat, 17, action: 'reply').encode(),
            data: {'reply': 'hi'},
          ),
        ),
        const NoticeResponse.replied(chat, text: 'hi', toMessage: 17),
      );
    });

    test('the summary answers nothing', () {
      expect(NoticeAnswers.responseOf(response()), isNull);
    });
  });

  group('an answer from another isolate or run', () {
    // As the background isolate of an earlier build left it in the file.
    const line =
        '{"type":"selectedNotificationAction","action":"reply",'
        r'"input":"иду\n😀","payload":"{\"c\":\"backend.42\",\"m\":17}"}';

    test('is read as it was given', () async {
      final heard = <NoticeResponse>[];
      final answers = NoticeAnswers()
        ..open()
        ..listen(heard.add);
      addTearDown(answers.dispose);

      IsolateNameServer.lookupPortByName(NoticeAnswers.portName)!
        ..send('nope')
        ..send('[]')
        ..send(line);
      await pumpEventQueue();

      expect(heard, const [
        NoticeResponse.replied(chat, text: 'иду\n😀', toMessage: 17),
      ]);
    });

    test('is written so', () async {
      final port = ReceivePort();
      IsolateNameServer.removePortNameMapping(NoticeAnswers.portName);
      IsolateNameServer.registerPortWithName(
        port.sendPort,
        NoticeAnswers.portName,
      );
      addTearDown(() {
        IsolateNameServer.removePortNameMapping(NoticeAnswers.portName);
        port.close();
      });

      await $noticeResponseInBackground(
        response(
          type: NotificationResponseType.selectedNotificationAction,
          action: 'reply',
          input: 'иду\n😀',
          payload: payload,
        ),
      );

      expect(await port.first, line);
    });
  });

  test('a chat keeps its notification id across runs, below the '
      "summary's", () {
    final id = NotificationSink$VM.idOf(chat);
    expect(NotificationSink$VM.idOf(const CachedChatId('backend.42')), id);
    expect(id, isNot(NotificationSink$VM.idOf(const CachedChatId('ada'))));
    expect(id, lessThan(0x7ffffff0));
  });
}
