import 'dart:async';
import 'dart:convert';

import 'package:content_model/src/data/key_value_store.dart';
import 'package:content_model/src/diagnostics/chat_diagnostics.dart';
import 'package:content_model/src/diagnostics/chat_event.dart';

/// Diagnostics operations of a [WriteBehindRecord], each a warning with its
/// `namespace` and `key`.
enum WriteBehindRecordOp implements DiagnosticOp {
  /// The storage could not be read. It is read again before the next write.
  readFailed,

  /// The record is no text of its codec. It is as none, and the next write
  /// replaces it.
  decodeFailed,

  /// The record could not be written. The next change writes it whole.
  writeFailed,
}

/// One record of a [KeyValueStore] behind a store that answers from memory:
/// read late, merged into what the store has by then, and written whole
/// behind every change.
///
/// | What happens | The record |
/// | --- | --- |
/// | a change before [load] | written once the record is read and merged |
/// | several changes in one go | one write |
/// | a change while a write is out | one more write after it |
/// | a write fails | reported; the next change writes everything |
/// | the storage cannot be read | reported; read again before the next write, so nothing it holds is lost |
/// | the record is of another version | as none |
/// | the record does not decode | reported, and as none |
/// | the record is not the owner's | removed |
///
/// It never fails: what goes wrong is a diagnostics event of
/// [WriteBehindRecordOp], without the text of the record.
final class WriteBehindRecord<T extends Object> {
  /// The record under [namespace] and [key], which are this store's alone.
  ///
  /// [current] answers what the store has now, to be written. [merge] takes
  /// in what earlier runs kept, called once and only with a record that is
  /// there; what the store was told meanwhile is its own to prefer. [isOurs]
  /// refuses a record of another owner; without it every record is ours.
  ///
  /// Events are of [category]. The errors of one that [holdsUserText] are
  /// reported by their type alone: a storage may quote what it was given.
  WriteBehindRecord({
    required this.namespace,
    required this.key,
    required this.version,
    required Codec<T, String> codec,
    required T Function() current,
    required void Function(T kept) merge,
    bool Function(T kept)? isOurs,
    this.category = ChatEventCategory.media,
    this.holdsUserText = false,
  }) : _codec = codec,
       _current = current,
       _merge = merge,
       _isOurs = isOurs;

  /// The namespace of the record.
  final String namespace;

  /// The key of the record.
  final String key;

  /// The version of the record's layout.
  final int version;

  /// The area its events belong to.
  final ChatEventCategory category;

  /// Whether its text is something a user wrote or said.
  final bool holdsUserText;

  final Codec<T, String> _codec;
  final T Function() _current;
  final void Function(T kept) _merge;
  final bool Function(T kept)? _isOurs;

  KeyValueStore? _$storage;
  Future<void>? _$work;
  bool _$isRead = false;
  bool _$isDirty = false;

  /// Whether the storage has answered: what it had is merged by now.
  bool get isRead => _$isRead;

  /// Reads the record of [storage], and keeps it there from now on. Done once
  /// it is merged, or could not be read, and what changed meanwhile is
  /// written.
  Future<void> load(KeyValueStore storage) {
    assert(
      _$storage == null || identical(_$storage, storage),
      'A record has one storage.',
    );
    _$storage = storage;
    return _run();
  }

  /// The store has changed. Done once that is written, or could not be; at
  /// once while there is no storage yet.
  Future<void> changed() {
    _$isDirty = true;
    return _$storage == null ? Future<void>.value() : _run();
  }

  Future<void> _run() => _$work ??= Future.microtask(_work);

  Future<void> _work() async {
    try {
      final storage = _$storage!;
      if (!_$isRead && !await _read(storage)) return;
      while (_$isDirty) {
        _$isDirty = false;
        await _write(storage);
      }
    } finally {
      _$work = null;
    }
  }

  // Whether the storage answered.
  Future<bool> _read(KeyValueStore storage) async {
    final StoredValue? stored;
    try {
      stored = await storage.read(namespace, key);
    } on Object catch (error, stackTrace) {
      _warn(WriteBehindRecordOp.readFailed, error, stackTrace);
      return false;
    }
    _$isRead = true;
    if (stored == null || stored.version != version) return true;
    final T kept;
    try {
      kept = _codec.decode(stored.value);
    } on Object catch (error, stackTrace) {
      // A format exception quotes the text it was given.
      _warn(WriteBehindRecordOp.decodeFailed, switch (error) {
        FormatException(:final message, :final offset) => FormatException(
          message,
          null,
          offset,
        ),
        _ => error,
      }, stackTrace);
      return true;
    }
    if (_isOurs?.call(kept) ?? true) {
      _merge(kept);
      return true;
    }
    try {
      await storage.remove(namespace, key);
    } on Object catch (error, stackTrace) {
      _warn(WriteBehindRecordOp.writeFailed, error, stackTrace);
    }
    return true;
  }

  Future<void> _write(KeyValueStore storage) async {
    try {
      await storage.write(
        namespace,
        key,
        StoredValue(_codec.encode(_current()), version: version),
      );
    } on Object catch (error, stackTrace) {
      _warn(WriteBehindRecordOp.writeFailed, error, stackTrace);
    }
  }

  void _warn(WriteBehindRecordOp op, Object error, StackTrace stackTrace) =>
      ChatDiagnostics.current.emit(
        ChatEventLevel.warning,
        category,
        op,
        fields: () => {
          'namespace': ChatEvent.clip(namespace),
          'key': ChatEvent.clip(key),
        },
        error: holdsUserText ? error.runtimeType : error,
        stackTrace: stackTrace,
      );
}
