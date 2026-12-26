import 'dart:convert';

import 'package:content_model/content_model.dart'
    show CachedChatId, KeyValueStore, StoredValue;
import 'package:flutter/foundation.dart';

/// The messages whose content was played once on this device and is gone.
///
/// The account's word is the message's own `contentOpened`, for every device.
/// This is the device's, until that one is here: a message played with no
/// server in reach stays over after a restart.
final class SpentContent extends ChangeNotifier {
  /// Nothing known yet; [load] reads what earlier runs spent.
  SpentContent();

  static const String _namespace = 'spent_content';
  static const String _name = 'messages';
  static const int _version = 1;

  final Map<CachedChatId, Set<int>> _$spent = {};
  KeyValueStore? _$storage;
  Future<void> _$writing = Future.value();
  bool _$dirty = false;
  bool _$disposed = false;

  /// Reads what [storage] has, and keeps there from now on. One that cannot
  /// be read leaves what this run spent.
  Future<void> load(KeyValueStore storage) async {
    final here = _$spent.isNotEmpty;
    try {
      final stored = await storage.read(_namespace, _name);
      if (_$disposed) return;
      if (stored?.version == _version) {
        _decode(
          stored!.value,
        ).forEach((chat, ids) => (_$spent[chat] ??= {}).addAll(ids));
      }
    } on Exception {
      if (_$disposed) return;
    }
    _$storage = storage;
    if (here || _$dirty) _write();
    notifyListeners();
  }

  /// Whether the content of the message [id] of [chat] is gone.
  bool has(CachedChatId chat, int id) => _$spent[chat]?.contains(id) ?? false;

  /// The content of the message [id] of [chat] is gone.
  void add(CachedChatId chat, int id) {
    if (!(_$spent[chat] ??= {}).add(id)) return;
    _write();
    notifyListeners();
  }

  void _write() {
    _$dirty = true;
    _$writing = _$writing.then((_) async {
      final storage = _$storage;
      if (!_$dirty || storage == null) return;
      _$dirty = false;
      try {
        await storage.write(
          _namespace,
          _name,
          StoredValue(
            jsonEncode({
              for (final MapEntry(:key, :value) in _$spent.entries)
                '$key': [...value],
            }),
            version: _version,
          ),
        );
      } on Exception {
        // The next one writes them all.
      }
    });
  }

  static Map<CachedChatId, Set<int>> _decode(String text) {
    try {
      return {
        for (final MapEntry(:key, :value)
            in (jsonDecode(text) as Map<String, Object?>).entries)
          if (value case final List<Object?> ids)
            CachedChatId(key): {...ids.whereType<int>()},
      };
    } on Object {
      return const {};
    }
  }

  @override
  void dispose() {
    _$disposed = true;
    super.dispose();
  }
}
