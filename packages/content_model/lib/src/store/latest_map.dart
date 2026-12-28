/// A map that keeps at most [limit] entries, in the order they were kept: the
/// one kept longest ago makes room.
final class LatestMap<K, V extends Object> {
  /// An empty map of at most [limit] entries.
  LatestMap({required this.limit})
    : assert(limit > 0, 'A map of no entries keeps nothing.');

  /// The most entries kept.
  final int limit;

  final Map<K, V> _$entries = {};

  /// The entries, the one kept longest ago first.
  Iterable<MapEntry<K, V>> get entries => _$entries.entries;

  /// Whether nothing is kept.
  bool get isEmpty => _$entries.isEmpty;

  /// What is kept for [key]; null for nothing.
  V? operator [](K key) => _$entries[key];

  /// Keeps [value] for [key], which is the newest now.
  void keep(K key, V value) {
    _$entries
      ..remove(key)
      ..[key] = value;
    _trim();
  }

  /// Forgets what is kept for [key], and answers it.
  V? forget(K key) => _$entries.remove(key);

  /// Takes in what was kept before anything here, the oldest first: an entry
  /// here wins over an [older] one of its key, and is newer than all of them.
  void addOlder(Iterable<MapEntry<K, V>> older) {
    final here = {..._$entries};
    _$entries
      ..clear()
      ..addEntries(older.where((entry) => !here.containsKey(entry.key)))
      ..addAll(here);
    _trim();
  }

  void _trim() {
    while (_$entries.length > limit) {
      _$entries.remove(_$entries.keys.first);
    }
  }
}
