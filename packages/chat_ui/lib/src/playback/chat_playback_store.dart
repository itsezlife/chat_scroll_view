import 'dart:async';

import 'package:chat_ui/src/playback/playback_memory_codec.dart';
import 'package:content_model/content_model.dart'
    show KeyValueStore, StoredValue;
import 'package:mpx_player/mpx_player.dart';

/// What the shared player remembers over a restart, in the host's
/// [KeyValueStore]: the speed of each slot and how far long items got.
///
/// It is read whole by [load], before the player is made, and answers from
/// memory. Writes go behind: what is kept in one go is one write, one write at
/// a time. One that failed is made up for by the next.
final class ChatPlaybackStore implements PlaybackStore {
  ChatPlaybackStore._(
    this._storage,
    this._namespace,
    this._memory,
    this.maxPositions,
  );

  static const String _name = 'playback';
  static const int _version = 1;
  static const PlaybackMemoryCodec _codec = PlaybackMemoryCodec();

  /// Reads what [storage] has under [namespace], which is this store's alone.
  /// A record it cannot read is as none. Fails when the storage does.
  static Future<ChatPlaybackStore> load(
    KeyValueStore storage, {
    required String namespace,
    int maxPositions = 100,
  }) async {
    final stored = await storage.read(namespace, _name);
    final text = stored?.version == _version ? stored!.value : '{}';
    return ChatPlaybackStore._(
      storage,
      namespace,
      _codec.decode(text),
      maxPositions,
    );
  }

  final KeyValueStore _storage;
  final String _namespace;
  final PlaybackMemory _memory;

  /// The most places kept; the one kept longest ago makes room.
  final int maxPositions;

  bool _isDirty = false;
  bool _isWriting = false;

  @override
  PlaybackKeptSpeed? speedOf(PlaybackSlotKind slot) => _memory.speeds[slot];

  @override
  void keepSpeed(PlaybackSlotKind slot, PlaybackKeptSpeed speed) {
    _memory.speeds[slot] = speed;
    _changed();
  }

  @override
  Duration? positionOf(PlaybackItemKey key) => _memory.positions[key];

  @override
  void keepPosition(PlaybackItemKey key, Duration position) {
    final positions = _memory.positions
      ..remove(key)
      ..[key] = position;
    if (positions.length > maxPositions) positions.remove(positions.keys.first);
    _changed();
  }

  @override
  void forgetPosition(PlaybackItemKey key) {
    if (_memory.positions.remove(key) != null) _changed();
  }

  void _changed() {
    _isDirty = true;
    if (_isWriting) return;
    _isWriting = true;
    scheduleMicrotask(_write);
  }

  Future<void> _write() async {
    while (_isDirty) {
      _isDirty = false;
      try {
        await _storage.write(
          _namespace,
          _name,
          StoredValue(_codec.encode(_memory), version: _version),
        );
      } on Exception {
        // The memory has it all, and the next change writes it all.
      }
    }
    _isWriting = false;
  }
}
