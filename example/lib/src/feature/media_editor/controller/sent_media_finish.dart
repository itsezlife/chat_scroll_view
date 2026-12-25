import 'package:mpx_editor/mpx_editor.dart';

/// How the editor of a sent message's media is left: Done puts the result in
/// the message's place, or [asNew] makes a new message of it.
final class SentMediaFinish {
  /// Asks [offersNew] whether a new message may be made at all, and [denyNew]
  /// at the press, which answers why not now.
  SentMediaFinish({required this.offersNew, required this.denyNew});

  /// Whether the way out stands beside Done.
  final bool Function() offersNew;

  /// Why a new message cannot be sent now, in words, or null when it can.
  final String? Function() denyNew;

  /// Whether the user left the editor for a new message.
  bool get asNew => _asNew;
  bool _asNew = false;

  /// Leaves [surface] for a new message, or tells why it cannot be.
  void sendNew(EditSurfaceController surface) {
    switch (surface.session.value) {
      case EditSessionState$Editing():
        break;
      case _:
        return;
    }
    if (denyNew() case final reason?) {
      surface.tell(EditNotice.text(reason));
      return;
    }
    _asNew = true;
    final isLeaving = surface.done();
    // Finishing may tell the session's last change first ([resumed]).
    _asNew = isLeaving;
  }

  /// The edit goes on after all: the result could not be made, or the user
  /// took finishing back.
  void resumed() => _asNew = false;
}
