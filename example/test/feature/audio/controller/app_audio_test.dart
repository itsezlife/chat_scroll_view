/// What the running app makes of its messages: a tick for a confirmed send
/// and for a message in the open chat, the notice's sound for another chat,
/// all of them samples, none the system's sound.
///
/// **Seam:** the app's own initialization with account sync on, over the test
/// environment, its sound played by fake hands.
library;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notice_replies.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeMoment;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_cues/mpx_cues.dart';
import 'package:mpx_cues/testing.dart';

import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final ada = BundledAccount.chats[1].id;
  final other = BundledAccount.chats[2].id;
  late FakeSampleHands samples;
  late FakeHapticPlayer haptics;
  late List<String> system;
  late Dependencies dependencies;

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 400));

  Future<void> start(TargetPlatform platform) async {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    samples = FakeSampleHands();
    haptics = FakeHapticPlayer();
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
    dependencies = await createTestDependencies(
      accountSync: true,
      sound: () => SoundPorts(
        platform: platform == TargetPlatform.iOS
            ? SoundPlatform.ios
            : SoundPlatform.android,
        hands: FakeSoundHands(),
        samples: samples,
        hapticsOf: (_) => haptics,
      ),
    );
    addTearDown(dependencies.dispose);
    await settle();
    dependencies.notices.notifications.foregroundChanged(foreground: true);
  }

  /// Sends a message of the user's to Ada.
  Future<void> send() => NoticeReplies(
    chats: dependencies.account.chats,
    outbox: dependencies.account.outbox,
    kindOf: (_) => ChatDeliveryKind.privateChat,
  ).send(ada, 'On my way');

  List<String> heard() => [
    for (final voice in samples.voices)
      (voice.source as SampleSource$Asset).key.split('/').last,
  ];

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    group(platform.name, () {
      test('a send in the open chat ticks once the server has it', () async {
        await start(platform);
        dependencies.notices.visibleChat.shown(ada);

        await send();
        await settle();

        expect(heard(), ['sent.wav']);
        expect(system, isNot(contains('SystemSound.play')));
      });

      test('a send to a chat that is not on screen does not', () async {
        await start(platform);
        dependencies.notices.visibleChat.shown(other);

        await send();
        await settle();

        expect(heard(), isEmpty);
        expect(dependencies.audio.settings.sounds, isTrue);
      });

      test('a message in the open chat is a sample', () async {
        await start(platform);
        dependencies.notices.visibleChat.shown(ada);

        dependencies.serverLog.postPeer(ada, body: 'Here');
        await settle();

        expect(heard(), [
          if (platform == TargetPlatform.iOS) 'notice.wav' else 'received.wav',
        ]);
        expect(system, isNot(contains('SystemSound.play')));
      });

      test(
        'with the in-chat sounds off neither ticks, other notices do',
        () async {
          await start(platform);
          dependencies.notices.visibleChat.shown(ada);
          await dependencies.notificationSettings.setInChatSound(on: false);

          await send();
          dependencies.serverLog.postPeer(ada, body: 'Here');
          await settle();
          expect(heard(), isEmpty);

          dependencies.audio.door.raise(ChromeMoment.noticeArrived);
          expect(heard(), ['notice.wav']);
        },
      );
    });
  }

  test('a notice of another chat plays the default sound as a sample, by the '
      'rules of notifications', () async {
    await start(TargetPlatform.iOS);
    dependencies.notices.visibleChat.shown(ada);

    dependencies.serverLog.postPeer(other, body: 'Hello');
    await settle();

    expect(dependencies.notices.banner.value?.notice.chat, other);
    expect(heard(), ['notice.wav']);
    expect(samples.voices.single.use, SampleUse.notification);
    expect(system, isNot(contains('SystemSound.play')));
    dependencies.notices.banner.dismiss();
  });

  test('the video players sound under the app\'s one arbiter', () async {
    await start(TargetPlatform.android);

    expect(
      dependencies.chat.attach.library.sound,
      same(dependencies.audio.arbiter),
    );
  });
}
