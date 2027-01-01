import 'package:chat_ui/src/record/chat_record_focus_policy.dart';
import 'package:chat_ui/src/record/record_live_text_policy.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';

/// What slow mode holds in a chat that is recorded in.
enum ChatRecordSlowMode {
  /// A recording may start; its send waits in the preview.
  holdsSend,

  /// No recording starts either.
  holdsStart,
}

/// What a platform decides about recording in a chat, beside the session's
/// own policy: the gesture, the text field's focus and the keyboard, what slow
/// mode holds, who hears that the user records, what is shown of a recording
/// that is written down, and what each step of a recording plays.
///
/// A plain value to start from: replace a part with [copyWith], or write
/// another.
///
/// | | Android | iOS | Desktop | Web |
/// | --- | --- | --- | --- | --- |
/// | [slowMode] | the send | the send | the start | the start |
/// | [sendsActivity] | yes | yes | yes | no |
/// | [sendGuard] | 500 ms | 400 ms | 400 ms | 400 ms |
/// | [asksOnPressOutside] | no | no | no | yes |
/// | [hintsUnder] | 100 ms | none | none | none |
/// | [showsBeforeAccess] | no | no | no | no |
@immutable
final class ChatRecordPolicy {
  /// Creates a policy.
  const ChatRecordPolicy({
    required this.gesture,
    this.focus = ChatRecordFocusPolicy.ios,
    this.liveText = RecordLiveTextPolicy.android,
    this.slowMode = ChatRecordSlowMode.holdsSend,
    this.sendsActivity = true,
    this.sendGuard = const Duration(milliseconds: 400),
    this.deniedRepeatWindow = ChromeHintTiming.controlHint,
    this.asksOnPressOutside = false,
    this.hintsUnder,
    this.showsBeforeAccess = false,
    this.moments = standardMoments,
  });

  /// The preset of [platform].
  static ChatRecordPolicy of(SoundPlatform platform) => switch (platform) {
    SoundPlatform.android => android,
    SoundPlatform.ios => ios,
    SoundPlatform.desktop => desktop,
    SoundPlatform.web => web,
  };

  /// Android's.
  static const ChatRecordPolicy android = ChatRecordPolicy(
    gesture: RecordGesturePolicies.android,
    focus: ChatRecordFocusPolicy.android,
    liveText: RecordLiveTextPolicy.android,
    sendGuard: Duration(milliseconds: 500),
    hintsUnder: Duration(milliseconds: 100),
  );

  /// iOS's.
  static const ChatRecordPolicy ios = ChatRecordPolicy(
    gesture: RecordGesturePolicies.ios,
    focus: ChatRecordFocusPolicy.ios,
    liveText: RecordLiveTextPolicy.ios,
  );

  /// The desktop's.
  static const ChatRecordPolicy desktop = ChatRecordPolicy(
    gesture: RecordGesturePolicies.desktop,
    focus: ChatRecordFocusPolicy.desktop,
    liveText: RecordLiveTextPolicy.desktop,
    slowMode: ChatRecordSlowMode.holdsStart,
  );

  /// The browser's, on any device.
  static const ChatRecordPolicy web = ChatRecordPolicy(
    gesture: RecordGesturePolicies.web,
    focus: ChatRecordFocusPolicy.web,
    liveText: RecordLiveTextPolicy.web,
    slowMode: ChatRecordSlowMode.holdsStart,
    sendsActivity: false,
    asksOnPressOutside: true,
  );

  /// The moment each cue of a session is.
  ///
  /// A raised start is a start: its tone is played by the session before the
  /// microphone opens, so naming it again would record it. Both ways to
  /// stand still are the pause into the preview.
  static const Map<RecordCue, ChromeMoment> standardMoments = {
    RecordCue.started: ChromeMoment.recordStarted,
    RecordCue.raised: ChromeMoment.recordStarted,
    RecordCue.locked: ChromeMoment.recordLocked,
    RecordCue.paused: ChromeMoment.recordPaused,
    RecordCue.resumed: ChromeMoment.recordResumed,
    RecordCue.stopped: ChromeMoment.recordPaused,
    RecordCue.sent: ChromeMoment.recordSent,
    RecordCue.cancelled: ChromeMoment.recordCancelled,
    RecordCue.previewDeleted: ChromeMoment.recordPreviewDeleted,
    RecordCue.tooShort: ChromeMoment.recordTooShort,
    RecordCue.refused: ChromeMoment.recordRefused,
    RecordCue.kindSwitched: ChromeMoment.recordKindSwitched,
  };

  /// How presses, slides and keys become the session's intents.
  final RecordGesturePolicy gesture;

  /// What a recording does with the text field's focus and the keyboard.
  final ChatRecordFocusPolicy focus;

  /// What is shown of a recording that is written down.
  final RecordLiveTextPolicy liveText;

  /// What slow mode holds.
  final ChatRecordSlowMode slowMode;

  /// Whether the chat hears that the user records.
  final bool sendsActivity;

  /// A press of the button this soon after one that sent gives nothing, so a
  /// burst of taps on send neither records again nor switches the kind.
  final Duration sendGuard;

  /// An attempt denied this soon after the same one is reported as repeated:
  /// the host's notice of the first is still up.
  final Duration deniedRepeatWindow;

  /// Whether a press on the chat beside a recording asks whether to throw the
  /// recording away. `ChatRecordOutside` around the chat's page takes those
  /// presses; without it nothing is asked.
  final bool asksOnPressOutside;

  /// One let go too early to keep, with less than this recorded, was meant as
  /// a tap: the hint to hold is shown. Null for none.
  final Duration? hintsUnder;

  /// Whether a recording that starts may be drawn before the microphone and
  /// the camera are sure to be allowed.
  ///
  /// Without it nothing is drawn until the start is at
  /// [RecordStartStep.opening], so that the control is never under the
  /// system's question and never flashes up before it. A session that does
  /// not tell its steps shows it once it records. A host that has asked long
  /// before may turn it on.
  final bool showsBeforeAccess;

  /// The moment each cue of the session is; one left out plays nothing.
  final Map<RecordCue, ChromeMoment> moments;

  /// A copy with the given values replaced.
  ChatRecordPolicy copyWith({
    RecordGesturePolicy? gesture,
    ChatRecordFocusPolicy? focus,
    RecordLiveTextPolicy? liveText,
    ChatRecordSlowMode? slowMode,
    bool? sendsActivity,
    Duration? sendGuard,
    Duration? deniedRepeatWindow,
    bool? asksOnPressOutside,
    Duration? hintsUnder,
    bool? showsBeforeAccess,
    Map<RecordCue, ChromeMoment>? moments,
  }) => ChatRecordPolicy(
    gesture: gesture ?? this.gesture,
    focus: focus ?? this.focus,
    liveText: liveText ?? this.liveText,
    slowMode: slowMode ?? this.slowMode,
    sendsActivity: sendsActivity ?? this.sendsActivity,
    sendGuard: sendGuard ?? this.sendGuard,
    deniedRepeatWindow: deniedRepeatWindow ?? this.deniedRepeatWindow,
    asksOnPressOutside: asksOnPressOutside ?? this.asksOnPressOutside,
    hintsUnder: hintsUnder ?? this.hintsUnder,
    showsBeforeAccess: showsBeforeAccess ?? this.showsBeforeAccess,
    moments: moments ?? this.moments,
  );

  @override
  bool operator ==(Object other) =>
      other is ChatRecordPolicy &&
      other.gesture == gesture &&
      other.focus == focus &&
      other.liveText == liveText &&
      other.slowMode == slowMode &&
      other.sendsActivity == sendsActivity &&
      other.sendGuard == sendGuard &&
      other.deniedRepeatWindow == deniedRepeatWindow &&
      other.asksOnPressOutside == asksOnPressOutside &&
      other.hintsUnder == hintsUnder &&
      other.showsBeforeAccess == showsBeforeAccess &&
      mapEquals(other.moments, moments);

  @override
  int get hashCode => Object.hash(
    gesture,
    focus,
    liveText,
    slowMode,
    sendsActivity,
    sendGuard,
    deniedRepeatWindow,
    asksOnPressOutside,
    hintsUnder,
    showsBeforeAccess,
    Object.hashAllUnordered(moments.values),
  );
}
