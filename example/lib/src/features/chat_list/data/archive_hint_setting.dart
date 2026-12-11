import 'dart:developer' as dev;

import 'package:content_model/content_model.dart';

/// Whether the one-time hint of the first archive was shown on this device,
/// kept in the host's [KeyValueStore] across launches.
///
/// The first chats the user archives get a notice without Undo that says
/// how the archive row hides; every later archive gets the Undo. A device
/// whose archive is already hidden never needs the hint. Created already
/// loaded: [shown] answers at once and [markShown] is reflected by it
/// before its future completes.
final class ArchiveHintSetting {
  ArchiveHintSetting._(this._storage, {required bool shown}) : _shown = shown;

  /// The key-value namespace of the record, shared with the chat list's
  /// other settings.
  static const String namespace = 'chat_list_settings';

  /// The key of the record.
  static const String key = 'archive_hint_shown';

  /// The schema version of the record; a record of another version is
  /// ignored.
  static const int version = 1;

  static const String _shownValue = 'shown';

  final KeyValueStore _storage;
  bool _shown;

  /// Whether the hint was shown.
  bool get shown => _shown;

  /// Reads the flag from [storage]. A record that is missing, of another
  /// version or unreadable reads as not shown: at worst the hint shows once
  /// more.
  static Future<ArchiveHintSetting> load(KeyValueStore storage) async {
    var shown = false;
    try {
      final stored = await storage.read(namespace, key);
      shown =
          stored != null &&
          stored.version == version &&
          stored.value == _shownValue;
    } on Object catch (error, stackTrace) {
      dev.log(
        'Reading the archive hint flag failed',
        name: 'chat_list_settings',
        error: error,
        stackTrace: stackTrace,
      );
    }
    return ArchiveHintSetting._(storage, shown: shown);
  }

  /// Remembers that the hint was shown; once shown it writes nothing more.
  Future<void> markShown() {
    if (_shown) return Future<void>.value();
    _shown = true;
    return _storage.write(
      namespace,
      key,
      const StoredValue(_shownValue, version: version),
    );
  }
}
