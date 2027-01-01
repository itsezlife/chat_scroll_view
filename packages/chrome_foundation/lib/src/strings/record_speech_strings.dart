/// Strings of a recording that is written down while it is made: what the
/// field says in place of the words, and the names of the actions over it.
///
/// Supplied by the host as part of `RecordStrings`; this package ships no
/// translation. The languages are named by `MediaStrings.languageName`.
final class RecordSpeechStrings {
  /// Strings with every member given.
  const RecordSpeechStrings({
    required this.downloading,
    required this.downloadingShare,
    required this.modelMissing,
    required this.downloadModel,
    required this.lastWords,
    required this.skip,
    required this.language,
    required this.detecting,
    required this.detectLanguage,
    required this.settings,
    required this.send,
    required this.failed,
    required this.downloadFailed,
    required this.noModel,
    required this.languageUnknown,
    required this.languageNotSupported,
    required this.tooLong,
  });

  /// Stands for the words while what the language needs is fetched, with how
  /// many megabytes of how many are here.
  final String Function(int received, int total) downloading;

  /// The same with the share that is here, in percent.
  final String Function(int percent) downloadingShare;

  /// Stands for the words while nothing is fetched for the language until the
  /// user asks. The name is null where it is not known.
  final String Function(String? language) modelMissing;

  /// The button that asks for it.
  final String Function(String? language) downloadModel;

  /// Stands for the words while the last ones are still written.
  final String lastWords;

  /// The button that waits for them no longer.
  final String skip;

  /// Spoken name of the button that opens the languages, with the one that is
  /// spoken; null while it is not known.
  final String Function(String? language) language;

  /// Stands for the language until it is heard.
  final String detecting;

  /// The choice of no language: it is told from the sound.
  final String detectLanguage;

  /// Spoken name of the button that opens the settings of speech.
  final String settings;

  /// The button that sends the words at once, in place of the voice.
  final String send;

  /// Tells that the words could not be written down.
  final String failed;

  /// As [failed]: what the language needs did not arrive.
  final String downloadFailed;

  /// As [failed]: what the language needs is not on the device.
  final String Function(String? language) noModel;

  /// As [failed]: the language could not be told.
  final String languageUnknown;

  /// As [failed]: nothing here writes the language.
  final String Function(String? language) languageNotSupported;

  /// As [failed]: it is longer than what is written down.
  final String tooLong;
}
