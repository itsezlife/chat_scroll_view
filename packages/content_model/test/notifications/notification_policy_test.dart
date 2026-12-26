import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  const presets = [
    NotificationPolicy.android,
    NotificationPolicy.ios,
    NotificationPolicy.desktop,
    NotificationPolicy.web,
  ];

  test('a copy with nothing changed is the same policy', () {
    for (final preset in presets) {
      expect(preset.copyWith(), preset);
      expect(preset.copyWith().hashCode, preset.hashCode);
    }
    expect(presets.toSet(), hasLength(4));
  });

  test('a copy changes what it is given, and can take a value away', () {
    const android = NotificationPolicy.android;
    const desktop = NotificationPolicy.desktop;
    final changed = [
      android.copyWith(maxChats: () => null),
      android.copyWith(perChat: 3),
      android.copyWith(summary: false),
      android.copyWith(inFront: NoticeInFront.banner),
      android.copyWith(openChat: NoticeOpenChat.readOnArrival),
      android.copyWith(openChatSound: false),
      android.copyWith(readDebounce: const Duration(seconds: 1)),
      android.copyWith(bannerDuration: const Duration(seconds: 1)),
      android.copyWith(choiceInFront: NoticeSoundUse.ignored),
      android.copyWith(choiceHidden: NoticeSoundUse.ignored),
      android.copyWith(choiceVolume: true),
      android.copyWith(soundSettingAlways: true),
      android.copyWith(soundsWhileRecording: true),
      android.copyWith(soundsInCall: true),
      android.copyWith(quietModes: {QuietMode.locked}),
      android.copyWith(silencing: NoticeSilencing.soundOnly),
      android.copyWith(soundThrottle: () => const Duration(seconds: 1)),
      android.copyWith(soundThrottlePerChat: true),
      android.copyWith(soundLimit: () => const NoticeSoundLimit(sounds: 5)),
      android.copyWith(soundLimit: () => null),
      android.copyWith(autoClose: () => const Duration(seconds: 1)),
      android.copyWith(titleForm: NoticeTitleForm.web),
      android.copyWith(responseGuard: Duration.zero),
      android.copyWith(
        defaults: const NotificationSettings(inChatSound: false),
      ),
    ];

    expect(changed, isNot(contains(android)));
    expect(changed.toSet(), hasLength(changed.length));
    expect(desktop.copyWith(soundThrottle: () => null).soundThrottle, isNull);
  });
}
