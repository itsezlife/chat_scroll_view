/// What a photo or a video that goes after it is opened is called while it was
/// not: over its viewer, in the chat list and in a notification.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation.
final class VeiledMediaStrings {
  /// Strings with every member given.
  const VeiledMediaStrings({
    required this.photo,
    required this.video,
    required this.seconds,
  });

  /// A photo ("Self-destructing photo").
  final String photo;

  /// A video.
  final String video;

  /// How many seconds it stays, over its picture ("10s").
  final String Function(int seconds) seconds;
}
