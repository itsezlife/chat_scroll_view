import 'package:chat_scroll_view_example/src/feature/audio/platform/system_tones_android.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('chat_scroll_view_example/tones');

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;

  void answer(Future<Object?>? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(_channel, handler);
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
  }

  test(
    'lists what the device names, with a file where the app may read it',
    () async {
      answer(
        (call) async => call.method != 'list'
            ? null
            : [
                {
                  'uri': 'content://media/internal/audio/media/7?title=Bell',
                  'title': 'Bell',
                  'path': '/system/media/audio/notifications/Bell.ogg',
                },
                {
                  'uri': 'content://media/internal/audio/media/8',
                  'title': 'Dew',
                },
                {'title': 'no uri'},
              ],
      );

      expect(await const SystemTones$Android().list(), [
        (
          uri: Uri.parse('content://media/internal/audio/media/7?title=Bell'),
          title: 'Bell',
          file: Uri.file('/system/media/audio/notifications/Bell.ogg'),
        ),
        (
          uri: Uri.parse('content://media/internal/audio/media/8'),
          title: 'Dew',
          file: null,
        ),
      ]);
    },
  );

  test('a tone with no file is copied to one', () async {
    final asked = <Object?>[];
    answer((call) async {
      asked.add((call.method, call.arguments));
      return '/cache/tones/8';
    });
    final dew = (
      uri: Uri.parse('content://media/internal/audio/media/8'),
      title: 'Dew',
      file: null,
    );

    expect(
      await const SystemTones$Android().bring(dew),
      Uri.file('/cache/tones/8'),
    );
    expect(asked, [('copy', 'content://media/internal/audio/media/8')]);
  });

  test("an added tone's file is named for the system", () async {
    final asked = <Object?>[];
    answer((call) async {
      asked.add((call.method, call.arguments));
      return 'content://dev.itsezlife.chat.tones/tones/a.mp3';
    });

    expect(
      await const SystemTones$Android().nameOf(Uri.file('/files/tones/a.mp3')),
      Uri.parse('content://dev.itsezlife.chat.tones/tones/a.mp3'),
    );
    expect(asked, [('name', '/files/tones/a.mp3')]);
  });
}
