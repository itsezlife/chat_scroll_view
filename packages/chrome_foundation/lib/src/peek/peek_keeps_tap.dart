import 'package:flutter/widgets.dart';

/// The presses a peek's content claimed for its own controls: a frame that
/// counts taps on its content (the card's tap-to-expand) skips them.
///
/// A frame makes one, puts it above its content with
/// [PeekKeepsTap.scope], and asks [isClaimed] as a press goes down on the
/// content. A [PeekKeepsTap] under it records the presses that land on its
/// child before the frame hears them: pointer events reach the deepest
/// listener first, so the claim is in when the frame's own listener asks.
final class PeekTapClaims {
  final Set<int> _$pointers = <int>{};

  /// Records [pointer] as a control's own press.
  void claim(int pointer) => _$pointers.add(pointer);

  /// Whether [pointer] is a control's own press.
  bool isClaimed(int pointer) => _$pointers.contains(pointer);

  /// Forgets [pointer]: its press ended.
  void release(int pointer) => _$pointers.remove(pointer);
}

/// Keeps a control's taps inside a **peek**'s content as the control's: a
/// press that lands on [child] is not a tap on the content for the frame
/// (a tap on a chat card's page-down button scrolls the chat; it does not
/// expand the card).
///
/// Only presses that hit [child] are claimed: a control's transparent
/// surroundings are not. Outside a peek (no [scope] above) it does
/// nothing, so a screen wraps its controls once whether it is previewed or
/// not.
class PeekKeepsTap extends StatelessWidget {
  /// Claims the presses on [child] while [enabled].
  const PeekKeepsTap({required this.child, this.enabled = true, super.key});

  /// The control.
  final Widget child;

  /// Whether the presses are claimed; off, a press on [child] is the
  /// content's (a control with nothing to do in a preview). The tree is the
  /// same either way, so [child] keeps its state as it changes.
  final bool enabled;

  /// Puts [claims] above [child], for the [PeekKeepsTap]s in it.
  static Widget scope({required PeekTapClaims claims, required Widget child}) =>
      _PeekTapClaimsScope(claims: claims, child: child);

  /// The claims above [context], or null outside a peek's content;
  /// [context] rebuilds when they change (a content moved out of its peek
  /// claims nothing more).
  static PeekTapClaims? claimsOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PeekTapClaimsScope>()?.claims;

  @override
  Widget build(BuildContext context) {
    final claims = enabled ? claimsOf(context) : null;
    // Always the listener, so the control keeps its state as its content
    // leaves the peek (an expand). It defers to the child: a press that
    // misses every box of the control is the content's.
    return Listener(
      onPointerDown: switch (claims) {
        final claims? => (event) => claims.claim(event.pointer),
        null => null,
      },
      child: child,
    );
  }
}

final class _PeekTapClaimsScope extends InheritedWidget {
  const _PeekTapClaimsScope({required this.claims, required super.child});

  final PeekTapClaims claims;

  @override
  bool updateShouldNotify(_PeekTapClaimsScope oldWidget) =>
      !identical(claims, oldWidget.claims);
}
