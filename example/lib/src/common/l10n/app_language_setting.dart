import 'dart:developer' as dev;
import 'dart:ui' show Locale;

import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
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

  /// The choice as the settings name it, a language in its own words.
  String label(AppLocalizations l10n) => l10n.settingsLanguage(name);
}

/// The user's language choice, kept on the device in the host's
/// [KeyValueStore] across launches (ADR 023: the host owns persistence).
///
/// The device's language until the user picks one. Created already loaded:
/// [language] answers at once, a [set] is reflected by it before its future
/// completes, and the future completes when the choice is saved.
///
/// The widget tree reads its texts from its context (`context.l10n`);
/// [localizations] are the same texts for what has no context: a system
/// notification, an upload's envelope.
final class AppLanguageSetting {
  AppLanguageSetting._(this._storage, {required AppLanguage language})
    : _language = ValueNotifier<AppLanguage>(language);

  /// The key-value namespace of the record.
  static const String namespace = 'app_settings';

  /// The key of the record.
  static const String key = 'language';

  /// The schema version of the record; a record of another version is
  /// ignored.
  static const int version = 1;

  final KeyValueStore _storage;
  final ValueNotifier<AppLanguage> _language;

  /// The user's choice. [set] changes it.
  ValueListenable<AppLanguage> get language => _language;

  /// The app's texts in the language on now, resolved as the widget tree
  /// resolves its own; read again for each text, since the choice and the
  /// device's language both change.
  AppLocalizations get localizations => lookupAppLocalizations(
    basicLocaleListResolution(switch (_language.value.locale) {
      final locale? => [locale],
      null => WidgetsBinding.instance.platformDispatcher.locales,
    }, AppLocalizations.supportedLocales),
  );

  /// Reads the choice from [storage]. A record that is missing, of another
  /// version or naming no language leaves the device's: a storage that
  /// cannot be reached must not change the language.
  static Future<AppLanguageSetting> load(KeyValueStore storage) async {
    var language = AppLanguage.system;
    try {
      final stored = await storage.read(namespace, key);
      if (stored != null && stored.version == version) {
        language =
            AppLanguage.values.asNameMap()[stored.value] ?? AppLanguage.system;
      }
    } on Object catch (error, stackTrace) {
      dev.log(
        'Reading the language setting failed',
        name: 'app_settings',
        error: error,
        stackTrace: stackTrace,
      );
    }
    return AppLanguageSetting._(storage, language: language);
  }

  /// Remembers [language] as the user's choice. Choosing what is already
  /// chosen changes and writes nothing.
  Future<void> set(AppLanguage language) {
    if (_language.value == language) return Future<void>.value();
    _language.value = language;
    return _storage.write(
      namespace,
      key,
      StoredValue(language.name, version: version),
    );
  }

  /// Releases the listeners.
  void dispose() => _language.dispose();
}
