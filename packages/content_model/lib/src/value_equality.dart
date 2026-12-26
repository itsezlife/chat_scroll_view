/// Element-wise equality for the list and map fields of the value types.
///
/// Dart's collections compare by identity, so a value type holding one needs this to
/// stay a value. Internal: not exported from the package barrel.
abstract final class ValueEquality {
  /// Whether [a] and [b] have equal elements in the same order.
  static bool lists<T>(List<T> a, List<T> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Whether [a] and [b] have equal values under equal keys, in any order.
  static bool maps<K, V>(Map<K, V> a, Map<K, V> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final MapEntry(:key, :value) in a.entries) {
      if (!b.containsKey(key) || b[key] != value) return false;
    }
    return true;
  }
}
