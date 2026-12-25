import 'package:chat_scroll_view_example/src/feature/notifications/data/notify_settings_codec.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = NotifySettingsCodec();

  group('NotifySettingsCodec', () {
    test('reads the server object, a muted kind by its date', () {
      final settings = codec.decode({
        'direct': {'muted_until': null, 'preview': true},
        'group': {'muted_until': 4102444800, 'preview': true},
        'channel': {'muted_until': null, 'preview': false},
      });

      expect(settings.direct, KindNotifySettings.standard);
      expect(
        settings.group.mute.until,
        DateTime.fromMillisecondsSinceEpoch(4102444800000, isUtc: true),
      );
      expect(settings.group.enabledAt(DateTime.utc(2026)), isFalse);
      expect(settings.channel.preview, isFalse);
    });

    test('a kind that is absent is on with preview', () {
      expect(codec.decode({}), AccountNotifySettings.standard);
    });

    test('round-trips', () {
      final settings = AccountNotifySettings.standard
          .withKind(
            ChatKind.group,
            KindNotifySettings(mute: ChatMute.forever, preview: false),
          )
          .withKind(ChatKind.channel, const KindNotifySettings(preview: false));

      expect(codec.decode(codec.encode(settings)), settings);
    });

    test('a field of another type names it', () {
      expect(
        () => codec.decode({
          'group': {'muted_until': 'soon'},
        }),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('group.muted_until'),
          ),
        ),
      );
      expect(() => codec.decode({'direct': true}), throwsFormatException);
    });
  });

  group('DeviceNotifySettingsCodec', () {
    const codec = DeviceNotifySettingsCodec(
      NotificationSettings(inApp: InAppNotifySettings(vibrate: false)),
    );

    test('round-trips the device part', () {
      final settings = codec.defaults.withDevice(
        inApp: const InAppNotifySettings(sound: false, preview: false),
        inChatSound: false,
        badge: const BadgeSettings(includeMuted: true, countMessages: false),
      );

      expect(codec.decode(codec.encode(settings)), settings);
    });

    test('a field that is absent keeps the default', () {
      expect(codec.decode('{"sound": false}').inApp.vibrate, isFalse);
      expect(codec.decode('{"sound": false}').inApp.sound, isFalse);
    });

    test('what is not an object throws', () {
      expect(() => codec.decode('[]'), throwsFormatException);
      expect(() => codec.decode('{"sound": 1}'), throwsFormatException);
    });
  });
}
