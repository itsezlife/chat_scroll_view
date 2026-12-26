import 'dart:async';

import 'package:flutter/foundation.dart';

/// A value read from others, told when it is another one. It hears them only
/// while someone hears it.
final class DerivedValue<T> extends ChangeNotifier
    implements ValueListenable<T> {
  /// What [read] gives, read again whenever one of [sources] tells, or what
  /// [follows] gives, which is asked for anew each time.
  DerivedValue(
    List<Listenable> sources,
    T Function() read, {
    this.follows,
    this.onUnheard,
    this.tick,
  }) : _sources = Listenable.merge(sources),
       _read = read;

  final Listenable _sources;
  final T Function() _read;

  /// One more source, which may be another one, or none, after each change.
  final ValueGetter<Listenable?>? follows;

  /// The last listener left.
  final VoidCallback? onUnheard;

  /// How soon a value is another one without a source saying so; null for
  /// never.
  final Duration? Function(T value)? tick;

  late T _value;
  Listenable? _followed;
  Timer? _timer;
  Duration? _interval;
  bool _isGone = false;

  @override
  T get value => hasListeners ? _value : _read();

  @override
  void addListener(VoidCallback listener) {
    if (_isGone) return;
    if (!hasListeners) {
      _value = _read();
      _sources.addListener(look);
      _sync();
    }
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    final wasHeard = hasListeners;
    super.removeListener(listener);
    if (!wasHeard || hasListeners) return;
    _leave();
    onUnheard?.call();
  }

  /// Reads the value again and tells when it changed.
  void look() {
    if (!hasListeners) return;
    final before = _value;
    _value = _read();
    _sync();
    if (_value != before) notifyListeners();
  }

  void _sync() {
    _follow(follows?.call());
    final interval = tick?.call(_value);
    if (interval == _interval) return;
    _timer?.cancel();
    _interval = interval;
    _timer = switch (interval) {
      final interval? => Timer.periodic(interval, (_) => look()),
      null => null,
    };
  }

  void _follow(Listenable? source) {
    if (identical(source, _followed)) return;
    _followed?.removeListener(look);
    _followed = source?..addListener(look);
  }

  void _leave() {
    _timer?.cancel();
    _timer = null;
    _interval = null;
    _follow(null);
    _sources.removeListener(look);
  }

  @override
  void dispose() {
    if (_isGone) return;
    _isGone = true;
    _leave();
    super.dispose();
  }
}

/// A value that never changes.
final class StillValue<T> implements ValueListenable<T> {
  /// It is always [value].
  const StillValue(this.value);

  @override
  final T value;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
