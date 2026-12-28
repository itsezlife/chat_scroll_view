import 'package:chrome_foundation/src/strings/spent_media_strings.dart';
import 'package:chrome_foundation/src/strings/veiled_media_strings.dart';

/// Strings of a message that is opened once: what its surface says, what it
/// asks before it closes, why it does not open, and the line in place of one
/// that opens on another device only.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation.
final class ViewOnceStrings {
  /// Strings with every member given.
  const ViewOnceStrings({
    required this.voiceHint,
    required this.roundHint,
    required this.photoHint,
    required this.videoHint,
    required this.sentVoiceHint,
    required this.sentRoundHint,
    required this.sentPhotoHint,
    required this.sentVideoHint,
    required this.close,
    required this.closeAndDelete,
    required this.closeVoiceTitle,
    required this.closeVoiceText,
    required this.closeRoundTitle,
    required this.closeRoundText,
    required this.goOn,
    required this.delete,
    required this.soundOff,
    required this.screenRecorded,
    required this.voiceElsewhere,
    required this.roundElsewhere,
    required this.photoElsewhere,
    required this.videoElsewhere,
    required this.veiled,
    required this.spent,
  });

  /// Tells that a voice message can be played once.
  final String voiceHint;

  /// The same of a round video.
  final String roundHint;

  /// The same of a photo.
  final String photoHint;

  /// The same of a video.
  final String videoHint;

  /// Tells that a voice message the user sent goes once its receiver, by
  /// name, plays it.
  final String Function(String name) sentVoiceHint;

  /// The same of a round video.
  final String Function(String name) sentRoundHint;

  /// The same of a photo.
  final String Function(String name) sentPhotoHint;

  /// The same of a video.
  final String Function(String name) sentVideoHint;

  /// Closes the surface of a message the user sent.
  final String close;

  /// Closes the surface of a message the user got; its content goes with it.
  final String closeAndDelete;

  /// The question's title before a voice message is closed.
  final String closeVoiceTitle;

  /// The question itself.
  final String closeVoiceText;

  /// The question's title before a round video is closed.
  final String closeRoundTitle;

  /// The question itself.
  final String closeRoundText;

  /// Goes on playing.
  final String goOn;

  /// Closes it and lets it go.
  final String delete;

  /// It does not open while the device's sound is off.
  final String soundOff;

  /// It does not open while the screen is being recorded.
  final String screenRecorded;

  /// In place of a voice message somebody, by name, sent, where it cannot be
  /// played.
  final String Function(String name) voiceElsewhere;

  /// The same of a round video.
  final String Function(String name) roundElsewhere;

  /// The same of a photo.
  final String Function(String name) photoElsewhere;

  /// The same of a video.
  final String Function(String name) videoElsewhere;

  /// What a photo or a video is called over its viewer.
  final VeiledMediaStrings veiled;

  /// The row of a message whose content is gone.
  final SpentMediaStrings spent;
}
