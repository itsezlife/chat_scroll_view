/// Strings of choosing the sound of notices, and of making a tone of an audio
/// file.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation.
final class SoundPickerStrings {
  /// Sound picker strings with every member given.
  const SoundPickerStrings({
    required this.title,
    required this.back,
    required this.close,
    required this.save,
    required this.cancel,
    required this.choose,
    required this.ownTones,
    required this.appTones,
    required this.systemTones,
    required this.none,
    required this.standard,
    required this.upload,
    required this.uploadHint,
    required this.saveHint,
    required this.volume,
    required this.listFailed,
    required this.retryList,
    required this.delete,
    required this.share,
    required this.selected,
    required this.deleteTitle,
    required this.deleteText,
    required this.wrongType,
    required this.tooLarge,
    required this.tooLong,
    required this.tooMany,
    required this.addFailed,
    required this.removeFailed,
    required this.saveForNotices,
    required this.saved,
    required this.savedHint,
  });

  /// Over the list, where the host names no other.
  final String title;

  /// Leaves the picker.
  final String back;

  /// Leaves the picker, where that is not going back.
  final String close;

  /// Keeps the choice and leaves.
  final String save;

  /// Leaves with the choice as it was.
  final String cancel;

  /// Over a list that is not in sections.
  final String choose;

  /// Over the tones the user added.
  final String ownTones;

  /// Over the app's own tones.
  final String appTones;

  /// Over the device's tones.
  final String systemTones;

  /// No sound at all.
  final String none;

  /// The default sound.
  final String standard;

  /// Adds a tone from a file.
  final String upload;

  /// Under the user's tones: how else one is added.
  final String uploadHint;

  /// The same where a message's menu is opened by a pointer.
  final String saveHint;

  /// How loud notices sound.
  final String volume;

  /// The tones could not be loaded.
  final String listFailed;

  /// Loads them again.
  final String retryList;

  /// Deletes a tone.
  final String delete;

  /// Gives the files of tones to another app.
  final String share;

  /// How many tones are selected.
  final String Function(int count) selected;

  /// Asks whether to delete that many tones.
  final String Function(int count) deleteTitle;

  /// Says what goes: the tone of [deleteTitle], or null for several.
  final String Function(String? name) deleteText;

  /// A file is of a type that cannot be a tone.
  final String wrongType;

  /// A file has more than that many bytes.
  final String Function(int bytes) tooLarge;

  /// A file sounds longer than that.
  final String Function(Duration longest) tooLong;

  /// The user has as many tones as they may.
  final String Function(int most) tooMany;

  /// A file could not be made a tone now.
  final String addFailed;

  /// A tone could not be deleted now.
  final String removeFailed;

  /// Makes a tone of a message's audio.
  final String saveForNotices;

  /// That is done.
  final String saved;

  /// Below [saved]: where the tone is now.
  final String savedHint;
}
