import 'package:flutter/foundation.dart';
import 'package:listen/listen.dart' as listen;

/// A `package:listen` [listen.Listenable] seen as a foundation [Listenable],
/// so it goes into `ListenableBuilder`, `AnimatedBuilder` or
/// `Listenable.merge`.
///
/// It holds no listeners of its own: adding and removing go straight to
/// [source], so the source's contract (no dedup on add, the assertions of a
/// disposed notifier) is what the caller gets. Two bridges of one source are
/// equal, so a bridge built afresh in `build` does not make a builder
/// resubscribe.
@immutable
final class ListenableBridge implements Listenable {
  /// Adapts [source].
  const ListenableBridge(this.source);

  /// The signal adapted. Its owner disposes it.
  final listen.Listenable source;

  @override
  void addListener(VoidCallback listener) => source.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => source.removeListener(listener);

  @override
  bool operator ==(Object other) =>
      other is ListenableBridge && identical(other.source, source);

  @override
  int get hashCode => identityHashCode(source);
}

/// A `package:listen` [listen.ValueListenable] seen as a foundation
/// [ValueListenable], so it goes into `ValueListenableBuilder` or wherever a
/// foundation value is taken.
///
/// [value] reads through to [source] on every call. Like [ListenableBridge],
/// it forwards listeners and two bridges of one source are equal.
@immutable
final class ValueListenableBridge<T> implements ValueListenable<T> {
  /// Adapts [source].
  const ValueListenableBridge(this.source);

  /// The value adapted. Its owner disposes it.
  final listen.ValueListenable<T> source;

  @override
  T get value => source.value;

  @override
  void addListener(VoidCallback listener) => source.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => source.removeListener(listener);

  @override
  bool operator ==(Object other) =>
      other is ValueListenableBridge<T> && identical(other.source, source);

  @override
  int get hashCode => identityHashCode(source);
}
