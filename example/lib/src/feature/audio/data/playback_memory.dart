import 'dart:developer' as dev;

import 'package:chat_ui/chat_ui.dart' show ChatPlaybackStore;
import 'package:content_model/content_model.dart' show KeyValueStore;
import 'package:flutter/foundation.dart';
import 'package:mpx_player/mpx_player.dart';

/// What the player remembers over a restart, read without the first frame
/// waiting.
///
/// A [PlaybackStore] answers at once, and the player is there before the
/// device's copy is read. Until [load] has it nothing is remembered; what is
/// kept meanwhile wins over the copy.
final class PlaybackMemory implements PlaybackStore {
  /// A memory that has read nothing yet; [load] reads it.
  PlaybackMemory();

  static const String _namespace = 'playback';

  final ValueNotifier<ChatPlaybackStore?> _$store = ValueNotifier(null);
  final Map<PlaybackSlotKind, PlaybackKeptSpeed> _$speeds = {};
  // Null is a place forgotten.
  final Map<PlaybackItemKey, Duration?> _$positions = {};

  /// Tells that the device's copy was read.
  Listenable get loaded => _$store;

  /// Reads what [storage] has. One that cannot be read leaves the memory to
  /// this run.
  Future<void> load(KeyValueStore storage) async {
    final ChatPlaybackStore store;
    try {
      store = await ChatPlaybackStore.load(storage, namespace: _namespace);
    } on Exception catch (error, stackTrace) {
      dev.log(
        'What the player remembers was not read',
        name: 'playback',
        error: error,
        stackTrace: stackTrace,
      );
      return;
    }
    _$speeds.forEach(store.keepSpeed);
    for (final MapEntry(:key, :value) in _$positions.entries) {
      value == null
          ? store.forgetPosition(key)
          : store.keepPosition(key, value);
    }
    _$speeds.clear();
    _$positions.clear();
    _$store.value = store;
  }

  @override
  PlaybackKeptSpeed? speedOf(PlaybackSlotKind slot) =>
      _$store.value?.speedOf(slot) ?? _$speeds[slot];

  @override
  void keepSpeed(PlaybackSlotKind slot, PlaybackKeptSpeed speed) =>
      switch (_$store.value) {
        final store? => store.keepSpeed(slot, speed),
        null => _$speeds[slot] = speed,
      };

  @override
  Duration? positionOf(PlaybackItemKey key) =>
      _$store.value?.positionOf(key) ?? _$positions[key];

  @override
  void keepPosition(PlaybackItemKey key, Duration position) =>
      switch (_$store.value) {
        final store? => store.keepPosition(key, position),
        null => _$positions[key] = position,
      };

  @override
  void forgetPosition(PlaybackItemKey key) => switch (_$store.value) {
    final store? => store.forgetPosition(key),
    null => _$positions[key] = null,
  };
}
