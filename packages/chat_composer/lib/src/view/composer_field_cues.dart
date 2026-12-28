import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:composer_editable/composer_editable.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Joins the editable's cues to the chrome's door: the editable is a leaf
/// that sees no chrome, and only the composer sees it.
abstract final class ComposerFieldCues {
  /// Points [ExtendedFieldCues] at the bound [ChromeCues]; a host that
  /// replaced them already keeps its own.
  static void bind() {
    if (ExtendedFieldCues.play != ExtendedFieldCues.system) return;
    ExtendedFieldCues.play = _play;
  }

  static void _play(BuildContext context, ExtendedFieldCue cue) {
    switch (cue) {
      case ExtendedFieldCue.held:
        context.findRenderObject()?.sendSemanticsEvent(
          const LongPressSemanticsEvent(),
        );
        ChromeCues.play(ChromeMoment.textHeld);
      case ExtendedFieldCue.handleMoved:
        ChromeCues.play(ChromeMoment.textHandleMoved);
    }
  }
}
