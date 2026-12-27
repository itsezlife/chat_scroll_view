/// Strings of the control that says how long a photo or a video to send stays
/// after it is opened: its menu, and what it tells after a choice.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation.
final class AttachTimerStrings {
  /// Strings with every member given.
  const AttachTimerStrings({
    required this.about,
    required this.once,
    required this.seconds,
    required this.never,
    required this.custom,
    required this.customSeconds,
    required this.photoOnce,
    required this.videoOnce,
    required this.photoSeconds,
    required this.videoSeconds,
    required this.photoKept,
    required this.videoKept,
  });

  /// What the menu asks ("Choose how long the media is kept after opening.").
  final String about;

  /// It goes after one view ("View once").
  final String once;

  /// It goes so many seconds after it is opened ("10 seconds").
  final String Function(int seconds) seconds;

  /// It stays ("Do not delete").
  final String never;

  /// Asks for a time of the user's own ("Custom time...").
  final String custom;

  /// The same, once it has one ("Custom time (12 s)").
  final String Function(int seconds) customSeconds;

  /// Tells that a photo now goes after one view.
  final String photoOnce;

  /// The same of a video.
  final String videoOnce;

  /// Tells that a photo now goes so many seconds after it is opened.
  final String Function(int seconds) photoSeconds;

  /// The same of a video.
  final String Function(int seconds) videoSeconds;

  /// Tells that a photo now stays.
  final String photoKept;

  /// The same of a video.
  final String videoKept;
}
