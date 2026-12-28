/// Choosing the sound of a kind of chats from the notification settings.
///
/// **Seam:** `NotificationSettingsSections` with `NoticeSoundPickers` over the
/// fake tone catalogue.
library;

import 'package:bulletins/bulletins.dart';
import 'package:chat_scroll_view_example/src/common/l10n/chrome_strings_l10n.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations_en.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_surface_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/notice_previews.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notice_sound_pickers.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/widget/notification_settings_section.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_cues/testing.dart';

const NoticeTone _bell = NoticeTone(
  id: NoticeToneId('bell'),
  title: 'Bell',
  origin: NoticeToneOrigin.system,
);

void main() {
  late NotificationSettingsStore store;
  late FakeSamplePlayer player;

  Future<void> pump(
    WidgetTester tester, {
    SoundPlatform platform = SoundPlatform.android,
    ToneFilePicker? pickFile,
  }) async {
    store = (await tester.runAsync(
      () => NotificationSettingsStore.load(
        FakeKeyValueStore(),
        account: AccountCacheOwner.demo,
        defaults: NotificationPolicy.android.defaults,
      ),
    ))!;
    addTearDown(store.dispose);
    player = FakeSamplePlayer();
    final pickers = NoticeSoundPickers(
      settings: store,
      tones: FakeToneCatalog(known: const [_bell]),
      previews: NoticePreviews(player: player),
      platform: platform,
      pickFile: pickFile,
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeStringsScope(
            strings: ChromeStringsL10n.of(AppLocalizationsEn()),
            child: ChatSurfaceBulletins.scope(
              surfaces: BulletinSurfaces(),
              child: child!,
            ),
          ),
        ),
        home: Material(
          child: ChromeTextRoot(
            child: ListView(
              children: [
                NotificationSettingsSections(
                  store: store,
                  policy: NotificationPolicy.android,
                  sounds: pickers,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(NotificationSettingsSections.kindKey(ChatKind.group)),
    );
    await tester.pumpAndSettle();
  }

  final row = find.byKey(NotificationSettingsSections.soundKey);
  final picker = find.byType(SoundPickerSurface);
  final bell = find.byKey(
    SoundPickerSurface.rowKey(const NoticeSound.tone(NoticeToneId('bell'))),
  );

  Future<void> open(WidgetTester tester) async {
    // Two taps in one frame open one.
    tester
          .widget<SettingsRow>(
            find.descendant(of: row, matching: find.byType(SettingsRow)),
          )
          .onTap!
      ..call()
      ..call();
    await tester.pumpAndSettle();
  }

  testWidgets('a kind\'s sound is chosen, heard and named on its row', (
    tester,
  ) async {
    await pump(tester);
    expect(
      find.descendant(of: row, matching: find.text('Default')),
      findsOneWidget,
    );

    await open(tester);
    expect(picker, findsOneWidget);
    expect(
      find.descendant(of: picker, matching: find.text('Groups')),
      findsOneWidget,
    );
    expectChromeText(tester, within: picker);

    await tester.tap(bell);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(SoundPickerSurface.rowKey(const NoticeSound.standard())),
    );
    await tester.pumpAndSettle();
    expect(player.sounding, hasLength(1));
    await tester.tap(bell);
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(picker, findsNothing);
    expect(player.sounding, isEmpty);
    expect(
      store.value.value.sounds.forKind(ChatKind.group),
      const NoticeSound.tone(NoticeToneId('bell')),
    );
    expect(
      find.descendant(of: row, matching: find.text('Bell')),
      findsOneWidget,
    );
  });

  testWidgets('a file that can be no tone is refused in words on the picker', (
    tester,
  ) async {
    await pump(
      tester,
      pickFile: () async => ToneCandidate(
        file: Uri.file('/music/film.mp3'),
        name: 'film.mp3',
        bytes: 900 * 1024 * 1024,
        length: null,
      ),
    );
    await open(tester);

    await tester.tap(find.byKey(SoundPickerSurface.uploadKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('The file is too large'), findsOneWidget);
    expect(picker, findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 1));
  });

  testWidgets('on a desktop the choice has a volume and is saved by its '
      'button', (tester) async {
    await pump(tester, platform: SoundPlatform.desktop);
    await open(tester);

    await tester.tap(bell);
    await tester.pumpAndSettle();
    expect(find.text('Volume'), findsOneWidget);
    expect(
      store.value.value.sounds.forKind(ChatKind.group),
      const NoticeSound.standard(),
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(picker, findsNothing);
    expect(
      store.value.value.sounds.forKind(ChatKind.group),
      const NoticeSound.tone(NoticeToneId('bell')),
    );
  });
}
