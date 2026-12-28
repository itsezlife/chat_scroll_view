import 'package:chat_ui/src/sound_picker/sound_picker_events.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_state.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeSpinner;
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

import 'sound_picker_skin_rig.dart';

void main() {
  group('the list', () {
    for (final (platform, words) in const [
      (
        SoundPlatform.android,
        [
          'Your tones',
          'Knock',
          'Whistle',
          'Upload sound',
          'System tones',
          'No sound',
          'Default',
          'Bell',
          'Chime',
        ],
      ),
      (
        SoundPlatform.ios,
        [
          'YOUR TONES',
          'Knock',
          'Whistle',
          'Upload sound',
          'ALERT TONES',
          'Default',
          'No sound',
          'Bell',
          'SYSTEM TONES',
          'Chime',
        ],
      ),
      (
        SoundPlatform.desktop,
        [
          'Choose your tone',
          'Default',
          'No sound',
          'Knock',
          'Whistle',
          'Bell',
          'Chime',
          'Upload sound',
          'Volume',
          'Cancel',
        ],
      ),
      (SoundPlatform.web, ['Default', 'No sound', 'Close']),
    ]) {
      testWidgets('of ${platform.name} has its words in order', (tester) async {
        final rig = SoundPickerSkinRig(tester, platform: platform);
        await rig.pump(size: const Size(400, 1000));

        for (final word in words) {
          expect(find.text(word), findsOneWidget, reason: word);
        }
        final tops = [for (final word in words) rig.rectOf(word).top];
        expect(tops, [...tops]..sort());
        expect(find.text('Notification sound'), findsOneWidget);
        expectChromeText(tester);
      });
    }
  });

  group('a tap', () {
    for (final platform in SoundPlatform.values) {
      testWidgets('on a row of ${platform.name} chooses it, and a burst is '
          'heard once', (tester) async {
        final rig = SoundPickerSkinRig(tester, platform: platform);
        await rig.pump();
        final row = platform == SoundPlatform.web ? 'Default' : 'Knock';
        for (var i = 0; i < 5; i++) {
          await tester.tap(find.text(row));
          await tester.pump(const Duration(milliseconds: 20));
        }
        await tester.pumpAndSettle();
        expect(rig.previews.whereType<SoundPreview$Play>(), hasLength(1));
        expect(
          rig.picker.value.chosen.withVolume(null),
          platform == SoundPlatform.web
              ? const NoticeSound.standard()
              : const NoticeSound.tone(NoticeToneId('knock')),
        );
      });
    }

    testWidgets('on the upload row asks for one file, and says it is busy', (
      tester,
    ) async {
      final rig = SoundPickerSkinRig(tester, platform: SoundPlatform.android);
      await rig.pump();
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text('Upload sound'));
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(rig.picks, hasLength(1));
      expect(find.byType(ChromeSpinner), findsOneWidget);

      rig.picks.single.complete(null);
      await tester.pumpAndSettle();
      expect(find.byType(ChromeSpinner), findsNothing);
    });

    testWidgets('loads a list again that could not be loaded', (tester) async {
      final rig = SoundPickerSkinRig(tester, platform: SoundPlatform.ios);
      rig.catalog.failure = Exception('offline');
      await rig.pump();
      expect(rig.picker.value, isA<SoundPickerState$Failed>());

      rig.catalog.failure = null;
      await tester.tap(find.text('Try again'));
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(rig.picker.value, isA<SoundPickerState$Ready>());
      expect(find.text('Try again'), findsNothing);
      expect(find.text('Knock'), findsOneWidget);
    });
  });

  group('leaving', () {
    for (final (platform, how, saves) in const [
      (SoundPlatform.android, 'Back', false),
      (SoundPlatform.ios, 'Close', false),
      (SoundPlatform.ios, 'Save', true),
      (SoundPlatform.desktop, 'Cancel', false),
      (SoundPlatform.desktop, 'Save', true),
      (SoundPlatform.web, 'Close', false),
    ]) {
      testWidgets('${platform.name} by "$how" happens once, and '
          '${saves ? 'saves' : 'confirms nothing'}', (tester) async {
        final rig = SoundPickerSkinRig(tester, platform: platform);
        await rig.pump();
        await tester.tap(find.text('No sound'));
        await tester.pump(const Duration(milliseconds: 20));
        final before = rig.saved.length;
        for (var i = 0; i < 4; i++) {
          await tester.tap(find.bySemanticsLabel(how));
          await tester.pump(const Duration(milliseconds: 20));
        }
        await tester.pumpAndSettle();
        expect(rig.leaves, 1);
        expect(rig.saved, hasLength(before + (saves ? 1 : 0)));
      });
    }
  });
}
