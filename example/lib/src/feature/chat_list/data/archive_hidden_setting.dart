import 'dart:developer' as dev;

import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// Whether the user hid the archive row above the chat list, kept on the
/// device in the host's [KeyValueStore] across launches (one flag for
/// every account on the device, ADR 023: the host owns persistence).
///
/// Pinned until the user hides it. Created already loaded: [hidden]
/// answers at once, a [set] is reflected by it before its future
/// completes, and the future completes when the choice is saved.
final class ArchiveHiddenSetting {
  ArchiveHiddenSetting._(this._storage, {required bool hidden})
    : _hidden = ValueNotifier<bool>(hidden);

  /// The key-value namespace of the record.
  static const String namespace = 'chat_list_settings';

  /// The key of the record.
  static const String key = 'archive_hidden';

  /// The schema version of the record; a record of another version is
  /// ignored.
  static const int version = 1;

  static const String _hiddenValue = 'hidden';
  static const String _pinnedValue = 'pinned';

  final KeyValueStore _storage;
  final ValueNotifier<bool> _hidden;

  /// Whether the archive is hidden. [set] changes it.
  ValueListenable<bool> get hidden => _hidden;

  /// Reads the flag from [storage]. A record that is missing, of another
  /// version or unreadable leaves the archive pinned: a storage that cannot
  /// be reached must not hide it.
  static Future<ArchiveHiddenSetting> load(KeyValueStore storage) async {
    var hidden = false;
    try {
      final stored = await storage.read(namespace, key);
      if (stored != null && stored.version == version) {
        hidden = stored.value == _hiddenValue;
      }
    } on Object catch (error, stackTrace) {
      dev.log(
        'Reading the archive-hidden setting failed',
        name: 'chat_list_settings',
        error: error,
        stackTrace: stackTrace,
      );
    }
    return ArchiveHiddenSetting._(storage, hidden: hidden);
  }

  /// Remembers whether the archive is hidden. Choosing what is already
  /// chosen changes and writes nothing.
  Future<void> set({required bool hidden}) {
    if (_hidden.value == hidden) return Future<void>.value();
    _hidden.value = hidden;
    return _storage.write(
      namespace,
      key,
      StoredValue(hidden ? _hiddenValue : _pinnedValue, version: version),
    );
  }

  /// Releases the listeners.
  void dispose() => _hidden.dispose();
}
