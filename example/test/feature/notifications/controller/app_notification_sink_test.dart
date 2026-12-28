import 'package:chat_scroll_view_example/src/feature/notifications/controller/app_notification_sink.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/chat_open_requests.dart';
import 'package:chat_ui/chat_ui.dart' show InAppNoticeController;
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppNotificationSink', () {
    late FakeNotificationSink platform;
    late InAppNoticeController banner;
    late List<String> system;
    late AppNotificationSink sink;
    const chat = CachedChatId('ada');
    final notice = MessageNotice(
      chat: chat,
      messageId: 7,
      sender: const NoticeSender(name: 'Ada'),
      chatTitle: 'Ada',
      date: DateTime.utc(2026, 12, 11),
    );

    setUp(() {
      platform = FakeNotificationSink();
      banner = InAppNoticeController(duration: const Duration(seconds: 5));
      system = [];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        system.add(call.method);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      sink = AppNotificationSink(platform: platform, banner: banner);
    });

    tearDown(() => banner.dispose());

    test(
      'the banner alert shows the banner, and plays nothing itself',
      () async {
        await sink.alert(
          NoticeAlert.banner(
            notice,
            sound: const NoticeSound.standard(),
            vibrate: true,
          ),
          chat: chat,
        );

        expect(banner.value?.notice, notice);
        expect(
          platform.alerts,
          isEmpty,
          reason: 'the platform draws no banner',
        );
        expect(system, isEmpty, reason: 'the cue door plays it');
      },
    );

    test('an alert that is all sound is not this sink\'s', () async {
      await sink.alert(
        const NoticeAlert.inApp(
          sound: NoticeSound.standard(),
          vibrate: true,
          preview: false,
        ),
        chat: chat,
      );
      await sink.alert(const NoticeAlert.inChat(), chat: chat);

      expect(system, isEmpty);
      expect(banner.value, isNull);
    });

    test('posts, removals and the badge are the platform\'s', () async {
      final notices = ChatNotices(chat: chat, title: 'Ada', notices: [notice]);
      await sink.post(notices, alert: const NoticeAlert.system());
      await sink.setBadge(3);
      await sink.remove(chat);

      expect(platform.posts.single.chat, notices);
      expect(platform.badge, 3);
      expect(platform.removals, [chat]);
    });

    test('remove all takes the banner too', () async {
      banner.show(notice);

      await sink.removeAll();

      expect(banner.value, isNull);
    });
  });

  group('ChatOpenRequests', () {
    test('a request before anyone listens waits for them', () {
      final requests = ChatOpenRequests()..request(const CachedChatId('ada'));
      final opened = <CachedChatId>[];

      final stop = requests.listen(opened.add);
      requests.request(const CachedChatId('grace'));
      stop();
      requests.request(const CachedChatId('saved'));

      expect(opened, const [CachedChatId('ada'), CachedChatId('grace')]);
    });
  });
}
