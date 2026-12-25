import 'dart:async';
import 'dart:developer' as dev;

import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// Who sees the user's last seen time and online status.
enum LastSeenPrivacy {
  /// Everyone who shares a chat with the user.
  everybody('everybody'),

  /// Nobody: others see a coarse bucket (recently, within a week, …).
  nobody('nobody');

  const LastSeenPrivacy(this.value);

  /// The choice written as [value]; an unknown one is [everybody].
  factory LastSeenPrivacy.fromValue(String? value) {
    for (final privacy in values) {
      if (privacy.value == value) return privacy;
    }
    return everybody;
  }

  /// The stored and wire form.
  final String value;
}

/// The user's "Last seen & online" setting, kept in the host's
/// [KeyValueStore] across launches and told to the server ([publish]) on
/// every change and once at start.
///
/// Created loaded, like the other settings: [value] answers at once, a
/// [set] shows before its write and its publish complete. A publish that
/// fails is tried again at the next start: the stored choice is the user's,
/// the server's copy follows it.
final class LastSeenPrivacySetting {
  LastSeenPrivacySetting._(this._storage, LastSeenPrivacy initial)
    : _value = ValueNotifier(initial);

  /// The key-value namespace of the record.
  static const String namespace = 'presence_settings';

  /// The key of the record.
  static const String key = 'last_seen_privacy';

  /// The record's schema version; another version is ignored.
  static const int version = 1;

  final KeyValueStore _storage;
  final ValueNotifier<LastSeenPrivacy> _value;
  Future<void> Function(LastSeenPrivacy privacy)? _publish;

  /// The user's choice.
  ValueListenable<LastSeenPrivacy> get value => _value;

  /// Reads the choice from [storage]; a missing or unreadable record is
  /// [LastSeenPrivacy.everybody].
  static Future<LastSeenPrivacySetting> load(KeyValueStore storage) async {
    var privacy = LastSeenPrivacy.everybody;
    try {
      if (await storage.read(namespace, key) case final stored?
          when stored.version == version) {
        privacy = LastSeenPrivacy.fromValue(stored.value);
      }
    } on Object catch (error, stackTrace) {
      dev.log(
        'Reading the last seen privacy failed',
        name: 'presence',
        error: error,
        stackTrace: stackTrace,
      );
    }
    return LastSeenPrivacySetting._(storage, privacy);
  }

  /// Tells [publish] the choice now and after every change: the server
  /// (the backend's RPC) or the demo's peers.
  void publishTo(Future<void> Function(LastSeenPrivacy privacy) publish) {
    _publish = publish;
    unawaited(_send(_value.value));
  }

  /// Remembers [privacy] and tells the server. Choosing what is chosen
  /// changes nothing.
  Future<void> set(LastSeenPrivacy privacy) async {
    if (_value.value == privacy) return;
    _value.value = privacy;
    await Future.wait([
      _storage.write(
        namespace,
        key,
        StoredValue(privacy.value, version: version),
      ),
      _send(privacy),
    ]);
  }

  Future<void> _send(LastSeenPrivacy privacy) async {
    final publish = _publish;
    if (publish == null) return;
    try {
      await publish(privacy);
    } on Object catch (error, stackTrace) {
      dev.log(
        'The last seen privacy did not reach the server',
        name: 'presence',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  /// Frees the listenable.
  void dispose() => _value.dispose();
}
