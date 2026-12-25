import 'package:flutter/widgets.dart';

/// The soft keyboard across surfaces opened over a text field: a route,
/// page, dialog, viewer, menu or sheet closes it as it opens, and closing
/// the surface gives nothing back.
///
/// Flutter gives focus back on pop: the route under a surface remembers its
/// focused field, and when the surface goes the field takes focus again and
/// the keyboard rises, though the user never asked for it (it may have been
/// down already, or put down on purpose). Letting go of the primary focus
/// before the surface opens leaves the route nothing to give back. The
/// keyboard then returns only when the code that closes a surface asks for
/// it on purpose, with a `requestFocus` after the close (an edit or a reply
/// chosen from a menu).
///
/// Who applies the rule:
///
/// | Opens | Through |
/// |---|---|
/// | every route on a host's navigator | [SurfaceKeyboardObserver] |
/// | a package's own open (`ChromeSheetRoute.show`, `ChromeBoxLayer.open`, …) | [closeForOpen], before its push |
///
/// Two kinds of surface keep the keyboard's state as it is:
///
/// - a route with its own keyboard rule: one that takes the keyboard over
///   (an attach sheet in its place, whose hand-over reads the field's focus
///   at open), or one that never takes focus and leaves the keyboard up on
///   purpose. The host names it to the observer (`keepsKeyboard`);
/// - any surface opened while a panel stands in the keyboard's place: the
///   field's focus is the panel's then (it has no keyboard of its own), so
///   the panel holds it ([holdFocus]) and gives it back by its own rules.
abstract final class SurfaceKeyboard {
  static final List<SurfaceKeyboardHold> _holds = [];

  /// Lets go of the primary focus for a surface about to open, so the
  /// keyboard goes down and nothing comes back when the surface closes;
  /// nothing while a [holdFocus] holds.
  ///
  /// Called before the push (or, by [SurfaceKeyboardObserver], as the
  /// navigator reports it, before the new route builds and takes focus).
  static void closeForOpen() {
    for (final hold in _holds) {
      if (hold._holds()) return;
    }
    letGo();
  }

  /// Lets go of the field or the button that has the primary focus.
  ///
  /// A scope that has it by itself keeps it: it has no keyboard, and its
  /// route would forget it. A page that hears its own shortcuts would then be
  /// deaf to them once the surface over it closes.
  static void letGo() {
    switch (FocusManager.instance.primaryFocus) {
      case null || FocusScopeNode():
        break;
      case final focus:
        focus.unfocus();
    }
  }

  /// Keeps the primary focus across surfaces while [holds] answers true.
  ///
  /// For a panel that stands in the soft keyboard's place: the field keeps
  /// its focus under it without a keyboard, and surfaces opened over the
  /// panel (a pack sheet, a preview) leave that focus to the panel. The
  /// returned hold is released when the panel goes away.
  static SurfaceKeyboardHold holdFocus(bool Function() holds) {
    final hold = SurfaceKeyboardHold._(holds);
    _holds.add(hold);
    return hold;
  }
}

/// A claim on the primary focus across surfaces, from
/// [SurfaceKeyboard.holdFocus].
final class SurfaceKeyboardHold {
  SurfaceKeyboardHold._(this._holds);

  final bool Function() _holds;

  /// Ends the hold; idempotent.
  void release() => SurfaceKeyboard._holds.remove(this);
}

/// Applies [SurfaceKeyboard.closeForOpen] to every route pushed on the
/// navigator it observes, except a route with its own keyboard rule.
///
/// One per navigator, so the rule holds for every surface a host or a
/// package opens there, a route added later included. It acts on
/// `didPush`: the navigator reports a push before the new route builds, so
/// the field lets go before the route's scope takes focus, as an unfocus
/// before the push would.
final class SurfaceKeyboardObserver extends NavigatorObserver {
  /// An observer that closes the keyboard for every route but the ones
  /// `keepsKeyboard` names (a keyboard-replacing panel's route, whose own
  /// hand-over reads the field's focus at open).
  SurfaceKeyboardObserver({
    bool Function(Route<Object?> route) keepsKeyboard = _none,
  }) : _keepsKeyboard = keepsKeyboard;

  static bool _none(Route<Object?> route) => false;

  final bool Function(Route<Object?> route) _keepsKeyboard;

  void _opened(Route<Object?>? route) {
    if (route == null || _keepsKeyboard(route)) return;
    SurfaceKeyboard.closeForOpen();
  }

  @override
  void didPush(Route<Object?> route, Route<Object?>? previousRoute) =>
      _opened(route);

  @override
  void didReplace({Route<Object?>? newRoute, Route<Object?>? oldRoute}) =>
      _opened(newRoute);
}
