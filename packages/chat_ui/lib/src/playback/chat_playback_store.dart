import 'dart:async';

import 'package:chat_ui/src/playback/playback_memory_codec.dart';
import 'package:content_model/content_model.dart'
    show KeyValueStore, LatestMap, WriteBehindRecord;
import 'package:mpx_player/mpx_player.dart';

/// What the shared player remembers over a restart, in the host's
/// [KeyValueStore]: the speed of each slot and how far long items got.
///
/// It answers from memory at once, so the player need not wait for the
/// device: until [load] has read the record nothing is remembered, and what
/// is kept or forgotten meanwhile wins over it. Writes go behind
/// ([WriteBehindRecord]).
final class ChatPlaybackStore implements PlaybackStore {
  /// A memory that has read nothing yet, of what is under [namespace], which
  /// is this store's alone; [load] reads it. At most [maxPositions] places are
  /// kept: the one kept longest ago makes room.
  ChatPlaybackStore({required String namespace, int maxPositions = 100})
    : _positions = LatestMap(limit: maxPositions) {
    _record = WriteBehindRecord(
      namespace: namespace,
      key: 'playback',
      version: 1,
      codec: const PlaybackMemoryCodec(),
      current: () =>
          (speeds: _speeds, positions: Map.fromEntries(_positions.entries)),
      merge: _merge,
    );
  }

  late final WriteBehindRecord<PlaybackMemory> _record;
  final Map<PlaybackSlotKind, PlaybackKeptSpeed> _speeds = {};
  final LatestMap<PlaybackItemKey, Duration> _positions;

  // The places forgotten before the record was read.
  final Set<PlaybackItemKey> _forgotten = {};

  /// Reads what [storage] has, and keeps there from now on. Never fails.
  Future<void> load(KeyValueStore storage) => _record.load(storage);

  void _merge(PlaybackMemory kept) {
    kept.speeds.forEach((slot, speed) => _speeds[slot] ??= speed);
    _positions.addOlder(
      kept.positions.entries.where((entry) => !_forgotten.contains(entry.key)),
    );
    _forgotten.clear();
  }

  @override
  PlaybackKeptSpeed? speedOf(PlaybackSlotKind slot) => _speeds[slot];

  @override
  void keepSpeed(PlaybackSlotKind slot, PlaybackKeptSpeed speed) {
    _speeds[slot] = speed;
    unawaited(_record.changed());
  }

  @override
  Duration? positionOf(PlaybackItemKey key) => _positions[key];

  @override
  void keepPosition(PlaybackItemKey key, Duration position) {
    _forgotten.remove(key);
    _positions.keep(key, position);
    unawaited(_record.changed());
  }

  @override
  void forgetPosition(PlaybackItemKey key) {
    final wasKept = _positions.forget(key) != null;
    // The record may have one: it is written without it.
    final mayBeKept = !_record.isRead && _forgotten.add(key);
    if (wasKept || mayBeKept) unawaited(_record.changed());
  }
}
