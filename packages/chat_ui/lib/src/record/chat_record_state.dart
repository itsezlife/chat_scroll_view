import 'package:chat_capabilities/chat_capabilities.dart' show DenialReason;
import 'package:chat_ui/src/record/chat_record_focus_policy.dart'
    show ChatRecordEnding;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';

/// What takes the place of a chat's input row while it is recorded in.
enum ChatRecordPanel {
  /// Nothing: the row is the text's.
  none,

  /// A recording or a dictation, under way or standing still.
  recording,

  /// The recorded take, to be heard, cut and sent.
  preview,
}

/// What a chat's record control shows: where the chat's own recording is and
/// how far the press on the button has slid.
@immutable
final class ChatRecordState {
  /// Creates a state.
  const ChatRecordState({
    this.phase = const RecordPhase.idle(),
    this.progress = const RecordGestureProgress(),
    this.isPressed = false,
    this.panel = ChatRecordPanel.none,
    this.canSwitchKind = false,
    this.denial,
    this.dictation = RecordDictationOffer.none,
    this.isElsewhere = false,
    this.isLocked = false,
    this.wasTooShort = false,
    this.ending,
    this.showsStart = false,
  });

  /// Where the chat's recording is; idle while the session records for
  /// another owner. Never refused: a refusal is told, not shown.
  final RecordPhase phase;

  /// How far the slide is. It stays where the press ended until the next one,
  /// for a leaving animation to start from.
  final RecordGestureProgress progress;

  /// Whether the button is pressed and the press still counts.
  final bool isPressed;

  /// What fills the composer's panel slot. A recording that only starts has
  /// no panel yet, so a permission prompt or a refusal never flashes one; one
  /// that is being handed over keeps the panel it had.
  final ChatRecordPanel panel;

  /// Whether there is another kind and the user may send it. A tap switches to
  /// it only while nothing is recorded: [offersKindSwitch].
  final bool canSwitchKind;

  /// Why the user may not send what the button records now; null when they
  /// may, and where the button dictates in place of a forbidden voice. Slow mode is not told here.
  final DenialReason? denial;

  /// What the button does of dictation, by the session's `RecordSpeech` and
  /// the user's rights: nothing, a slide of the held voice, or a press in place
  /// of a voice that may not be sent.
  final RecordDictationOffer dictation;

  /// Whether the session is busy with another owner's recording: the button
  /// gives nothing meanwhile.
  final bool isElsewhere;

  /// Whether the recording goes on without the press, or will as soon as it
  /// has started.
  final bool isLocked;

  /// Whether the last recording here was let go before it was long enough to
  /// keep, so that it ended as if it had never begun. Until the next begins.
  final bool wasTooShort;

  /// How the last recording here ended. Null before the first, from when the
  /// next begins, and for one the chat was left with.
  final ChatRecordEnding? ending;

  /// Whether a recording that only starts may be drawn already: nothing asks
  /// the user for the microphone or the camera any more, by
  /// `ChatRecordPolicy.showsBeforeAccess`. False in every other phase.
  final bool showsStart;

  /// What is recorded, or would be next.
  RecordKind get kind => phase.kind;

  /// What the camera of a round video can do, as soon as it is known: while it
  /// starts already, where the session tells it then. Its buttons may be drawn
  /// from then on; they do something only while [isRecording]. Null for a
  /// voice, and without a recording.
  RecordCamera? get camera => switch (phase) {
    RecordPhase$Starting(:final camera) => camera,
    RecordPhase$RecordingHeld(:final recording) ||
    RecordPhase$RecordingLocked(:final recording) ||
    RecordPhase$Paused(:final recording) => recording.camera,
    RecordPhase() => null,
  };

  /// Whether the kind can be switched now: there is another one, and nothing is
  /// recorded here or for another chat.
  bool get offersKindSwitch =>
      canSwitchKind && !isElsewhere && phase is RecordPhase$Idle;

  /// Whether the button is there only to say no: neither this kind nor
  /// another may be sent.
  bool get isForbidden => denial != null && !canSwitchKind;

  /// Whether a voice or a round video is recorded for this chat now; a
  /// dictation is not one.
  bool get isRecording => switch (phase) {
    RecordPhase$RecordingHeld() || RecordPhase$RecordingLocked() => true,
    RecordPhase() => false,
  };

  @override
  bool operator ==(Object other) =>
      other is ChatRecordState &&
      other.phase == phase &&
      other.progress == progress &&
      other.isPressed == isPressed &&
      other.panel == panel &&
      other.canSwitchKind == canSwitchKind &&
      other.denial == denial &&
      other.dictation == dictation &&
      other.isElsewhere == isElsewhere &&
      other.isLocked == isLocked &&
      other.wasTooShort == wasTooShort &&
      other.ending == ending &&
      other.showsStart == showsStart;

  @override
  int get hashCode => Object.hash(
    phase,
    progress,
    isPressed,
    panel,
    canSwitchKind,
    denial,
    dictation,
    isElsewhere,
    isLocked,
    wasTooShort,
    ending,
    showsStart,
  );

  @override
  String toString() =>
      'ChatRecordState($phase, $progress, pressed: $isPressed, '
      '${panel.name}, denial: $denial, elsewhere: $isElsewhere)';
}
