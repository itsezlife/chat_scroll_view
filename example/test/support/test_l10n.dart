import 'package:chat_scroll_view_example/src/common/l10n/chrome_strings_l10n.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeStrings;
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

/// The app's texts for tests without the app's own tree.
///
/// A test runs in English unless it sets a locale, so a widget resolving its
/// texts from the tree and a controller given [en] speak the same language.
/// A test's app names `AppLocalizations.localizationsDelegates` and
/// `supportedLocales`.
abstract final class TestL10n {
  /// The English texts.
  static final AppLocalizations en = lookupAppLocalizations(const Locale('en'));

  /// The Russian texts.
  static final AppLocalizations ru = lookupAppLocalizations(const Locale('ru'));

  /// The chrome packages' table in English.
  static final ChromeStrings chrome = ChromeStringsL10n.of(en);

  /// The device of [tester] speaks Russian until the test ends.
  static void speakRussian(WidgetTester tester) {
    tester.platformDispatcher.localesTestValue = const [Locale('ru')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  }
}
