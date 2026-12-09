import 'package:flutter/widgets.dart';

/// What a press on a peek's content is, by where it went down: the
/// content's own, a control's ([PeekKeepsTap]) or the peek's way to expand
/// ([PeekExpandsOnLift]).
enum PeekPressClaim {
  /// A control's: the control takes it, the frame counts nothing.
  keep,

  /// The peek's: it expands the peek as it lifts, however long it was held
  /// or far it moved, and nothing under it gets it.
  expandOnLift,
}

/// The presses a peek's content claimed: a frame that gates its content's
/// presses (the card's tap-to-expand) reads them.
///
/// A frame makes one, puts it above its content with
/// [PeekKeepsTap.scope], and asks [claimOf] as a press goes down on the
/// content. A [PeekKeepsTap] or a [PeekExpandsOnLift] under it records the
/// presses that land on its child before the frame hears them: pointer
/// events reach the deepest listener first, so the claim is in when the
/// frame's own listener asks.
final class PeekTapClaims {
  final Map<int, PeekPressClaim> _$pointers = <int, PeekPressClaim>{};

  /// Records [pointer] as a control's own press.
  void claim(int pointer) => _$pointers[pointer] = PeekPressClaim.keep;

  /// Records [pointer] as a press that expands the peek as it lifts.
  void claimExpand(int pointer) =>
      _$pointers[pointer] = PeekPressClaim.expandOnLift;

  /// What [pointer] was claimed as, or null for the content's own press.
  PeekPressClaim? claimOf(int pointer) => _$pointers[pointer];

  /// Whether [pointer] is a control's own press.
  bool isClaimed(int pointer) => _$pointers[pointer] == PeekPressClaim.keep;

  /// Forgets [pointer]: its press ended.
  void release(int pointer) => _$pointers.remove(pointer);
}

/// Keeps a control's taps inside a **peek**'s content as the control's: a
/// press that lands on [child] is not a press on the content for the frame
/// (a tap on a chat card's page-down button scrolls the chat; it does not
/// expand the card).
///
/// The rest of a card's content takes no tap and no long press (the frame
/// takes them: a tap expands the card); only a scroll reaches it. Only
/// presses that hit [child] are claimed: a control's transparent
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

  /// Puts [claims] above [child], for the [PeekKeepsTap]s and
  /// [PeekExpandsOnLift]s in it.
  static Widget scope({required PeekTapClaims claims, required Widget child}) =>
      _PeekTapClaimsScope(claims: claims, child: child);

  /// The claims above [context], or null outside a peek's content;
  /// [context] rebuilds when they change (a content moved out of its peek
  /// claims nothing more).
  static PeekTapClaims? claimsOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PeekTapClaimsScope>()?.claims;

  @override
  Widget build(BuildContext context) => _ClaimListener(
    claim: switch (enabled ? claimsOf(context) : null) {
      final claims? => claims.claim,
      null => null,
    },
    child: child,
  );
}

/// Makes a press on [child] inside a **peek**'s content the peek's way to
/// expand: the press expands it as it lifts, however long it was held or
/// far it moved, and [child] does not get it (a previewed chat's header,
/// which opens the chat fully).
///
/// Outside a peek it does nothing, so a screen wraps the part once whether
/// it is previewed or not.
class PeekExpandsOnLift extends StatelessWidget {
  /// Claims the presses on [child] while [enabled].
  const PeekExpandsOnLift({
    required this.child,
    this.enabled = true,
    super.key,
  });

  /// The part a press on expands the peek.
  final Widget child;

  /// Whether the presses are claimed; the tree is the same either way.
  final bool enabled;

  @override
  Widget build(BuildContext context) => _ClaimListener(
    claim: switch (enabled ? PeekKeepsTap.claimsOf(context) : null) {
      final claims? => claims.claimExpand,
      null => null,
    },
    child: child,
  );
}

// Always the listener, so the part keeps its state as its content leaves
// the peek (an expand). It defers to the child: a press that misses every
// box of the part is the content's.
class _ClaimListener extends StatelessWidget {
  const _ClaimListener({required this.claim, required this.child});

  final void Function(int pointer)? claim;
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: switch (claim) {
      final claim? => (event) => claim(event.pointer),
      null => null,
    },
    child: child,
  );
}

final class _PeekTapClaimsScope extends InheritedWidget {
  const _PeekTapClaimsScope({required this.claims, required super.child});

  final PeekTapClaims claims;

  @override
  bool updateShouldNotify(_PeekTapClaimsScope oldWidget) =>
      !identical(claims, oldWidget.claims);
}
