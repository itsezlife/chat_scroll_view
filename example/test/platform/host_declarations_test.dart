/// What the host apps declare to the system for sound: playing out of sight,
/// and why the microphone and the camera are asked for, in both languages.
///
/// | Platform | Out of sight | Asked for |
/// | --- | --- | --- |
/// | Android | the media playback service and its permissions, the screen's lock at the ear | the system's own words |
/// | iOS | the `audio` background mode | the property list, a Russian text beside it |
/// | macOS | nothing to declare | as iOS |
///
/// **Seam:** the host files as the builds read them.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android has the service that plays on out of sight, of the media '
      'playback type', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    for (final permission in [
      'FOREGROUND_SERVICE',
      'FOREGROUND_SERVICE_MEDIA_PLAYBACK',
      // The link of a wireless headset, before Android 12.
      'MODIFY_AUDIO_SETTINGS',
      // The screen goes dark at the ear.
      'WAKE_LOCK',
    ]) {
      expect(manifest, contains('"android.permission.$permission"'));
    }
    final service = RegExp(
      r'<service\b[^>]*"dev\.mpx\.player\.MpxPlaybackService".*?</service>',
      dotAll: true,
    ).firstMatch(manifest)?.group(0);
    expect(
      service,
      allOf(
        contains('android:foregroundServiceType="mediaPlayback"'),
        contains('android:exported="true"'),
        contains('"androidx.media3.session.MediaSessionService"'),
      ),
    );
    // A tap on the entry comes back to the activity that is there.
    expect(manifest, contains('android:launchMode="singleTop"'));
  });

  test('Android hears which volume the keys change at the ear', () {
    final activity = File(
      'android/app/src/main/kotlin/dev/itsezlife/chat/MainActivity.kt',
    ).readAsStringSync();
    final answer = RegExp(
      r'"volumeKeysAtEar" -> \{(.*?)\n {16}\}',
      dotAll: true,
    ).firstMatch(activity)?.group(1);
    expect(
      answer,
      allOf(
        contains('volumeControlStream'),
        contains('AudioManager.STREAM_VOICE_CALL'),
        contains('AudioManager.USE_DEFAULT_STREAM_TYPE'),
      ),
    );
  });

  test('iOS plays on in the background', () {
    final modes = RegExp(
      r'<key>UIBackgroundModes</key>\s*<array>(.*?)</array>',
      dotAll: true,
    ).firstMatch(File('ios/Runner/Info.plist').readAsStringSync())?.group(1);
    expect(modes, contains('<string>audio</string>'));
  });

  for (final platform in ['ios', 'macos']) {
    group('$platform:', () {
      final reasons = {
        for (final match in RegExp(
          r'<key>(NS\w+UsageDescription)</key>\s*<string>(.*?)</string>',
        ).allMatches(File('$platform/Runner/Info.plist').readAsStringSync()))
          match.group(1)!: match.group(2)!,
      };

      test('says why it asks for the microphone and the camera', () {
        expect(
          reasons.keys,
          containsAll([
            'NSMicrophoneUsageDescription',
            'NSCameraUsageDescription',
          ]),
        );
        expect(reasons['NSMicrophoneUsageDescription'], contains('voice'));
        expect(reasons['NSCameraUsageDescription'], contains('round video'));
      });

      test('says each of them in Russian too', () {
        final file = File('$platform/Runner/ru.lproj/InfoPlist.strings');
        final russian = {
          if (file.existsSync())
            for (final match in RegExp(
              r'^"?(\w+)"? = "(.+)";$',
              multiLine: true,
            ).allMatches(file.readAsStringSync()))
              match.group(1)!: match.group(2)!,
        };
        expect(russian.keys, unorderedEquals(reasons.keys));
        expect(russian.values, everyElement(matches(RegExp('[а-яё]'))));

        final project = File(
          '$platform/Runner.xcodeproj/project.pbxproj',
        ).readAsStringSync();
        expect(project, contains('ru.lproj/InfoPlist.strings'));
        expect(project, contains('InfoPlist.strings in Resources'));
      });
    });
  }
}
