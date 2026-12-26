import 'package:flutter/foundation.dart';

/// Values by key that one listener hears, taken up and let go as the keys come
/// and go.
final class WatchedValues<K, V> {
  /// Tells [onChanged] of each change of a value watched.
  WatchedValues(this._onChanged);

  final VoidCallback _onChanged;
  Map<K, ValueListenable<V>> _watched = const {};

  /// What is watched.
  Iterable<MapEntry<K, V>> get entries =>
      _watched.entries.map((entry) => MapEntry(entry.key, entry.value.value));

  /// Watches [next] and nothing else.
  void watch(Map<K, ValueListenable<V>> next) {
    for (final MapEntry(:key, :value) in next.entries) {
      if (!identical(_watched[key], value)) value.addListener(_onChanged);
    }
    for (final MapEntry(:key, :value) in _watched.entries) {
      if (!identical(next[key], value)) value.removeListener(_onChanged);
    }
    _watched = next;
  }

  /// Watches nothing.
  void dispose() => watch(const {});
}
