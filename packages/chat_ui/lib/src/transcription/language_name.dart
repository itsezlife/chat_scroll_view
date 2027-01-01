import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// The name of a language in the host's strings.
abstract final class LanguageName {
  /// The name of [language] in the middle of a sentence; its tag where the host
  /// has none.
  static String of(MediaStrings strings, SpokenLanguage language) =>
      strings.languageName?.call(language.tag) ?? language.tag;

  /// The same where it stands by itself, with a capital.
  static String titleOf(MediaStrings strings, SpokenLanguage language) =>
      capitalised(of(strings, language));

  /// [words] with a capital.
  static String capitalised(String words) => switch (words.characters) {
    Characters(isEmpty: true) => words,
    final all => all.first.toUpperCase() + all.skip(1).toString(),
  };
}
