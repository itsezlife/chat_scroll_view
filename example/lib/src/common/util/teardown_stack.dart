import 'dart:async';

import 'package:flutter/foundation.dart';

/// What a composition made, freed in the reverse of the order it was made.
///
/// A composition root registers each object the moment it exists, so a step
/// that fails halfway frees what the steps before it made, and the running
/// app later frees the same list on [dispose]. The creator disposes: what a
/// host handed in is never registered.
///
/// Two ways to free the list, for the two moments that need them:
///
/// - [unwind], after a failed composition: one teardown after the other,
///   each awaited, so the failure is rethrown once everything has settled.
/// - [dispose], when the running app lets go: every teardown starts at once,
///   in reverse order, and an asynchronous close is not awaited. Only a close
///   registered with `afterDependents` waits, for every close registered
///   after it: a store closes after the downloads that write into it, an
///   engine after the outbox whose jobs run in it.
///
/// A teardown that throws is reported to [FlutterError.reportError] and does
/// not stop the ones after it: freeing must not leave half of the list held.
final class TeardownStack {
  final List<_Teardown> _$teardowns = [];
  bool _$isClosed = false;

  /// Whether [unwind] or [dispose] ran.
  bool get isClosed => _$isClosed;

  /// Registers [value], freed by [dispose], and returns it.
  T own<T>(T value, void Function(T value) dispose) {
    add(() => dispose(value));
    return value;
  }

  /// Registers [value], closed by [close], and returns it. [what] names it in
  /// a failure report; [afterDependents] makes the close wait, on [dispose],
  /// for every close registered after it.
  T ownAsync<T>(
    T value,
    Future<void> Function(T value) close, {
    required String what,
    bool afterDependents = false,
  }) {
    addAsync(what, () => close(value), afterDependents: afterDependents);
    return value;
  }

  /// Registers a synchronous [teardown].
  void add(VoidCallback teardown) {
    assert(!_$isClosed, 'A teardown was added after the stack was freed');
    _$teardowns.add(_Teardown(null, teardown, afterDependents: false));
  }

  /// Registers an asynchronous [close] of [what]; see [ownAsync].
  void addAsync(
    String what,
    Future<void> Function() close, {
    bool afterDependents = false,
  }) {
    assert(!_$isClosed, 'A teardown was added after the stack was freed');
    _$teardowns.add(_Teardown(what, close, afterDependents: afterDependents));
  }

  /// Frees everything, one teardown after the other; completes once the last
  /// has settled. Idempotent.
  Future<void> unwind() async {
    if (_$isClosed) return;
    _$isClosed = true;
    for (final teardown in _$teardowns.reversed) {
      await teardown.run();
    }
  }

  /// Starts freeing everything, now, in reverse order; see the class
  /// overview. Idempotent.
  void dispose() {
    if (_$isClosed) return;
    _$isClosed = true;
    // The closes started so far: those registered after the one at hand.
    final later = <Future<void>>[];
    for (final teardown in _$teardowns.reversed) {
      if (!teardown.isAsync) {
        teardown.run();
      } else if (teardown.afterDependents) {
        later.add(Future.wait(List.of(later)).then((_) => teardown.run()));
      } else {
        later.add(teardown.run());
      }
    }
  }
}

final class _Teardown {
  _Teardown(this.what, this._run, {required this.afterDependents});

  /// What an asynchronous teardown closes; null for a synchronous one.
  final String? what;
  final FutureOr<void> Function() _run;
  final bool afterDependents;

  bool get isAsync => what != null;

  // Never throws: a failure is reported and the stack goes on.
  Future<void> run() async {
    try {
      await _run();
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'chat_scroll_view_example',
          context: ErrorDescription('while closing ${what ?? 'what it made'}'),
        ),
      );
    }
  }
}
