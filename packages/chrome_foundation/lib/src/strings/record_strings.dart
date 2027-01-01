import 'package:chrome_foundation/src/strings/record_speech_strings.dart';

/// Strings of the record control: what the composer's row says while a voice or
/// a round video is recorded, and the spoken names of its buttons.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation.
final class RecordStrings {
  /// Record strings with every member but [speech] given.
  const RecordStrings({
    required this.slideToCancel,
    required this.releaseToSend,
    required this.cancel,
    required this.pause,
    required this.resume,
    required this.recording,
    required this.voiceKind,
    required this.roundKind,
    required this.holdForVoice,
    required this.holdForRound,
    required this.holdForVoiceOnly,
    required this.holdForRoundOnly,
    required this.switchCamera,
    required this.flashOn,
    required this.flashOff,
    required this.delete,
    required this.trimStart,
    required this.trimEnd,
    required this.play,
    required this.slideToLock,
    required this.pauseHint,
    required this.viewOnce,
    required this.viewOnceHint,
    required this.viewOnceVoiceOn,
    required this.viewOnceRoundOn,
    required this.discardVoiceTitle,
    required this.discardVoiceText,
    required this.discardVoiceTakeText,
    required this.discardRoundTitle,
    required this.discardRoundText,
    required this.discardRoundTakeText,
    required this.discard,
    required this.goOn,
    required this.stopTitle,
    required this.stopText,
    required this.stop,
    required this.trimTitle,
    required this.trimText,
    required this.trimConfirm,
    required this.listening,
    required this.noWords,
    required this.sendAsText,
    this.speech,
  });

  /// Tells that a slide along the row cancels. Where it contains [cancel], the
  /// word stays in place and becomes the action as the recording locks.
  final String slideToCancel;

  /// Tells that letting go inside sends and outside cancels, for a control
  /// held with a mouse.
  final String releaseToSend;

  /// The action that throws the recording away.
  final String cancel;

  /// Spoken name of the button that pauses a locked recording.
  final String pause;

  /// Spoken name of the button that goes on with a paused one.
  final String resume;

  /// Spoken while recording, with the [time] recorded as it is shown.
  final String Function(String time) recording;

  /// Names a voice message where the kind to record is chosen.
  final String voiceKind;

  /// Names a round video there.
  final String roundKind;

  /// Told after a tap switched the button to voice: hold to record, tap to
  /// switch.
  final String holdForVoice;

  /// Told after a tap switched the button to round video.
  final String holdForRound;

  /// Told after a tap on a button that records voice alone.
  final String holdForVoiceOnly;

  /// Told after a tap on a button that records round videos alone.
  final String holdForRoundOnly;

  /// Spoken name of the button that changes the camera.
  final String switchCamera;

  /// Spoken name of the button that turns the light on.
  final String flashOn;

  /// Spoken name of the button that turns the light off.
  final String flashOff;

  /// Spoken name of the button that throws a recorded take away.
  final String delete;

  /// Spoken name of the handle where the kept part begins.
  final String trimStart;

  /// Spoken name of the handle where the kept part ends.
  final String trimEnd;

  /// Spoken name of the recorded take while it stands still: a tap plays it.
  final String play;

  /// Told beside the lock while the button is held.
  final String slideToLock;

  /// Told beside the pause once a recording is locked.
  final String pauseHint;

  /// Spoken name of the button that lets the recording be opened once.
  final String viewOnce;

  /// Told beside that button while it is off.
  final String viewOnceHint;

  /// Told once a voice message was set to be heard once.
  final String viewOnceVoiceOn;

  /// Told once a round video was set to be played once.
  final String viewOnceRoundOn;

  /// Asks whether to throw a voice message away.
  final String discardVoiceTitle;

  /// What that means while it is recorded.
  final String discardVoiceText;

  /// What that means once it is recorded and waits to be sent.
  final String discardVoiceTakeText;

  /// Asks whether to throw a round video away.
  final String discardRoundTitle;

  /// What that means while it is recorded.
  final String discardRoundText;

  /// What that means once it is recorded and waits to be sent.
  final String discardRoundTakeText;

  /// Throws it away.
  final String discard;

  /// Goes on with the recording instead.
  final String goOn;

  /// Asks whether to stop recording before the chat is left.
  final String stopTitle;

  /// Tells that the recording waits in the chat.
  final String stopText;

  /// Stops and keeps it.
  final String stop;

  /// Asks whether to go on after only a part was kept.
  final String trimTitle;

  /// What that means.
  final String trimText;

  /// Goes on.
  final String trimConfirm;

  /// Stands for the words of a recording that is written down, until the first
  /// is heard.
  final String listening;

  /// Tells that what is kept of a recording has no words.
  final String noWords;

  /// Spoken name of the button that sends the words in place of the voice.
  final String sendAsText;

  /// What is told and offered while the words are written down. Null in a host
  /// without that, and then the field says no more than [listening] and
  /// [noWords], and its actions have no names and are left out.
  final RecordSpeechStrings? speech;
}
