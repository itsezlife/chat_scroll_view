import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The host's emoji panel over a **confirm box**: it floats beside the
/// caption's emoji button and types into the caption.
///
/// The box draws the button and asks; the panel, its look and when it goes
/// away are the host's. It lives as long as the box, which disposes it.
abstract interface class AttachCaptionPopup {
  /// Whether it is open: the button is then in the accent.
  ValueListenable<bool> get isOpen;

  /// A press on the button.
  void toggle();

  /// Closes it for Escape, which closes the box only when this answers false:
  /// nothing was open.
  bool close();

  /// The box's emoji [button], in whatever the host needs around it (its place
  /// on the screen, a pointer that rests on it).
  Widget wrapButton(BuildContext context, Widget button);

  /// The whole window of the box, [page], with the panel over it.
  Widget wrapPage(BuildContext context, Widget page);

  /// Frees what the panel made.
  void dispose();
}
