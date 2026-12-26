import 'dart:async';

import 'package:content_model/content_model.dart'
    show KeyValueStore, StoredValue;
import 'package:mpx_core/mpx_core.dart' show RecordHint;

/// How often the hints of the record button were shown, over a restart, read without the first frame
/// waiting; until they are read the hints count as this run showed them.
final class RecordHints {
  /// Counts not read yet; [load] reads them.
  RecordHints();

  static const String _namespace = 'record_hints';
  static const int _version = 1;

  KeyValueStore? _$storage;
  final Map<RecordHint, int> _$counts = {};

  /// Reads what [storage] has, and keeps there from now on.
  Future<void> load(KeyValueStore storage) async {
    try {
      for (final hint in RecordHint.values) {
        final stored = await storage.read(_namespace, hint.name);
        if (stored?.version != _version) continue;
        final times = int.tryParse(stored!.value) ?? 0;
        if (times > timesOf(hint)) _$counts[hint] = times;
      }
    } on Exception {
      // Shown a few times too often, at worst.
    }
    _$storage = storage;
  }

  /// How often [hint] was shown.
  int timesOf(RecordHint hint) => _$counts[hint] ?? 0;

  /// Keeps that [hint] was shown [times] times.
  void keep(RecordHint hint, int times) {
    _$counts[hint] = times;
    final storage = _$storage;
    if (storage == null) return;
    unawaited(
      storage
          .write(
            _namespace,
            hint.name,
            StoredValue('$times', version: _version),
          )
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }
}
