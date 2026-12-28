import 'package:flutter/widgets.dart';

/// One button of the header's end pill.
@immutable
final class ChatHeaderAction {
  /// A button named [label] showing [icon] that runs [onPressed].
  const ChatHeaderAction({
    required this.id,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  /// Which action it is: a key for its button (`ChatHeader.actionKey`) and
  /// what an action that comes or goes is followed by.
  final String id;

  /// What the button is called to assistive technology.
  final String label;

  /// The glyph.
  final Widget icon;

  /// What the button does.
  final VoidCallback onPressed;
}
