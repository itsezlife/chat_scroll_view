import 'dart:convert';

import 'package:content_model/src/identity/content_descriptor.dart';
import 'package:content_model/src/identity/content_descriptor_codec.dart';
import 'package:content_model/src/identity/content_key.dart';
import 'package:content_model/src/media/audio_details.dart';
import 'package:content_model/src/media/media_item.dart';
import 'package:content_model/src/media/media_item_id.dart';
import 'package:content_model/src/media/media_item_kind.dart';
import 'package:content_model/src/media/media_lifetime.dart';
import 'package:content_model/src/media/waveform.dart';

/// [MediaItem] ↔ a JSON-ready map: the stored form of a message's media
/// item, with everything its cells draw from before any byte loads.
///
/// ## Format
///
/// One object per item:
///
/// | Key | Value |
/// |---|---|
/// | `id` | [MediaItemId]'s string form (`item:a1`, `preview:photo:42`) |
/// | `kind` | [MediaItemKind.value] |
/// | `spoiler` | `true`; left out when false |
/// | `lifetime` | `"once"`, or a number of seconds above zero; left out for an item that stays |
/// | `audio` | the [AudioDetails]; left out without any |
/// | `descriptor` | the [ContentDescriptor], in [ContentDescriptorCodec]'s form |
///
/// The audio details are an object of their own, told apart by `type`:
///
/// | `type` | Other keys |
/// |---|---|
/// | `voice` | `waveform`: the packed bytes of the [Waveform], base64 |
/// | `track` | `title`, `performer`: strings; `cover`: [ContentKey.encoded]; each left out when the file has none |
///
/// The format carries no version of its own: a record that embeds it is
/// versioned, and a change here is a new version of that record.
///
/// ## Decoding
///
/// A kind the build does not know reads as the model reads one
/// ([MediaItemKind.fromValue]), and audio details of a type it does not know
/// as none: an older build still shows a newer item. A record without
/// `lifetime` or `audio` is an item that stays, without details. A waveform
/// of any length reads. Every other unexpected input (a missing id or descriptor, a value of the
/// wrong type, details that are not the kind's, a descriptor
/// [ContentDescriptorCodec] rejects) throws a [FormatException] naming the field.
final class MediaItemCodec extends Codec<MediaItem, Map<String, Object?>> {
  /// The codec.
  const MediaItemCodec();

  @override
  Converter<MediaItem, Map<String, Object?>> get encoder => const _Encoder();

  @override
  Converter<Map<String, Object?>, MediaItem> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String id = 'id';
  static const String kind = 'kind';
  static const String spoiler = 'spoiler';
  static const String lifetime = 'lifetime';
  static const String audio = 'audio';
  static const String type = 'type';
  static const String waveform = 'waveform';
  static const String title = 'title';
  static const String performer = 'performer';
  static const String cover = 'cover';
  static const String descriptor = 'descriptor';
}

abstract final class _Value {
  static const String once = 'once';
  static const String voice = 'voice';
  static const String track = 'track';
}

final class _Encoder extends Converter<MediaItem, Map<String, Object?>> {
  const _Encoder();

  @override
  Map<String, Object?> convert(MediaItem input) => {
    _Key.id: input.id.toString(),
    _Key.kind: input.kind.value,
    if (input.spoiler) _Key.spoiler: true,
    _Key.lifetime: ?switch (input.lifetime) {
      MediaLifetime$None() => null,
      MediaLifetime$Once() => _Value.once,
      MediaLifetime$Seconds(:final seconds) => seconds,
    },
    if (input.audio case final audio?) _Key.audio: _audio(audio),
    _Key.descriptor: const ContentDescriptorCodec().encode(input.descriptor),
  };

  static Map<String, Object?> _audio(AudioDetails details) => switch (details) {
    AudioDetails$Voice(:final waveform) => {
      _Key.type: _Value.voice,
      _Key.waveform: base64Encode(waveform.bytes),
    },
    AudioDetails$Track(:final title, :final performer, :final cover) => {
      _Key.type: _Value.track,
      _Key.title: ?title,
      _Key.performer: ?performer,
      _Key.cover: ?cover?.encoded,
    },
  };
}

final class _Decoder extends Converter<Map<String, Object?>, MediaItem> {
  const _Decoder();

  @override
  MediaItem convert(Map<String, Object?> input) {
    final id = switch (input[_Key.id]) {
      final String text => MediaItemId.tryParse(text) ?? _bad(_Key.id),
      null => _missing(_Key.id),
      _ => _bad(_Key.id),
    };
    final descriptor = switch (input[_Key.descriptor]) {
      final Map<String, Object?> map => const ContentDescriptorCodec().decode(
        map,
      ),
      null => _missing(_Key.descriptor),
      _ => _bad(_Key.descriptor),
    };
    final kind = MediaItemKind.fromValue(_string(input, _Key.kind));
    return MediaItem(
      id: id,
      descriptor: descriptor,
      kind: kind,
      spoiler: switch (input[_Key.spoiler]) {
        null => false,
        final bool flag => flag,
        _ => _bad(_Key.spoiler),
      },
      lifetime: switch (input[_Key.lifetime]) {
        null => MediaLifetime.none,
        _Value.once => MediaLifetime.once,
        final int seconds when seconds > 0 => MediaLifetime.seconds(seconds),
        _ => _bad(_Key.lifetime),
      },
      audio: switch (input[_Key.audio]) {
        null => null,
        final Map<String, Object?> map => _audio(map, kind),
        _ => _bad(_Key.audio),
      },
    );
  }

  static AudioDetails? _audio(Map<String, Object?> map, MediaItemKind kind) =>
      switch (_string(map, _Key.type)) {
        // A kind of a newer build may carry details this one knows, but it
        // is drawn as a file here, which has none.
        _ when kind.isCustom => null,
        _Value.voice when kind == MediaItemKind.voice => AudioDetails.voice(
          _waveform(_string(map, _Key.waveform)),
        ),
        _Value.track when kind == MediaItemKind.audio => AudioDetails.track(
          title: _string(map, _Key.title),
          performer: _string(map, _Key.performer),
          cover: switch (_string(map, _Key.cover)) {
            null => null,
            final text => ContentKey.tryParse(text) ?? _bad(_Key.cover),
          },
        ),
        _Value.voice || _Value.track => _bad(_Key.audio),
        null => _missing(_Key.type),
        _ => null,
      };

  static Waveform _waveform(String? text) {
    if (text == null) _missing(_Key.waveform);
    try {
      return Waveform(base64Decode(text));
    } on FormatException {
      _bad(_Key.waveform);
    }
  }

  static String? _string(Map<String, Object?> map, String field) =>
      switch (map[field]) {
        null => null,
        final String text => text,
        _ => _bad(field),
      };

  static Never _missing(String field) =>
      throw FormatException('Media item field "$field" is missing');

  static Never _bad(String field) =>
      throw FormatException('Media item field "$field" is not valid');
}
