import 'dart:developer' as dev;

import 'package:content_model/content_model.dart';

/// Whether the archive's one-time hints were shown on this device, kept in
/// the host's [KeyValueStore] across launches: the first archive's notice
/// ([shown]) and the archive's help sheet ([helpShown]).
///
/// The first chats the user archives get a notice without Undo that says
/// how the archive row hides; every later archive gets the Undo. A device
/// whose archive is already hidden never needs the hint. The first time the
/// archive page opens on a non-empty archive, the help sheet says what the
/// archive is. Created already loaded: [shown] and [helpShown] answer at
/// once, and [markShown] and [markHelpShown] are reflected by them before
/// their futures complete.
final class ArchiveHintSetting {
  ArchiveHintSetting._(
    this._storage, {
    required bool shown,
    required bool helpShown,
  }) : _shown = shown,
       _helpShown = helpShown;

  /// The key-value namespace of the records, shared with the chat list's
  /// other settings.
  static const String namespace = 'chat_list_settings';

  /// The key of the first archive's notice record.
  static const String key = 'archive_hint_shown';

  /// The key of the help sheet's record.
  static const String helpKey = 'archive_help_shown';

  /// The schema version of the records; a record of another version is
  /// ignored.
  static const int version = 1;

  static const String _shownValue = 'shown';

  final KeyValueStore _storage;
  bool _shown;
  bool _helpShown;

  /// Whether the first archive's notice was shown.
  bool get shown => _shown;

  /// Whether the archive's help sheet was shown.
  bool get helpShown => _helpShown;

  /// Reads the flags from [storage]. A record that is missing, of another
  /// version or unreadable reads as not shown: at worst its hint shows once
  /// more.
  static Future<ArchiveHintSetting> load(KeyValueStore storage) async {
    final (shown, helpShown) = await (
      _read(storage, key),
      _read(storage, helpKey),
    ).wait;
    return ArchiveHintSetting._(storage, shown: shown, helpShown: helpShown);
  }

  static Future<bool> _read(KeyValueStore storage, String key) async {
    try {
      final stored = await storage.read(namespace, key);
      return stored != null &&
          stored.version == version &&
          stored.value == _shownValue;
    } on Object catch (error, stackTrace) {
      dev.log(
        'Reading an archive hint flag failed',
        name: 'chat_list_settings',
        error: error,
        stackTrace: stackTrace,
      );
      return false;
    }
  }

  /// Remembers that the first archive's notice was shown; once shown it
  /// writes nothing more.
  Future<void> markShown() {
    if (_shown) return Future<void>.value();
    _shown = true;
    return _write(key);
  }

  /// Remembers that the help sheet was shown; once shown it writes nothing
  /// more.
  Future<void> markHelpShown() {
    if (_helpShown) return Future<void>.value();
    _helpShown = true;
    return _write(helpKey);
  }

  Future<void> _write(String key) => _storage.write(
    namespace,
    key,
    const StoredValue(_shownValue, version: version),
  );
}
