/// The line in place of a message whose media went once it was opened: in its
/// chat, in the chat list and in a notification.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation.
final class SpentMediaStrings {
  /// Strings with every member given.
  const SpentMediaStrings({
    required this.photo,
    required this.video,
    required this.voice,
    required this.round,
  });

  /// In place of a photo ("Photo has expired").
  final String photo;

  /// In place of a video.
  final String video;

  /// In place of a voice message ("Expired voice message").
  final String voice;

  /// In place of a round video.
  final String round;
}
