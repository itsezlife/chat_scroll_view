import 'dart:async';

import 'package:flutter/services.dart';

/// A moment of a fast scrollbar the hand feels.
///
/// The scrollbar names it to its [FastScrollbarCuePlayer]; when it does is
/// the policy's (`FastScrollbarPolicy.dragStartHaptic`, `labelChangeHaptic`).
enum FastScrollbarCue {
  /// A press became a drag of the thumb.
  grabbed,

  /// The drag brought another label.
  labelChanged;

  /// Plays [cue] on the system's haptics: a medium impact for a grab, a
  /// selection click for a label. The player of a scrollbar given none.
  static void system(FastScrollbarCue cue) => unawaited(switch (cue) {
    FastScrollbarCue.grabbed => HapticFeedback.mediumImpact(),
    FastScrollbarCue.labelChanged => HapticFeedback.selectionClick(),
  });
}

/// What plays a fast scrollbar's cues: a host with one door for its haptics
/// points it there.
typedef FastScrollbarCuePlayer = void Function(FastScrollbarCue cue);
