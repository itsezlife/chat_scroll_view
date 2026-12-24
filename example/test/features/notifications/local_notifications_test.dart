import 'package:chat_scroll_view_example/src/app/demo_chrome_strings.dart';
import 'package:chat_scroll_view_example/src/features/notifications/environment_specific/platform_notifications_vm.dart';
import 'package:chat_ui/chat_ui.dart' show NotificationStringsWords;
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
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

  group('LocalNotifications.responseOf', () {
    test('a tap opens the chat at its newest message', () {
      expect(
        LocalNotifications.responseOf(response(payload: payload)),
        const NoticeResponse.opened(chat, messageId: 17),
      );
    });

    test('Reply sends its words, Mark as read reads', () {
      expect(
        LocalNotifications.responseOf(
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
        LocalNotifications.responseOf(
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
        LocalNotifications.responseOf(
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
        LocalNotifications.responseOf(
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
        LocalNotifications.responseOf(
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
      expect(LocalNotifications.responseOf(response()), isNull);
    });
  });

  test('a chat keeps its notification id across runs, below the '
      "summary's", () {
    final id = LocalNotifications.idOf(chat);
    expect(LocalNotifications.idOf(const CachedChatId('backend.42')), id);
    expect(id, isNot(LocalNotifications.idOf(const CachedChatId('ada'))));
    expect(id, lessThan(0x7ffffff0));
  });

  // The plugin's macOS side reads a text action's placeholder without asking
  // whether there is one, and takes the app down where it is missing.
  test('every text action has a placeholder', () async {
    final plugin = _FakePlugin();
    final notifications = LocalNotifications(
      strings: NotificationStringsWords.of(demoChromeStrings),
      policy: NotificationPolicy.desktop,
      store: FakeKeyValueStore(),
      plugin: plugin,
      platform: TargetPlatform.macOS,
    );
    await notifications.start();
    final actions = [
      for (final category in plugin.settings!.macOS!.notificationCategories)
        ...category.actions,
    ];
    final typed = [
      for (final action in actions)
        if (action.buttonTitle != null) action,
    ];
    expect(typed, isNotEmpty);
    expect([
      for (final action in typed) action.placeholder,
    ], isNot(contains(null)));
  });
}

final class _FakePlugin extends Fake
    implements FlutterLocalNotificationsPlugin {
  InitializationSettings? settings;

  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) async {
    this.settings = settings;
    return true;
  }
}
