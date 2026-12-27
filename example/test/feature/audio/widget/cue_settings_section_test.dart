/// The settings' switches over the app's short sounds and haptics.
///
/// **Seam:** the settings page with the audio group, over the app's sound on
/// fake ports.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_audio.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/audio_composition.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/once_settings.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/notice_vibration_choice.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/cue_settings_section.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/once_settings_section.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/message_settings.dart';
import 'package:chat_scroll_view_example/src/feature/settings/model/settings_groups.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_core/testing.dart' show FakeRaiseDetector, FakeSoundHands;
import 'package:mpx_cues/mpx_cues.dart';
import 'package:mpx_cues/testing.dart';

import '../../../support/test_l10n.dart';
import '../../../support/test_quick_reaction.dart';
import '../../../support/test_reactions.dart';

void main() {
  late FakeKeyValueStore storage;
  late FakeHapticPlayer haptics;
  late FakeSampleHands samples;

  Future<AppAudio> pump(
    WidgetTester tester, {
    bool vibrates = true,
    bool hasEar = true,
    SoundPlatform platform = SoundPlatform.android,
  }) async {
    storage = FakeKeyValueStore();
    haptics = FakeHapticPlayer();
    samples = FakeSampleHands();
    final teardowns = TeardownStack();
    addTearDown(teardowns.dispose);
    final audio = AudioComposition.compose(
      teardowns: teardowns,
      start: (what, work, {afterFirstFrame = false, closeWaits = false}) =>
          work(),
      storage: storage,
      ports: SoundPorts(
        platform: platform,
        openEar: () => hasEar ? FakeRaiseDetector() : null,
        hands: FakeSoundHands(),
        samples: samples,
        hapticsOf: (_) => vibrates ? haptics : const NoHapticPlayer(),
      ),
      ownsProcess: false,
    );
    final once = OnceSettings();
    addTearDown(once.dispose);
    await once.load(storage);
    final largeEmoji = await MessageSettings.largeEmoji.load(storage);
    final limit = await MessageSettings.largeEmojiDesktopLimit.load(storage);
    final corners = await MessageSettings.corners.load(storage);
    addTearDown(largeEmoji.dispose);
    addTearDown(limit.dispose);
    addTearDown(corners.dispose);
    final groups = SettingsGroups(
      messages: MessageSettingsGroup(
        largeEmoji: largeEmoji,
        largeEmojiDesktopLimit: limit,
        corners: corners,
        quickReaction: await TestQuickReaction.load(storage),
        availableReactions: TestReactions.bundled.available,
      ),
      audio: audio,
      once: once,
      clipboard: FakeRichClipboard(),
    );
    tester.view.physicalSize = const Size(1200, 6000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeStringsScope(
            strings: TestL10n.chrome,
            child: ChatScrollTheme(
              data: const ChatScrollThemeData(),
              child: child!,
            ),
          ),
        ),
        home: SettingsPage(groups: groups),
      ),
    );
    await tester.pumpAndSettle();
    return audio;
  }

  testWidgets('each switch turns its half off and keeps it', (tester) async {
    final audio = await pump(tester);
    expect(find.byKey(CueSettingsSection.soundsKey), findsOneWidget);
    expect(find.byKey(CueSettingsSection.hapticsKey), findsOneWidget);
    expectChromeText(tester, within: find.byType(CueSettingsSection));

    await tester.tap(find.byKey(CueSettingsSection.soundsKey));
    await tester.pumpAndSettle();
    expect((audio.settings.sounds, audio.settings.haptics), (false, true));

    await tester.tap(find.byKey(CueSettingsSection.hapticsKey));
    await tester.pumpAndSettle();
    expect((audio.settings.sounds, audio.settings.haptics), (false, false));
    final shown = tester.widgetList<Switch>(
      find.descendant(
        of: find.byType(CueSettingsSection),
        matching: find.byType(Switch),
      ),
    );
    expect(shown.map((row) => row.value).take(2), [false, false]);
    expect((await storage.read('cue_settings', 'sounds'))?.value, 'off');
    expect((await storage.read('cue_settings', 'haptics'))?.value, 'off');
  });

  testWidgets('whether the own view of what is opened once counts is off, and '
      'kept once turned on', (tester) async {
    await pump(tester);
    final row = find.byKey(OnceSettingsSection.ownCountsKey);
    expect(tester.widget<SettingsSwitchRow>(row).value, isFalse);
    expectChromeText(tester, within: find.byType(OnceSettingsSection));

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(tester.widget<SettingsSwitchRow>(row).value, isTrue);
    expect((await storage.read('once_settings', 'own_counts'))?.value, 'on');
  });

  testWidgets('a notice vibrates as chosen, and the choice is kept', (
    tester,
  ) async {
    final audio = await pump(tester);
    final tones = FakeToneCatalog();
    final cues = audio.noticeCues(tones);
    Future<void> choose(NoticeVibrationChoice choice) async {
      await tester.tap(
        find.descendant(
          of: find.byKey(CueSettingsSection.vibrationKey),
          matching: find.byKey(SettingsChoiceRow.chipKey(choice)),
        ),
      );
      await tester.pumpAndSettle();
      haptics.played.clear();
      haptics.playedPatterns.clear();
      // The door lets no two of one moment through at once.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)),
      );
      cues.alert(
        const NoticeAlert.inApp(
          sound: NoticeSound.none(),
          vibrate: true,
          preview: true,
        ),
      );
    }

    await choose(NoticeVibrationChoice.short);
    expect(haptics.playedPatterns, hasLength(1));
    expect(
      (await storage.read('cue_settings', 'notice_vibration'))?.value,
      'short',
    );

    await choose(NoticeVibrationChoice.standard);
    expect(haptics.playedPatterns, isEmpty);
    expect(haptics.played, hasLength(1));

    await choose(NoticeVibrationChoice.whenRingerSilent);
    expect(haptics.played, isEmpty);
    samples.ringer = RingerMode.vibrate;
    await choose(NoticeVibrationChoice.whenRingerSilent);
    expect(haptics.played, hasLength(1));
  });

  testWidgets('raising the phone: speaking is offered only while it listens, '
      'and starts off', (tester) async {
    final audio = await pump(tester);
    final listen = find.byKey(CueSettingsSection.raiseToListenKey);
    final speak = find.byKey(CueSettingsSection.raiseToSpeakKey);
    bool isOn(Finder row) => tester
        .widget<SettingsSwitchRow>(
          find.descendant(
            of: row,
            matching: find.byType(SettingsSwitchRow),
            matchRoot: true,
          ),
        )
        .value;
    expect((isOn(listen), isOn(speak)), (true, false));
    expectChromeText(tester, within: find.byType(CueSettingsSection));

    await tester.tap(speak);
    await tester.pumpAndSettle();
    expect(audio.settings.raise.value, (toListen: true, toSpeak: true));

    await tester.tap(listen);
    await tester.pumpAndSettle();
    expect(speak, findsNothing);
    expect(audio.settings.raise.value, (toListen: false, toSpeak: false));
  });

  testWidgets('iOS has one row for both, and a device without an earpiece '
      'none', (tester) async {
    await pump(tester, platform: SoundPlatform.ios);
    expect(find.byKey(CueSettingsSection.raiseToListenKey), findsOneWidget);
    expect(find.byKey(CueSettingsSection.raiseToSpeakKey), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pump(tester, hasEar: false);
    expect(find.byKey(CueSettingsSection.raiseToListenKey), findsNothing);
    expect(find.byKey(CueSettingsSection.raiseToSpeakKey), findsNothing);
  });

  testWidgets('a device without haptics has no switch for them', (
    tester,
  ) async {
    await pump(tester, vibrates: false);

    expect(find.byKey(CueSettingsSection.soundsKey), findsOneWidget);
    expect(find.byKey(CueSettingsSection.hapticsKey), findsNothing);
    expect(find.byKey(CueSettingsSection.vibrationKey), findsNothing);
  });
}
