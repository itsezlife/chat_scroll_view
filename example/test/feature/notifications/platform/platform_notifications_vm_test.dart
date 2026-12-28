/// What a device's notifications ask of the system, and how the user's
/// answers come back.
///
/// **Seam:** `PlatformNotifications.platform` over the notifications plugin,
/// whose method channel is recorded and answered here.
library;

import 'dart:convert';
import 'dart:io';

import 'package:chat_scroll_view_example/src/feature/notifications/data/platform_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/platform/notice_answers_vm.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const plugin = MethodChannel('dexterous.com/flutter/local_notifications');
  const badge = MethodChannel('app_badge_plus');
  const folders = MethodChannel('plugins.flutter.io/path_provider');

  const ada = CachedChatId('ada');
  const team = CachedChatId('team');

  late List<MethodCall> calls;
  late Directory folder;
  late Map<String, Object?>? launch;

  MessageNotice notice(CachedChatId chat, int id, {ChatKind? kind}) =>
      MessageNotice(
        chat: chat,
        messageId: id,
        sender: const NoticeSender(name: 'Ada Lovelace'),
        chatTitle: chat == ada ? 'Ada Lovelace' : 'Team',
        chatKind: kind ?? ChatKind.direct,
        preview: MessagePreview.text('Message $id'),
        date: DateTime.utc(2026, 12, 25, 10, 0, id),
      );

  ChatNotices notices(
    CachedChatId chat,
    List<int> ids, {
    ChatKind kind = ChatKind.direct,
  }) => ChatNotices(
    chat: chat,
    title: chat == ada ? 'Ada Lovelace' : 'Team',
    kind: kind,
    notices: [for (final id in ids) notice(chat, id, kind: kind)],
  );

  setUp(() {
    calls = [];
    launch = null;
    folder = Directory.systemTemp.createTempSync('notices');
    addTearDown(() => folder.deleteSync(recursive: true));
    messenger
      ..setMockMethodCallHandler(plugin, (call) async {
        calls.add(call);
        return switch (call.method) {
          'initialize' => true,
          'getNotificationAppLaunchDetails' => launch,
          _ => null,
        };
      })
      ..setMockMethodCallHandler(badge, (call) async {
        calls.add(call);
        return call.method == 'isSupported' ? true : null;
      })
      ..setMockMethodCallHandler(folders, (_) async => folder.path);
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(plugin, null)
        ..setMockMethodCallHandler(badge, null)
        ..setMockMethodCallHandler(folders, null);
    });
  });

  PlatformNotifications on(TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    switch (platform) {
      case TargetPlatform.android:
        AndroidFlutterLocalNotificationsPlugin.registerWith();
      case TargetPlatform.iOS:
        IOSFlutterLocalNotificationsPlugin.registerWith();
      case _:
        MacOSFlutterLocalNotificationsPlugin.registerWith();
    }
    final notifications = PlatformNotifications.platform(
      strings: const EnglishNoticeStrings(),
      policy: platform == TargetPlatform.android
          ? NotificationPolicy.android
          : NotificationPolicy.ios,
      store: FakeKeyValueStore(),
      toneUri: (id) async => switch (id) {
        'bell' => Uri.parse('content://media/internal/audio/media/7'),
        _ => null,
      },
    );
    addTearDown(notifications.dispose);
    return notifications;
  }

  List<Map<Object?, Object?>> shown() => [
    for (final call in calls)
      if (call.method == 'show') call.arguments as Map<Object?, Object?>,
  ];

  // The system telling the app of an answer, as the plugin does.
  Future<void> answer(Map<String, Object?> response) =>
      messenger.handlePlatformMessage(
        plugin.name,
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('didReceiveNotificationResponse', response),
        ),
        (_) {},
      );

  NotificationResponse readAction(int id) => NotificationResponse(
    notificationResponseType:
        NotificationResponseType.selectedNotificationAction,
    actionId: 'read',
    payload: NoticePayload(ada, id).encode(),
  );

  test('Android: the channels once at the start, a conversation per chat on '
      "its kind's channel, the summary over them", () async {
    final sink = on(TargetPlatform.android).sink;

    await sink.post(notices(ada, [1, 2]), alert: const NoticeAlert.system());
    await sink.post(
      notices(team, [3], kind: ChatKind.group),
      alert: const NoticeAlert.inApp(
        sound: NoticeSound.standard(),
        vibrate: false,
        preview: true,
      ),
    );
    await sink.summarize(const NoticeSummary(chats: 2, messages: 3));
    await sink.post(
      notices(team, [3, 4], kind: ChatKind.channel),
      alert: const NoticeAlert.none(),
    );
    await sink.remove(ada);
    await sink.summarize(null);
    await sink.removeAll();
    await sink.setBadge(3);

    expect(calls.where((call) => call.method == 'initialize'), hasLength(1));
    expect(
      [
        for (final call in calls)
          if (call.method == 'createNotificationChannel')
            (call.arguments as Map<Object?, Object?>)['id'],
      ],
      ['private', 'groups', 'channels', 'other', 'groups_ia_s1v0p1'],
    );
    final channels = [
      for (final show in shown())
        (show['platformSpecifics']! as Map<Object?, Object?>)['channelId'],
    ];
    expect(channels, [
      'private',
      'groups_ia_s1v0p1',
      'other',
      'channels',
      'other',
    ]);
    expect(shown().first['payload'], '{"c":"ada","m":2}');
    expect(
      calls.map((call) => call.method).where((name) => name != 'show').skip(6),
      ['cancel', 'cancel', 'cancelAll'],
      reason: 'the badge is the notification count: no call of its own',
    );
  });

  test('Apple: a chat is a thread with its category, a quiet post passes '
      'silently, the badge is the app\'s', () async {
    final sink = on(TargetPlatform.iOS).sink;

    await sink.post(notices(ada, [1]), alert: const NoticeAlert.system());
    await sink.post(
      notices(team, [2], kind: ChatKind.group),
      alert: const NoticeAlert.none(),
    );
    await sink.setBadge(5);

    final details = [
      for (final show in shown())
        show['platformSpecifics']! as Map<Object?, Object?>,
    ];
    expect(details.map((d) => d['threadIdentifier']), ['ada', 'team']);
    expect(details.map((d) => d['categoryIdentifier']), ['r', 'gr']);
    expect(details.map((d) => d['presentSound']), [true, false]);
    expect(calls.last.method, 'updateBadge');
  });

  group('the chosen sound', () {
    List<Map<Object?, Object?>> made() => [
      for (final call in calls)
        if (call.method == 'createNotificationChannel')
          call.arguments as Map<Object?, Object?>,
    ];
    String channelOf(Map<Object?, Object?> show) =>
        (show['platformSpecifics']! as Map<Object?, Object?>)['channelId']!
            as String;

    test('Android: is a channel of its own, for a channel keeps the sound it '
        'was made with', () async {
      final sink = on(TargetPlatform.android).sink;
      const bell = NoticeSound.tone(NoticeToneId('bell'));

      await sink.post(
        notices(ada, [1]),
        alert: const NoticeAlert.system(sound: bell),
      );
      await sink.post(
        notices(ada, [2]),
        alert: const NoticeAlert.inApp(
          sound: bell,
          vibrate: false,
          preview: true,
        ),
      );
      await sink.post(
        notices(ada, [3]),
        alert: const NoticeAlert.system(sound: NoticeSound.none()),
      );

      final channels = {for (final channel in made()) channel['id']: channel};
      final [tone, inApp, none] = shown().map(channelOf).toList();
      expect(tone, startsWith('private_t'));
      expect(
        channels[tone]!['sound'],
        'content://media/internal/audio/media/7',
      );
      expect(channels[tone]!['playSound'], isTrue);
      expect(inApp, startsWith('private_ia_s1v0p1_t'));
      expect(
        channels[inApp]!['sound'],
        'content://media/internal/audio/media/7',
      );
      expect(none, 'private_s0');
      expect(channels[none]!['playSound'], isFalse);
    });

    test(
      "Android: a tone the system cannot play is the kind's own sound",
      () async {
        final sink = on(TargetPlatform.android).sink;
        await sink.post(
          notices(ada, [1]),
          alert: const NoticeAlert.system(
            sound: NoticeSound.tone(NoticeToneId('gone')),
          ),
        );

        expect(shown().map(channelOf), ['private']);
      },
    );

    for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
      test('${platform.name}: none is drawn and not heard', () async {
        final sink = on(platform).sink;
        await sink.post(
          notices(ada, [1]),
          alert: const NoticeAlert.system(sound: NoticeSound.none()),
        );

        final details =
            shown().single['platformSpecifics']! as Map<Object?, Object?>;
        expect(details['presentSound'], isFalse);
        expect(details['presentBanner'], isTrue);
      });
    }
  });

  // The plugin's macOS side reads a text action's placeholder without asking
  // whether there is one, and takes the app down where it is missing.
  test('macOS: every text action has a placeholder', () async {
    await on(TargetPlatform.macOS).start();

    final settings =
        calls.firstWhere((call) => call.method == 'initialize').arguments
            as Map<Object?, Object?>;
    final typed = [
      for (final category
          in (settings['notificationCategories']! as List<Object?>)
              .cast<Map<Object?, Object?>>())
        for (final action
            in (category['actions']! as List<Object?>)
                .cast<Map<Object?, Object?>>())
          if (action['type'] == 'text') action,
    ];
    expect(typed, isNotEmpty);
    expect([
      for (final action in typed) action['placeholder'],
    ], isNot(contains(null)));
  });

  test('an answer before anyone listens waits; the next arrives at once '
      'as given', () async {
    final notifications = on(TargetPlatform.android);
    await notifications.start();
    final payload = const NoticePayload(ada, 7).encode();
    await answer({
      'notificationId': 1,
      'payload': payload,
      'notificationResponseType': 0,
    });
    final heard = <NoticeResponse>[];
    final stop = notifications.sink.listen(heard.add);
    expect(heard, const [NoticeResponse.opened(ada, messageId: 7)]);

    await answer({
      'notificationId': 1,
      'payload': payload,
      'actionId': 'reply',
      'input': 'On my way',
      'notificationResponseType': 1,
    });
    expect(
      heard.last,
      const NoticeResponse.replied(ada, text: 'On my way', toMessage: 7),
    );
    stop();
  });

  test('the tap that launched the app is an answer', () async {
    launch = {
      'notificationLaunchedApp': true,
      'notificationResponse': {
        'notificationId': 1,
        'payload': const NoticePayload(ada, 7).encode(),
        'notificationResponseType': 0,
      },
    };
    final notifications = on(TargetPlatform.android);
    final heard = <NoticeResponse>[];
    notifications.sink.listen(heard.add);

    await notifications.afterFirstFrame();

    expect(heard, const [NoticeResponse.opened(ada, messageId: 7)]);
  });

  test('an action on the background isolate reaches the running app at '
      'once', () async {
    final notifications = on(TargetPlatform.android);
    final heard = <NoticeResponse>[];
    notifications.sink.listen(heard.add);
    await notifications.start();

    await $noticeResponseInBackground(readAction(7));
    await pumpEventQueue();

    expect(heard, const [NoticeResponse.markedRead(ada, maxId: 7)]);
    expect(folder.listSync(), isEmpty);
  });

  test('with the app not running it is kept, and the next run reads it '
      'once; a line that does not read is passed over', () async {
    await $noticeResponseInBackground(readAction(7));
    await $noticeResponseInBackground(readAction(9));
    final file = folder.listSync().single as File;
    expect(file.path, endsWith('notice_responses.jsonl'));
    expect(jsonDecode(file.readAsLinesSync().first), {
      'type': 'selectedNotificationAction',
      'action': 'read',
      'input': null,
      'payload': '{"c":"ada","m":7}',
    });
    file.writeAsStringSync(
      'half a li\n{"type":"unknown"}\n',
      mode: FileMode.append,
    );

    final notifications = on(TargetPlatform.android);
    final heard = <NoticeResponse>[];
    notifications.sink.listen(heard.add);
    await notifications.afterFirstFrame();
    await notifications.afterFirstFrame();

    expect(heard, const [
      NoticeResponse.markedRead(ada, maxId: 7),
      NoticeResponse.markedRead(ada, maxId: 9),
    ]);
    expect(folder.listSync(), isEmpty);
  });
}
