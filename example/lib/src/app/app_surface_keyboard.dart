import 'package:attach_sheet/attach_sheet.dart' show AttachSheet;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatMessageMenu;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The app's soft keyboard across the surfaces it opens over the chat.
///
/// Every page, viewer, dialog, sheet and menu route closes the keyboard as
/// it opens, and nothing gives it back when it closes: the app's navigator
/// carries one [observer], so a surface added later follows the rule with
/// no call of its own. A flow that goes back to typing (an edit) asks for
/// focus after the close.
///
/// Two routes keep the keyboard for their own rules:
///
/// - the attach sheet takes the keyboard's place: its opener reads the
///   composer's focus and the raised keyboard as the sheet opens, puts the
///   chat's panel in the keyboard's place and gives it back after;
/// - the message menu never takes focus, and lays itself out over the
///   keyboard it opens on: the keyboard stays up under it, as it was.
///
/// A panel standing in the keyboard's place holds the composer's focus
/// across any surface (`SurfaceKeyboard.holdFocus`, taken by the chat's
/// input set and the caption's dock).
abstract final class AppSurfaceKeyboard {
  /// The observer for the app's navigator.
  static SurfaceKeyboardObserver observer() =>
      SurfaceKeyboardObserver(keepsKeyboard: _keepsKeyboard);

  static bool _keepsKeyboard(Route<Object?> route) =>
      switch (route.settings.name) {
        AttachSheet.routeName || ChatMessageMenu.routeName => true,
        _ => false,
      };
}
