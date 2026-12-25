// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Chat Scroll View';

  @override
  String get settingsLanguageSection => 'Language';

  @override
  String settingsLanguage(String language) {
    String _temp0 = intl.Intl.selectLogic(language, {
      'system': 'System',
      'russian': 'Русский',
      'english': 'English',
      'other': '$language',
    });
    return '$_temp0';
  }
}
