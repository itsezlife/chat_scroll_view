import 'dart:ui' show Locale;

import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/storage/setting_codecs.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:flutter/widgets.dart'
    show WidgetsBinding, basicLocaleListResolution;

/// The language the user reads the app in.
enum AppLanguage {
  /// The device's language, or English when the app does not speak it.
  system(null),

  /// Russian.
  russian(Locale('ru')),

  /// English.
  english(Locale('en'));

  const AppLanguage(this.locale);

  /// The locale this language fixes; null to follow the device.
  final Locale? locale;

  /// The user's language setting: the device's until the user picks one.
  static const SettingDeclaration<AppLanguage> setting = SettingDeclaration(
    namespace: 'app_settings',
    key: 'language',
    codec: EnumNameCodec(AppLanguage.values),
    fallback: AppLanguage.system,
  );

  /// The choice as the settings name it, a language in its own words.
  String label(AppLocalizations l10n) => l10n.settingsLanguage(name);

  /// The app's texts in this language, resolved as the widget tree resolves
  /// its own, for what has no context (the tree reads `context.l10n`): a
  /// system notification, an upload's envelope. Read again for each text,
  /// since the device's language changes under [system].
  AppLocalizations get localizations => lookupAppLocalizations(
    basicLocaleListResolution(switch (locale) {
      final locale? => [locale],
      null => WidgetsBinding.instance.platformDispatcher.locales,
    }, AppLocalizations.supportedLocales),
  );
}
