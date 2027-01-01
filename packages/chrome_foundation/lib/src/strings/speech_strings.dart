/// Strings of the speech settings and of the text about their privacy.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation. The languages are named by `MediaStrings.languageName`.
final class SpeechStrings {
  /// Speech strings with every member but [variantName] given.
  const SpeechStrings({
    required this.title,
    required this.learnMore,
    required this.privateTitle,
    required this.privateText,
    required this.serverTitle,
    required this.serverText,
    required this.liveText,
    required this.liveTextHint,
    required this.languagesTitle,
    required this.languagesHint,
    required this.detectLanguage,
    required this.detectLanguageHint,
    required this.waiting,
    required this.unpacking,
    required this.ready,
    required this.download,
    required this.pause,
    required this.resume,
    required this.update,
    required this.retry,
    required this.more,
    required this.variants,
    required this.looking,
    required this.listFailed,
    required this.unavailable,
    required this.delete,
    required this.deleteAll,
    required this.deleteAllTitle,
    required this.cancel,
    required this.placeTitle,
    required this.onDevice,
    required this.onServer,
    required this.placeHint,
    required this.privacyTitle,
    required this.privacyServerTitle,
    required this.privacyDone,
    required this.pointDeviceTitle,
    required this.pointDeviceText,
    required this.pointServerTitle,
    required this.pointServerText,
    required this.pointPublicModelsTitle,
    required this.pointPublicModelsText,
    required this.pointHostModelsTitle,
    required this.pointHostModelsText,
    required this.pointChoiceTitle,
    required this.pointChoiceText,
    required this.downloading,
    required this.paused,
    required this.outdated,
    required this.failed,
    required this.languageReady,
    required this.deleteTitle,
    required this.deleteText,
    required this.deleteAllText,
    required this.names,
    this.variantName,
  });

  /// Over the whole of the settings.
  final String title;

  /// Opens the text about privacy.
  final String learnMore;

  /// What becomes of speech, where none of it leaves the device.
  final String privateTitle;

  /// The same in a few more words.
  final String privateText;

  /// What becomes of speech, where a server may hear recordings.
  final String serverTitle;

  /// The same in a few more words.
  final String serverText;

  /// The switch of writing a recording down while it is made.
  final String liveText;

  /// What [liveText] does.
  final String liveTextHint;

  /// Over the languages.
  final String languagesTitle;

  /// Under the languages.
  final String languagesHint;

  /// The choice of no language: it is told from the sound.
  final String detectLanguage;

  /// What [detectLanguage] does.
  final String detectLanguageHint;

  /// The model of a language was asked for and nothing of it is here.
  final String waiting;

  /// It has arrived and is made ready.
  final String unpacking;

  /// It is here.
  final String ready;

  /// Fetches it.
  final String download;

  /// Stops fetching it for now.
  final String pause;

  /// Goes on fetching it.
  final String resume;

  /// Fetches the newer one.
  final String update;

  /// Tries again what did not arrive.
  final String retry;

  /// Opens what else can be done with a language.
  final String more;

  /// Over the ways a language can be written.
  final String variants;

  /// There is no list of languages yet.
  final String looking;

  /// The list did not arrive.
  final String listFailed;

  /// Speech cannot be written down here.
  final String unavailable;

  /// Deletes a language.
  final String delete;

  /// Deletes every language.
  final String deleteAll;

  /// Asks whether to.
  final String deleteAllTitle;

  /// Leaves it as it is.
  final String cancel;

  /// Over the choice between the device and a server.
  final String placeTitle;

  /// Recordings are heard on the device.
  final String onDevice;

  /// They are heard by a server.
  final String onServer;

  /// Under that choice.
  final String placeHint;

  /// Over the text about privacy, where nothing leaves the device.
  final String privacyTitle;

  /// The same where a server may hear recordings.
  final String privacyServerTitle;

  /// Closes that text.
  final String privacyDone;

  /// Speech is written down here.
  final String pointDeviceTitle;

  /// The same in full.
  final String pointDeviceText;

  /// A server may hear recordings.
  final String pointServerTitle;

  /// The same in full.
  final String pointServerText;

  /// The models come from Hugging Face.
  final String pointPublicModelsTitle;

  /// The same in full.
  final String pointPublicModelsText;

  /// The models come from the app's own server.
  final String pointHostModelsTitle;

  /// The same in full.
  final String pointHostModelsText;

  /// The user decides what is kept.
  final String pointChoiceTitle;

  /// The same in full.
  final String pointChoiceText;

  /// It is being fetched: [received] of [total], both already formatted.
  final String Function(String received, String total) downloading;

  /// A part of it is here and waits.
  final String Function(String received, String total) paused;

  /// It is here, and a newer one of [size] is there.
  final String Function(String size) outdated;

  /// Its [size] did not arrive.
  final String Function(String size) failed;

  /// Spoken when [language] has arrived.
  final String Function(String language) languageReady;

  /// Asks whether to delete [language].
  final String Function(String language) deleteTitle;

  /// What goes along: [others], already a list; null when nothing does.
  final String Function(String? others) deleteText;

  /// What goes: [languages], already a list.
  final String Function(String languages) deleteAllText;

  /// A list of [names], and how many [more] there are without one.
  final String Function(List<String> names, int more) names;

  /// A way to write a language, by its tag (`uz-Cyrl`); null for one without
  /// a name here, which is shown by the language's.
  final String? Function(String tag)? variantName;
}
