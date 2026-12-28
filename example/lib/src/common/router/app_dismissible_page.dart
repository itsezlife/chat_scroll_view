import 'dart:async';

import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A page that closes by a drag toward the end edge from any point of it, on
/// a phone or a tablet. With a mouse a drag selects, so on a desktop this is
/// [child] alone.
///
/// The drag is the page's unless something under the finger can still use
/// it: a pager on a later page, a list scrolled away from its start (the
/// package's swipe region yields to them), or a recognizer that claims
/// before it (a slider, a text field over a selection).
///
/// A completed drag leaves the page, whatever is open in it (a chat's
/// panel, its message selection, its search): it is not a back, whose steps
/// (the system's back, the header's) close those first. The soft keyboard
/// goes down as the drag starts, the focus kept: a drag that settles back
/// does not bring it up again.
class AppDismissiblePage extends StatelessWidget {
  /// [child], closed by a drag.
  const AppDismissiblePage({required this.child, super.key});

  /// The page.
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (defaultTargetPlatform) {
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.fuchsia => DismissiblePage.constrained(
      directions: DismissDirections.startToEnd,
      // The pages scroll across the drag, so no scroll controller is threaded
      // through.
      interactionMode: DismissiblePageInteractionMode.gesture,
      onDragStart: _hideKeyboard,
      confirmDismiss: () async => _isOpen(context),
      onDismissed: () => _dismissed(context),
      builder: (_, _) => child,
    ),
    TargetPlatform.macOS ||
    TargetPlatform.windows ||
    TargetPlatform.linux => child,
  };

  // Only the platform's keyboard: unfocusing would close a panel standing
  // in the keyboard's place while the page is still under the finger.
  static void _hideKeyboard() =>
      unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));

  // On top and not already leaving.
  static bool _isOpen(BuildContext context) =>
      ModalRoute.of(context)?.isCurrent ?? false;

  static void _dismissed(BuildContext context) {
    if (!_isOpen(context)) return;
    // `pop`, not `maybePop`: the page's pop scope runs back steps, and the
    // drag is not a back.
    Navigator.of(context).pop();
  }
}
