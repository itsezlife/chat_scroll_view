import 'dart:convert';
import 'dart:developer' as dev;

import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// What one persisted setting is: where its record lives, how its value is
/// written, and its value until the user picks one.
///
/// A feature declares each of its settings as one of these, and [load]
/// gives the setting itself. Every declaration of an app has a
/// [namespace] and [key] pair of its own.
@immutable
final class SettingDeclaration<T> {
  /// The setting under [namespace] and [key], written through [codec].
  const SettingDeclaration({
    required this.namespace,
    required this.key,
    required this.codec,
    required this.fallback,
    this.version = 1,
  });

  /// The key-value namespace of the record.
  final String namespace;

  /// The key of the record.
  final String key;

  /// The schema version of the record; a record of another version is
  /// ignored.
  final int version;

  /// The value ↔ the record's text.
  ///
  /// Encoding throws for a value the setting does not take; decoding throws
  /// a [FormatException] for a text it never wrote. It never meets a null,
  /// so a setting whose [T] is nullable takes the codec of its non-null
  /// type.
  final Codec<T, String> codec;

  /// The value until the user picks one, and of a record that cannot be
  /// read.
  final T fallback;

  /// Reads the setting from [storage].
  ///
  /// Never fails: a record that is missing, of another version or
  /// unreadable, and a storage that cannot be reached, leave [fallback]. A
  /// broken record must not change how the app looks or keep it from
  /// starting.
  Future<StoredSetting<T>> load(KeyValueStore storage) async {
    var value = fallback;
    try {
      final stored = await storage.read(namespace, key);
      if (stored != null && stored.version == version) {
        value = codec.decode(stored.value);
      }
    } on Object catch (error, stackTrace) {
      dev.log(
        'Reading the setting $key failed',
        name: namespace,
        error: error,
        stackTrace: stackTrace,
      );
    }
    return StoredSetting<T>._(this, storage, value);
  }
}

/// One value the user picks, kept in the host's [KeyValueStore] across
/// launches (ADR 023: the host owns persistence).
///
/// Made by [SettingDeclaration.load], so it never exists unloaded: [value]
/// answers at once, a [set] is reflected by it and notified before its
/// future completes, and the future completes when the choice is saved.
final class StoredSetting<T> {
  StoredSetting._(this._declaration, this._storage, T initial)
    : _$value = ValueNotifier<T>(initial);

  final SettingDeclaration<T> _declaration;
  final KeyValueStore _storage;
  final ValueNotifier<T> _$value;

  /// The user's choice. [set] changes it.
  ValueListenable<T> get value => _$value;

  /// Remembers [value]; null, where [T] has it, takes the record away.
  ///
  /// Choosing what is already chosen changes and writes nothing. Throws,
  /// before anything changes, for a value the codec refuses.
  Future<void> set(T value) {
    final SettingDeclaration(:namespace, :key, :version, :codec) = _declaration;
    final text = value == null ? null : codec.encode(value);
    if (_$value.value == value) return Future<void>.value();
    _$value.value = value;
    return text == null
        ? _storage.remove(namespace, key)
        : _storage.write(namespace, key, StoredValue(text, version: version));
  }

  /// Releases the listeners.
  void dispose() => _$value.dispose();
}
