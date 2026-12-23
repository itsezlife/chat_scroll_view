import 'package:flutter/widgets.dart';

/// A press target that can hold other press targets, and is told while one
/// of them is pressed.
///
/// A pressable card with a button on it: a press on the button is the
/// button's alone. The card learns of it through this contract and keeps its
/// own feedback off for that press. `ChromeInk` implements it; a host target
/// with feedback of its own (a fade, a scale) joins the same chain with
/// [ChromePressNesting].
// ignore: one_member_abstracts, the contract between nested targets.
abstract interface class ChromePressParent {
  /// [child], or a target inside it, started or stopped being pressed.
  void markChildPressing(ChromePressParent child, {required bool pressing});
}

/// Hands the nearest [ChromePressParent] to the targets below it.
class ChromePressScope extends InheritedWidget {
  /// Makes [parent] the one the targets inside [child] report to.
  const ChromePressScope({
    required this.parent,
    required super.child,
    super.key,
  });

  /// The target that provides this scope.
  final ChromePressParent parent;

  /// The nearest enclosing target, or null at the top.
  static ChromePressParent? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChromePressScope>()?.parent;

  // The parent is a state object: the scope changes when another one takes
  // its place, not when its fields do.
  @override
  bool updateShouldNotify(ChromePressScope oldWidget) =>
      !identical(parent, oldWidget.parent);
}

/// The bookkeeping of a press target that may sit inside another one and
/// hold others: whether it or anything inside it is pressed, reported one
/// level up whenever that changes, so a press at the bottom is known to
/// every target above.
///
/// The state wraps its child in a [ChromePressScope] with itself, calls
/// [setOwnPressed] as its own press starts and ends, reads
/// [hasPressedDescendant] to keep its feedback off, and overrides
/// [didChangeDescendantPressed] to react.
///
/// Only feedback nests. Which target's tap fires is the gesture arena's
/// decision, as without nesting.
mixin ChromePressNesting<T extends StatefulWidget> on State<T>
    implements ChromePressParent {
  ChromePressParent? _pressParent;
  var _ownPressed = false;
  var _reportedPressing = false;
  final Set<ChromePressParent> _pressedChildren = {};

  /// A target inside this one is pressed.
  bool get hasPressedDescendant => _pressedChildren.isNotEmpty;

  /// Called after [hasPressedDescendant] changed.
  ///
  /// It may run while the tree is locked (a target inside is being
  /// deactivated), so a rebuild it asks for must wait for the frame's end.
  @protected
  void didChangeDescendantPressed() {}

  /// This target's own press started or ended.
  @protected
  void setOwnPressed({required bool pressed}) {
    if (_ownPressed == pressed) return;
    _ownPressed = pressed;
    _reportToParent();
  }

  @override
  void markChildPressing(ChromePressParent child, {required bool pressing}) {
    final before = hasPressedDescendant;
    if (pressing) {
      _pressedChildren.add(child);
    } else {
      _pressedChildren.remove(child);
    }
    if (before != hasPressedDescendant) didChangeDescendantPressed();
    _reportToParent();
  }

  void _reportToParent() {
    final pressing = _ownPressed || hasPressedDescendant;
    if (pressing == _reportedPressing) return;
    _reportedPressing = pressing;
    _pressParent?.markChildPressing(this, pressing: pressing);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = ChromePressScope.maybeOf(context);
    if (identical(next, _pressParent)) return;
    if (_reportedPressing) {
      _pressParent?.markChildPressing(this, pressing: false);
    }
    _pressParent = next;
    if (_reportedPressing) next?.markChildPressing(this, pressing: true);
  }

  // Without this a target removed mid-press would leave every target above
  // it ceded for good.
  @override
  void deactivate() {
    if (_reportedPressing) {
      _pressParent?.markChildPressing(this, pressing: false);
    }
    _reportedPressing = false;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _reportToParent();
  }
}
