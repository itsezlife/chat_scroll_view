import 'package:flutter/foundation.dart';

/// What a page-down control shows: whether it is there, why not, and the
/// [count] on its badge.
@immutable
sealed class PageDownState {
  const PageDownState._(this.count);

  /// The rows the chat opened or jumped to still settle.
  const factory PageDownState.settling({int count}) = PageDownState$Settling;

  /// Nothing to go down to.
  const factory PageDownState.hidden({int count}) = PageDownState$Hidden;

  /// On its way out: the list flies to the newest message.
  const factory PageDownState.leaving({int count}) = PageDownState$Leaving;

  /// On screen.
  const factory PageDownState.shown({int count}) = PageDownState$Shown;

  /// The number on the badge, 0 for no badge. A control on its way out
  /// keeps the one it had, so the badge does not empty before it is gone.
  final int count;

  /// Whether the control is on screen.
  bool get isShown => this is PageDownState$Shown;

  @override
  bool operator ==(Object other) =>
      other is PageDownState &&
      other.runtimeType == runtimeType &&
      other.count == count;

  @override
  int get hashCode => Object.hash(runtimeType, count);
}

/// The rows the chat opened or jumped to still settle: what is unread among
/// them is not known yet, so the control stays away.
final class PageDownState$Settling extends PageDownState {
  /// Settling, with [count] unread so far.
  const PageDownState$Settling({int count = 0}) : super._(count);

  @override
  String toString() => 'PageDownState.settling(count: $count)';
}

/// Nothing to go down to: the reader is at the newest message, or did not
/// ask for the control and has nothing unread.
final class PageDownState$Hidden extends PageDownState {
  /// Hidden, [count] on the badge while the control fades out.
  const PageDownState$Hidden({int count = 0}) : super._(count);

  @override
  String toString() => 'PageDownState.hidden(count: $count)';
}

/// The list flies to the newest message (a press, an own message sent), or
/// has just landed: the control fades out with the badge it had.
final class PageDownState$Leaving extends PageDownState {
  /// Leaving with [count] on the badge.
  const PageDownState$Leaving({int count = 0}) : super._(count);

  @override
  String toString() => 'PageDownState.leaving(count: $count)';
}

/// The control is on screen.
final class PageDownState$Shown extends PageDownState {
  /// Shown with [count] on the badge.
  const PageDownState$Shown({int count = 0}) : super._(count);

  @override
  String toString() => 'PageDownState.shown(count: $count)';
}
