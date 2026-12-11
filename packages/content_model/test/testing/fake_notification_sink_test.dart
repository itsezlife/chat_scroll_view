import 'dart:typed_data';

import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

void main() {
  NotificationSinkContract.run(() {
    final sink = FakeNotificationSink();
    return NotificationSinkHarness(sink: sink, respond: sink.respond);
  });

  test('the fake keeps what shows and the badge', () async {
    final sink = FakeNotificationSink();
    const chat = CachedChatId('c');
    final notices = ChatNotices(
      chat: chat,
      title: 't',
      notices: [
        MessageNotice(
          chat: chat,
          messageId: 1,
          sender: const NoticeSender(name: 's'),
          chatTitle: 't',
          date: DateTime.utc(2026),
        ),
      ],
    );
    await sink.post(notices, alert: const NoticeAlert.system());
    await sink.setBadge(3);
    expect(sink.shown, {chat: notices});
    expect(sink.badge, 3);

    await sink.removeAll();
    expect(sink.shown, isEmpty);
  });

  test('the push registry upserts by install and forgets', () async {
    final registry = FakePushRegistry();
    PushDevice device(String locale) => PushDevice(
      deviceId: 'install',
      platform: PushPlatform.android,
      token: 't',
      keyId: Uint8List(8),
      key: Uint8List(32),
      locale: locale,
    );
    await registry.register(device('en'));
    await registry.register(device('ru'));
    expect(registry.devices.values.single.locale, 'ru');

    await registry.unregister('t');
    await registry.unregister('t');
    expect(registry.devices, isEmpty);
  });

  test('a push device refuses a key of the wrong size', () {
    expect(
      () => PushDevice(
        deviceId: 'install',
        platform: PushPlatform.ios,
        token: 't',
        keyId: Uint8List(8),
        key: Uint8List(16),
        locale: 'en',
      ),
      throwsArgumentError,
    );
  });
}
