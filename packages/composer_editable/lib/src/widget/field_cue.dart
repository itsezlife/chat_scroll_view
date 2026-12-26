import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A moment of the field's text selection the hand feels.
enum ExtendedFieldCue {
  /// A long press selected a word.
  held,

  /// A dragged handle reached another place in the text. Named on Android
  /// alone, as stock does.
  handleMoved,
}

/// What plays the cues of every field.
///
/// One for the app: the field names a cue from its selection overlay and its
/// gestures, which take nothing from the widget. `chat_composer` points it at
/// the chat's door.
abstract final class ExtendedFieldCues {
  /// Plays a cue of the field at the context; [system] unless replaced. The
  /// player of [ExtendedFieldCue.held] also tells assistive technology of the
  /// long press, as [Feedback.forLongPress] does.
  static void Function(BuildContext context, ExtendedFieldCue cue) play =
      system;

  /// Stock's feedback: [Feedback.forLongPress] for a long press, a selection
  /// click for a handle.
  static void system(BuildContext context, ExtendedFieldCue cue) =>
      unawaited(switch (cue) {
        ExtendedFieldCue.held => Feedback.forLongPress(context),
        ExtendedFieldCue.handleMoved => HapticFeedback.selectionClick(),
      });
}
