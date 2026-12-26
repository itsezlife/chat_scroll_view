import 'package:flutter/foundation.dart';

/// The listeners of one thing a controller tells, each a [F]: told in the
/// order they came, each once however often it was added.
///
/// They are told from a copy, so one may leave, or [close] may come, as they
/// are told; one that left meanwhile is not told any more. After [close] none
/// is taken.
final class ControllerListeners<F extends Function> {
  final List<F> _listeners = [];
  bool _isClosed = false;

  /// Hears from now on.
  void add(F listener) {
    if (_isClosed || _listeners.contains(listener)) return;
    _listeners.add(listener);
  }

  /// Hears no more.
  void remove(F listener) => _listeners.remove(listener);

  /// Calls [call] with every listener.
  void tell(void Function(F listener) call) {
    for (final listener in [..._listeners]) {
      if (_listeners.contains(listener)) call(listener);
    }
  }

  /// Forgets them all, for good.
  void close() {
    _isClosed = true;
    _listeners.clear();
  }
}

/// The value a controller shows, by the rules of [ControllerListeners]: a
/// listener added twice hears a change once, and after [dispose] it keeps its
/// last value and every call does nothing.
final class ControllerValue<T> extends ValueNotifier<T> {
  /// Starts at a value.
  ControllerValue(super._value);

  final Set<VoidCallback> _listeners = {};
  bool _isDisposed = false;

  @override
  set value(T value) {
    if (!_isDisposed) super.value = value;
  }

  @override
  void addListener(VoidCallback listener) {
    if (!_isDisposed && _listeners.add(listener)) super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    if (_listeners.remove(listener)) super.removeListener(listener);
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _listeners.clear();
    super.dispose();
  }
}
