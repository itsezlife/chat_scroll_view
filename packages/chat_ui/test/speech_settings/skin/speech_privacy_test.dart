/// The text about the privacy of speech, and its picture.
///
/// **Seam:** `SpeechPrivacySurface.open`, `SpeechPrivacyFrame.at`.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'speech_settings_rig.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('opens from "Learn more" alone, once, and a double tap on its '
      'button leaves the page there', (tester) async {
    final rig = SpeechSettingsRig(tester);
    await rig.pump();
    expect(find.byType(SpeechPrivacySurface), findsNothing);
    final row = tester.getCenter(find.text('Speech stays on this device'));
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(row);
    }
    await _settle(tester);
    expect(find.byType(SpeechPrivacySurface), findsOneWidget);
    expectChromeText(tester, within: find.byType(SpeechPrivacySurface));
    final done = tester.getCenter(find.byKey(SpeechPrivacySurface.doneKey));
    await tester.tapAt(done);
    await tester.tapAt(done);
    await tester.pumpAndSettle();
    expect(find.byType(SpeechPrivacySurface), findsNothing);
    expect(find.byType(SpeechSettingsSections), findsOneWidget);
  });

  testWidgets('says that speech stays and that Hugging Face sees the address', (
    tester,
  ) async {
    final rig = SpeechSettingsRig(tester);
    await rig.pump();
    await tester.tap(find.text('Speech stays on this device'));
    await _settle(tester);
    expect(find.text('Your voice stays with you'), findsOneWidget);
    expect(find.textContaining('Neither the sound nor'), findsOneWidget);
    expect(find.text('Languages come from Hugging Face'), findsOneWidget);
    expect(find.textContaining('sees your network address'), findsOneWidget);
  });

  testWidgets('does not say that speech stays where a server may hear it', (
    tester,
  ) async {
    final rig = SpeechSettingsRig(tester, hasServer: true)
      ..route.value = TranscriptionRoutePolicy.deviceThenServer;
    await rig.pump(origin: SpeechModelOrigin.host);
    await tester.tap(find.text('A server may hear recordings'));
    await _settle(tester);
    expect(find.text('Where your voice goes'), findsOneWidget);
    expect(find.text('A server can hear recordings'), findsOneWidget);
    expect(find.textContaining('Neither the sound nor'), findsNothing);
    expect(find.text('Languages come from our server'), findsOneWidget);
    expect(find.textContaining('Hugging Face'), findsNothing);
  });

  testWidgets('has the host’s points in place of its own', (tester) async {
    final rig = SpeechSettingsRig(tester);
    await rig.pump(
      privacyPoints: (_, _) => const [
        SpeechPrivacyPoint(
          icon: ChromeIconId.lock,
          title: 'Ours',
          text: 'In our words.',
        ),
      ],
    );
    await tester.tap(find.text('Speech stays on this device'));
    await _settle(tester);
    expect(find.text('In our words.'), findsOneWidget);
    expect(find.textContaining('Hugging Face'), findsNothing);
  });

  for (final (size, isSheet) in [
    (const Size(360, 560), true),
    (const Size(1100, 500), false),
  ]) {
    testWidgets('${isSheet ? 'a sheet' : 'a box'} at ${size.width}', (
      tester,
    ) async {
      final rig = SpeechSettingsRig(tester);
      await rig.pump(size: size, strings: ChromeStringsPresets.russian);
      await tester.tap(find.text('Речь остаётся на этом устройстве'));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      // The words scroll in a low window; the button is whole.
      final done = tester.getRect(find.byKey(SpeechPrivacySurface.doneKey));
      expect(done.bottom, lessThanOrEqualTo(size.height - 16));
      expect(find.byType(ChromeSheet), isSheet ? findsOneWidget : findsNothing);
      expect(find.byType(ChromeBox), isSheet ? findsNothing : findsOneWidget);
      expectChromeText(tester, within: find.byType(SpeechPrivacySurface));
    });
  }

  group('the picture', () {
    Widget list(Widget picture) => ListView(
      cacheExtent: 2000,
      children: [picture, const SizedBox(height: 2000)],
    );

    testWidgets('moves while it is seen and rests when scrolled away', (
      tester,
    ) async {
      final rig = SpeechSettingsRig(tester);
      await rig.pump(home: list(const SpeechPrivacyPicture()));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.drag(find.byType(ListView), const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      await tester.drag(find.byType(ListView), const Offset(0, 700));
      await tester.pump(const Duration(seconds: 2));
      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets('rests under another page', (tester) async {
      final rig = SpeechSettingsRig(tester);
      await rig.pump(home: const SpeechPrivacyPicture());
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator
          .push(
            MaterialPageRoute<void>(builder: (_) => const SizedBox.expand()),
          )
          .ignore();
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('stands still under reduced motion', (tester) async {
      final rig = SpeechSettingsRig(tester);
      await rig.pump(
        home: list(const SpeechPrivacyPicture()),
        speed: ChromeMotionSpeed.instant,
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isFalse);
    });

    test('never lets anything out of the device', () {
      const size = Size(300, 132);
      for (var at = 0; at <= 200; at++) {
        final frame = SpeechPrivacyFrame.at(at / 200, size);
        for (final mark in frame.marks) {
          expect(
            frame.device.outerRect.contains(mark.shape.outerRect.topLeft) &&
                frame.device.outerRect.contains(
                  mark.shape.outerRect.bottomRight,
                ),
            isTrue,
            reason: 'at ${at / 200}',
          );
        }
      }
    });

    test('begins as a sound and ends as a text', () {
      const size = Size(300, 132);
      bool isText(double time) => SpeechPrivacyFrame.at(
        time,
        size,
      ).marks.every((mark) => mark.shape.width > mark.shape.height);
      bool isSound(double time) => SpeechPrivacyFrame.at(
        time,
        size,
      ).marks.every((mark) => mark.shape.height > mark.shape.width);
      expect(isSound(0.3), isTrue);
      expect(isText(0.3), isFalse);
      expect(isText(SpeechPrivacyFrame.still), isTrue);
      expect(
        SpeechPrivacyFrame.at(0.98, size).marks.every((m) => m.opacity == 0),
        isTrue,
      );
    });
  });
}
