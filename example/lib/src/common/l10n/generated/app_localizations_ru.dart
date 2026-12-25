// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Chat Scroll View';

  @override
  String get settingsLanguageSection => 'Язык';

  @override
  String settingsLanguage(String language) {
    String _temp0 = intl.Intl.selectLogic(language, {
      'system': 'Как в системе',
      'russian': 'Русский',
      'english': 'English',
      'other': '$language',
    });
    return '$_temp0';
  }
}
