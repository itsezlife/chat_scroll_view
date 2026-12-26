import 'dart:convert';

import 'package:mpx_player/mpx_player.dart';

/// What a player remembers: a speed per slot and a place per item, the one
/// kept longest ago first.
typedef PlaybackMemory = ({
  Map<PlaybackSlotKind, PlaybackKeptSpeed> speeds,
  Map<PlaybackItemKey, Duration> positions,
});

/// [PlaybackMemory] ↔ JSON.
///
/// ```json
/// {"speeds": {"voice": {"speed": 1.5, "other": 1.5}},
///  "positions": [{"owner": "…", "id": "…", "at": 420250}]}
/// ```
///
/// `at` is in milliseconds. An entry that cannot be read is left out; text
/// that is no such record throws a [FormatException].
final class PlaybackMemoryCodec extends Codec<PlaybackMemory, String> {
  /// Creates the codec.
  const PlaybackMemoryCodec();

  @override
  Converter<PlaybackMemory, String> get encoder => const _Encoder();

  @override
  Converter<String, PlaybackMemory> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String speeds = 'speeds';
  static const String speed = 'speed';
  static const String other = 'other';
  static const String positions = 'positions';
  static const String owner = 'owner';
  static const String id = 'id';
  static const String at = 'at';
}

final class _Encoder extends Converter<PlaybackMemory, String> {
  const _Encoder();

  @override
  String convert(PlaybackMemory input) => jsonEncode({
    _Key.speeds: {
      for (final MapEntry(key: slot, value: kept) in input.speeds.entries)
        slot.name: {_Key.speed: kept.speed, _Key.other: ?kept.other},
    },
    _Key.positions: [
      for (final MapEntry(:key, value: at) in input.positions.entries)
        {_Key.owner: key.owner, _Key.id: key.id, _Key.at: at.inMilliseconds},
    ],
  });
}

final class _Decoder extends Converter<String, PlaybackMemory> {
  const _Decoder();

  @override
  PlaybackMemory convert(String input) {
    final memory = (
      speeds: <PlaybackSlotKind, PlaybackKeptSpeed>{},
      positions: <PlaybackItemKey, Duration>{},
    );
    final json = switch (jsonDecode(input)) {
      final Map<String, Object?> json => json,
      _ => throw const FormatException('What a player remembers is no object'),
    };
    if (json case {_Key.speeds: final Map<String, Object?> speeds}) {
      for (final slot in PlaybackSlotKind.values) {
        if (speeds[slot.name]
            case {_Key.speed: final num speed} &&
                final Map<String, Object?> kept when speed > 0) {
          memory.speeds[slot] = PlaybackKeptSpeed(
            speed.toDouble(),
            other: switch (kept[_Key.other]) {
              final num other when other > 0 => other.toDouble(),
              _ => null,
            },
          );
        }
      }
    }
    if (json case {_Key.positions: final List<Object?> positions}) {
      for (final position in positions) {
        if (position case {
          _Key.owner: final String owner,
          _Key.id: final String id,
          _Key.at: final int at,
        }) {
          memory.positions[PlaybackItemKey(owner, id)] = Duration(
            milliseconds: at,
          );
        }
      }
    }
    return memory;
  }
}
