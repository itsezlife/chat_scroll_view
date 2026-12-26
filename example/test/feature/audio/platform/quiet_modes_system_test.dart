import 'package:chat_scroll_view_example/src/feature/audio/platform/quiet_modes_system.dart';
import 'package:content_model/content_model.dart' show QuietMode;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('what the runner reports holds; the same again tells nobody', () async {
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    const channel = EventChannel('chat_scroll_view_example/quiet_modes');
    late MockStreamHandlerEventSink runner;
    messenger.setMockStreamHandler(
      channel,
      MockStreamHandler.inline(onListen: (_, events) => runner = events),
    );
    addTearDown(() => messenger.setMockStreamHandler(channel, null));

    final modes = QuietModes$System();
    var told = 0;
    modes.active.addListener(() => told++);
    await pumpEventQueue();
    expect(modes.active.value, isEmpty);

    runner.success(['locked', 'a mode of a later build']);
    await pumpEventQueue();
    expect(modes.active.value, {QuietMode.locked});

    runner.success(['locked']);
    await pumpEventQueue();
    expect(told, 1);

    runner.success(<Object?>[]);
    await pumpEventQueue();
    expect(modes.active.value, isEmpty);
  });
}
