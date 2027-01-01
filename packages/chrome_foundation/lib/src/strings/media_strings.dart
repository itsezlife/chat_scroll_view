/// Strings of a message's media: what a screen reader hears for each item
/// and a link preview card, and the words a file row shows.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation. Sizes, durations and progress are functions so a host can
/// apply its language's number and unit forms.
final class MediaStrings {
  /// Media strings; the members of voice messages and round
  /// videos may be left out, and then
  /// what they name is told as a file or not offered.
  const MediaStrings({
    required this.photoKind,
    required this.videoKind,
    required this.animationKind,
    required this.fileKind,
    required this.duration,
    required this.size,
    required this.downloadProgress,
    required this.downloadAction,
    required this.cancelDownloadAction,
    required this.optionsAction,
    required this.pagePreview,
    required this.fileProgress,
    required this.fileInfo,
    required this.fileDownload,
    required this.fileOpenWith,
    required this.fileCancel,
    this.voiceKind,
    this.speedAction,
    this.unlistened,
    this.transcribeAction,
    this.closeTranscriptAction,
    this.transcriptEmpty,
    this.transcriptFailed,
    this.transcriptTooLong,
    this.transcriptModelMissing,
    this.transcriptDownloadFailed,
    this.transcriptLanguageUnknown,
    this.transcriptLanguageNotSupported,
    this.transcriptDownloading,
    this.languageName,
    this.roundKind,
    this.scanSeconds,
  });

  /// A photo as a screen reader names it.
  final String photoKind;

  /// A video as a screen reader names it.
  final String videoKind;

  /// An animation (a GIF) as a screen reader names it.
  final String animationKind;

  /// A file, or any other item, as a screen reader names it.
  final String fileKind;

  /// A playback length, as spoken and as a badge shows it.
  final String Function(Duration duration) duration;

  /// A byte count, as spoken and as a file row shows it.
  final String Function(int bytes) size;

  /// A download's progress as spoken, 0 to 1, or null while it is not
  /// measured.
  final String Function(double? fraction) downloadProgress;

  /// The spoken action of an item's status control while it offers the
  /// download (the retry).
  final String downloadAction;

  /// The spoken action of an item's status control while it loads.
  final String cancelDownloadAction;

  /// The spoken action of an item's options affordance.
  final String optionsAction;

  /// What a link preview card's node starts with, before the page's title
  /// and text.
  final String pagePreview;

  /// A file row's info line while bytes arrive, from the two sizes already
  /// formatted by [size]: received, then total.
  final String Function(String received, String total) fileProgress;

  /// A file row's info line at rest, from the formatted size and the file's
  /// extension (upper case), either of which may be missing.
  final String Function(String? size, String? extension) fileInfo;

  /// A file row's link line while the file is not downloaded.
  final String fileDownload;

  /// A file row's link line once the file is downloaded.
  final String fileOpenWith;

  /// A file row's link line while the file downloads.
  final String fileCancel;

  /// A voice message as a screen reader names it; null names it a file.
  final String? voiceKind;

  /// The spoken action of a voice message's speed button, from the speed it
  /// plays at; null offers none.
  final String Function(double speed)? speedAction;

  /// What a screen reader hears of a voice message nobody heard yet; null
  /// says nothing.
  final String? unlistened;

  /// The spoken action of a transcribe button that makes or opens the
  /// transcript; null offers none.
  final String? transcribeAction;

  /// The spoken action of a transcribe button whose transcript is open;
  /// null offers none.
  final String? closeTranscriptAction;

  /// What stands in place of a transcript in which nothing was recognised;
  /// null shows none.
  final String? transcriptEmpty;

  /// What stands in place of a transcript that could not be made, where the
  /// platform says so in the row; null shows nothing.
  final String? transcriptFailed;

  /// As [transcriptFailed], for a recording too long to transcribe; null is
  /// [transcriptFailed].
  final String? transcriptTooLong;

  /// As [transcriptFailed], for a language whose model is not on the device,
  /// by its [languageName] where that is known; null is [transcriptFailed].
  final String Function(String? language)? transcriptModelMissing;

  /// As [transcriptFailed], for a model that did not arrive; null is
  /// [transcriptFailed].
  final String? transcriptDownloadFailed;

  /// As [transcriptFailed], for a recording whose language could not be told;
  /// null is [transcriptFailed].
  final String? transcriptLanguageUnknown;

  /// As [transcriptFailed], for a language no model writes, by its
  /// [languageName] where that is known; null is [transcriptFailed].
  final String Function(String? language)? transcriptLanguageNotSupported;

  /// What stands in place of a transcript while its model arrives, from the
  /// language's [languageName] where that is known and the two sizes already
  /// formatted by [size]; null shows nothing there.
  final String Function(String? language, String received, String total)?
  transcriptDownloading;

  /// A spoken language by its tag (`en`, `pt-BR`), as it stands in a sentence
  /// of these strings; null for one without a name here.
  final String? Function(String tag)? languageName;

  /// A round video message as a screen reader names it; null names it a
  /// video.
  final String? roundKind;

  /// How far a held side of a round video has run it, in whole seconds, as
  /// it stands on the picture; null shows no time there.
  final String Function(int seconds)? scanSeconds;
}
