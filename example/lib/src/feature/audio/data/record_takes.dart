import 'dart:convert';

import 'package:content_model/content_model.dart'
    show KeyValueStore, StoredValue;
import 'package:l/l.dart';
import 'package:mpx_core/mpx_core.dart';

/// The recordings that wait to be sent, one for each chat, kept over a
/// restart with the kind that was recorded last.
///
/// What this run kept is answered from memory: a storage that fails loses the
/// next launch's copy, never a recording on screen.
final class RecordTakes implements RecordTakeStore {
  /// The takes in [storage]. One whose file [hasFile] does not find is not
  /// there. Unless they [outliveRun] the takes are this run's alone: a page's
  /// recording is gone with the page.
  RecordTakes({
    required KeyValueStore storage,
    required Future<bool> Function(String path) hasFile,
    this.outliveRun = true,
  }) : _storage = storage,
       _hasFile = hasFile;

  /// Whether a take is read back at the next launch.
  final bool outliveRun;

  static const String _namespace = 'record_takes';
  static const String _kinds = 'record_kinds';
  static const int _version = 1;
  static const RecordedTakeCodec _codec = RecordedTakeCodec();

  final KeyValueStore _storage;
  final Future<bool> Function(String path) _hasFile;
  // Null is a take forgotten.
  final Map<String, RecordedTake?> _$takes = {};
  final Map<String, RecordKind> _$chosen = {};

  @override
  Future<RecordedTake?> read(Object ownerKey) async {
    final key = '$ownerKey';
    final take = _$takes.containsKey(key)
        ? _$takes[key]
        : switch (outliveRun ? await _read(_namespace, key) : null) {
            final text? => _codec.tryDecode(text),
            null => null,
          };
    if (take == null || !await _hasFile(take.path)) return null;
    return take;
  }

  @override
  Future<void> write(Object ownerKey, RecordedTake take) async {
    _$takes['$ownerKey'] = take;
    if (!outliveRun) return;
    await _write(_namespace, '$ownerKey', _codec.encode(take));
  }

  @override
  Future<void> delete(Object ownerKey) async {
    _$takes['$ownerKey'] = null;
    try {
      await _storage.remove(_namespace, '$ownerKey');
    } on Exception catch (error, stackTrace) {
      // Its file is the session's to delete, and a take without one is none.
      l.w('A recording was not forgotten: $error', stackTrace);
    }
  }

  @override
  Future<RecordKind?> readKind(Object ownerKey) async {
    if (_$chosen['$ownerKey'] case final kind?) return kind;
    return RecordKind.values.asNameMap()[await _read(_kinds, '$ownerKey')];
  }

  @override
  Future<void> writeKind(Object ownerKey, RecordKind kind) async {
    _$chosen['$ownerKey'] = kind;
    await _write(_kinds, '$ownerKey', kind.name);
  }

  Future<String?> _read(String namespace, String key) async {
    try {
      final stored = await _storage.read(namespace, key);
      return stored?.version == _version ? stored?.value : null;
    } on Exception catch (error, stackTrace) {
      l.w('A recording was not read: $error', stackTrace);
      return null;
    }
  }

  Future<void> _write(String namespace, String key, String value) async {
    try {
      await _storage.write(
        namespace,
        key,
        StoredValue(value, version: _version),
      );
    } on Exception catch (error, stackTrace) {
      // This run has it.
      l.w('A recording was not kept: $error', stackTrace);
    }
  }
}

/// A take as text, without what was said in it.
final class RecordedTakeCodec {
  /// The codec.
  const RecordedTakeCodec();

  /// [take] as text.
  String encode(RecordedTake take) => jsonEncode({
    'path': take.path,
    'kind': take.kind.name,
    'duration': take.duration.inMicroseconds,
    'waveform': take.waveform,
    if (take.trim case RecordTrim(:final start, :final end))
      'trim': [start.inMicroseconds, end.inMicroseconds],
    if (take.viewOnce) 'once': true,
    if (take.cover case final cover?) 'cover': base64Encode(cover),
  });

  /// The take in [text]; null for a text that has none.
  RecordedTake? tryDecode(String text) {
    try {
      return switch (jsonDecode(text)) {
        {
              'path': final String path,
              'kind': final String kind,
              'duration': final int duration,
              'waveform': final List<Object?> waveform,
            } &&
            final Map<String, Object?> map =>
          RecordedTake(
            path: path,
            kind: RecordKind.values.byName(kind),
            duration: Duration(microseconds: duration),
            waveform: waveform.cast<int>().toList(growable: false),
            trim: switch (map['trim']) {
              [final int start, final int end] => RecordTrim(
                Duration(microseconds: start),
                Duration(microseconds: end),
              ),
              _ => null,
            },
            viewOnce: map['once'] == true,
            cover: switch (map['cover']) {
              final String cover => base64Decode(cover),
              _ => null,
            },
          ),
        _ => null,
      };
    } on Object catch (error, stackTrace) {
      l.w('A recording was not understood: $error', stackTrace);
      return null;
    }
  }
}
