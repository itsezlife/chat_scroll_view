import 'dart:io';

import 'package:chat_scroll_view_example/src/common/l10n/chrome_strings_l10n.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations_en.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/notice_previews.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/tone_catalog_device.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notice_sound_pickers.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

/// An Android device's own notification tones: they stand in the sound
/// picker, and the file of one comes to where the app's player can read it,
/// and has a name the system can play.
///
/// Nothing is heard: the previews have no player.
///
/// `flutter test integration_test/notice_tones_test.dart -d <device-id>`
///
/// **It takes the installed app's place, and the app's data with it.** Run it
/// only when that data may go. It has not run yet.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets("the device's tones are in the picker", (tester) async {
    final ports = SoundPorts.device();
    final storage = FakeKeyValueStore();
    final tones = ToneCatalog$Device(
      rules: ToneRules.android,
      account: AccountCacheOwner.demo,
      storage: storage,
      files: ports.toneFiles(),
      system: ports.systemTones,
    );
    addTearDown(tones.dispose);
    await tones.load();
    final own = [
      for (final tone in tones.tones.value)
        if (tone.origin == NoticeToneOrigin.system) tone,
    ];
    expect(own, isNotEmpty);

    final settings = await NotificationSettingsStore.load(
      storage,
      account: AccountCacheOwner.demo,
      defaults: NotificationPolicy.android.defaults,
    );
    addTearDown(settings.dispose);
    final pickers = NoticeSoundPickers(
      settings: settings,
      tones: tones,
      previews: NoticePreviews(player: null),
      platform: SoundPlatform.android,
    );
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeStringsScope(
            strings: ChromeStringsL10n.of(AppLocalizationsEn()),
            child: child!,
          ),
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => pickers.open(
              context,
              const SoundPickerScope.kind(ChatKind.direct),
              name: '',
            ),
            child: const SizedBox.square(dimension: 100),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();
    expect(find.text(own.first.title), findsWidgets);

    // Asked for once, it comes a moment later.
    var file = await tones.resolve(own.first.id);
    for (var i = 0; i < 50 && file is! ToneFile$Ready; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      file = await tones.resolve(own.first.id);
    }
    expect(file, isA<ToneFile$Ready>());
    expect(
      File.fromUri((file as ToneFile$Ready).uri).lengthSync(),
      greaterThan(0),
    );
    expect(
      (await tones.systemUriOf(own.first.id))?.scheme,
      'content',
      reason: 'a channel plays it in a process of the system',
    );
  }, skip: !Platform.isAndroid);
}
