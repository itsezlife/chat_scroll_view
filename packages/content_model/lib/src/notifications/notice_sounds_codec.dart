import 'dart:convert';

import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/notifications/notice_sound.dart';
import 'package:content_model/src/sync/chat_summary.dart';

/// [NoticeSounds] ↔ a JSON object, for the host's store.
///
/// ```json
/// {
///   "direct": {"sound": "default"},
///   "group": {"sound": "tone", "id": "bell", "volume": 0.5},
///   "channel": {"sound": "none"},
///   "chats": {"42": {"sound": "none"}}
/// }
/// ```
///
/// A kind that sounds as the app does is left out, and so is `chats` when no
/// chat has a choice of its own: the choices of a fresh device are `{}`.
/// `volume` is left out when none was chosen.
///
/// Reading, a key that is absent is the value left out, and a key not named
/// here is passed over. A value of another type, a `sound` of no known name,
/// a tone with no `id` or a `volume` outside 0 to 1 throws a
/// [FormatException] that names the field.
///
/// ```dart
/// final text = json.encode(const NoticeSoundsCodec().encode(sounds));
/// ```
final class NoticeSoundsCodec
    extends Codec<NoticeSounds, Map<String, Object?>> {
  /// Creates the codec.
  const NoticeSoundsCodec();

  @override
  Converter<NoticeSounds, Map<String, Object?>> get encoder => const _Encoder();

  @override
  Converter<Map<String, Object?>, NoticeSounds> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String chats = 'chats';
  static const String sound = 'sound';
  static const String id = 'id';
  static const String volume = 'volume';

  static String ofKind(ChatKind kind) => switch (kind) {
    ChatKind.direct => 'direct',
    ChatKind.group => 'group',
    ChatKind.channel => 'channel',
  };
}

abstract final class _Sound {
  static const String standard = 'default';
  static const String none = 'none';
  static const String tone = 'tone';
}

final class _Encoder extends Converter<NoticeSounds, Map<String, Object?>> {
  const _Encoder();

  @override
  Map<String, Object?> convert(NoticeSounds input) => {
    for (final kind in ChatKind.values)
      if (input.forKind(kind) case final sound
          when sound != const NoticeSound.standard())
        _Key.ofKind(kind): _sound(sound),
    if (input.chats.isNotEmpty)
      _Key.chats: {
        for (final MapEntry(key: chat, value: sound) in input.chats.entries)
          chat.value: _sound(sound),
      },
  };

  static Map<String, Object?> _sound(NoticeSound sound) => {
    _Key.sound: switch (sound) {
      NoticeSound$Standard() => _Sound.standard,
      NoticeSound$None() => _Sound.none,
      NoticeSound$Tone() => _Sound.tone,
    },
    if (sound case NoticeSound$Tone(:final id)) _Key.id: id.value,
    _Key.volume: ?sound.volume,
  };
}

final class _Decoder extends Converter<Map<String, Object?>, NoticeSounds> {
  const _Decoder();

  @override
  NoticeSounds convert(Map<String, Object?> input) {
    NoticeSound ofKind(ChatKind kind) => switch (_Key.ofKind(kind)) {
      final key when input[key] == null => const NoticeSound.standard(),
      final key => _sound(input[key], key),
    };
    return NoticeSounds(
      direct: ofKind(ChatKind.direct),
      group: ofKind(ChatKind.group),
      channel: ofKind(ChatKind.channel),
      chats: switch (input[_Key.chats]) {
        null => const {},
        final Map<String, Object?> chats => Map.unmodifiable({
          for (final MapEntry(key: chat, :value) in chats.entries)
            CachedChatId(chat): _sound(value, '${_Key.chats}.$chat'),
        }),
        final other => throw FormatException(
          '"${_Key.chats}" is not an object',
          other,
        ),
      },
    );
  }

  static NoticeSound _sound(Object? value, String path) {
    if (value is! Map<String, Object?>) {
      throw FormatException('"$path" is not an object', value);
    }
    final volume = switch (value[_Key.volume]) {
      null => null,
      final num volume when volume >= 0 && volume <= 1 => volume.toDouble(),
      final other => throw FormatException(
        '"$path.${_Key.volume}" is not a number from 0 to 1',
        other,
      ),
    };
    return switch (value[_Key.sound]) {
      _Sound.standard => NoticeSound.standard(volume: volume),
      _Sound.none => const NoticeSound.none(),
      _Sound.tone => switch (value[_Key.id]) {
        final String id when id.isNotEmpty => NoticeSound.tone(
          NoticeToneId(id),
          volume: volume,
        ),
        final other => throw FormatException(
          '"$path.${_Key.id}" is not the id of a tone',
          other,
        ),
      },
      final other => throw FormatException(
        '"$path.${_Key.sound}" is not a known sound',
        other,
      ),
    };
  }
}
