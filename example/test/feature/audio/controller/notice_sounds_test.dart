/// The sound the user chose for a chat's notices, in the running app: what a
/// notice plays, what the picker plays, and what they hold to.
///
/// **Seam:** the app's own initialization with account sync on, over the test
/// environment, its sound played by fake hands and its tones in memory.
library;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/platform_notifications.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_cues/mpx_cues.dart';
import 'package:mpx_cues/testing.dart';

import '../../../support/test_dependencies.dart';
import '../../../support/tone_ports_fake.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final ada = BundledAccount.chats[1].id;
  final note = ToneCandidate(
    file: Uri.file('/downloads/note.mp3'),
    name: 'note.mp3',
    bytes: 2048,
    length: const Duration(seconds: 2),
  );
  late FakeSampleHands samples;
  late FakeHapticPlayer haptics;
  late Dependencies dependencies;
  late FakeNotificationSink sink;

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 400));

  /// The app hidden, its notices the system's to draw.
  Future<void> start([TargetPlatform platform = TargetPlatform.macOS]) async {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    samples = FakeSampleHands();
    haptics = FakeHapticPlayer();
    dependencies = await createTestDependencies(
      accountSync: true,
      notifications:
          ({
            required strings,
            required policy,
            required store,
            envelope,
            toneUri,
          }) => HeadlessNotifications(sink = FakeNotificationSink()),
      sound: () => SoundPorts(
        platform: platform == TargetPlatform.android
            ? SoundPlatform.android
            : SoundPlatform.desktop,
        hands: FakeSoundHands(),
        samples: samples,
        hapticsOf: (_) => haptics,
        toneFiles: FakeToneFiles.new,
      ),
    );
    addTearDown(dependencies.dispose);
    await settle();
    dependencies.notices.notifications.foregroundChanged(foreground: false);
  }

  Future<void> post() async {
    dependencies.serverLog.postPeer(ada, body: 'Hello');
    await settle();
  }

  List<String> heard() => [
    for (final voice in samples.voices)
      switch (voice.source) {
        SampleSource$Asset(:final key) => key.split('/').last,
        SampleSource$File(:final path) => path,
      },
  ];

  Future<void> choose(NoticeSound sound) =>
      dependencies.notificationSettings.setSounds(
        dependencies.notificationSettings.value.value.sounds.withChat(
          ada,
          sound,
        ),
      );

  group('on a desktop the app plays its notices, hidden or not:', () {
    test('the tone the user chose for the chat, at its volume', () async {
      await start();
      final added = await dependencies.tones.add(note);
      final tone = (added as ToneAddition$Added).tone;
      await choose(NoticeSound.tone(tone.id, volume: 0.4));

      await post();

      expect(heard(), [startsWith('/tones/')]);
      expect(samples.voices.single.volume, 0.4);
      expect(samples.voices.single.use, SampleUse.notification);
      expect(
        sink.posts.single.alert,
        const NoticeAlert.system(sound: NoticeSound.none()),
        reason: 'the notification is drawn, and not heard twice',
      );
    });

    test("the app's own sound where none was chosen", () async {
      await start();
      await post();

      expect(heard(), ['notice.wav']);
    });

    test('nothing where none was', () async {
      await start();
      await choose(const NoticeSound.none());
      await post();

      expect(heard(), isEmpty);
      expect(sink.posts, hasLength(1));
    });
  });

  test("a phone's notification sounds as its channel does, with the choice "
      'in it', () async {
    await start(TargetPlatform.android);
    const chosen = NoticeSound.tone(NoticeToneId('system:content://one'));
    await choose(chosen);
    await post();

    expect(heard(), isEmpty);
    expect(sink.posts.single.alert, const NoticeAlert.system(sound: chosen));
  });
}
