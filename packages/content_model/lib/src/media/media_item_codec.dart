import 'dart:convert';

import 'package:content_model/src/identity/content_descriptor.dart';
import 'package:content_model/src/identity/content_descriptor_codec.dart';
import 'package:content_model/src/media/media_item.dart';
import 'package:content_model/src/media/media_item_id.dart';
import 'package:content_model/src/media/media_item_kind.dart';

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
/// | `descriptor` | the [ContentDescriptor], in [ContentDescriptorCodec]'s form |
///
/// The format carries no version of its own: a record that embeds it is
/// versioned, and a change here is a new version of that record.
///
/// ## Decoding
///
/// A kind the build does not know reads as the model reads one
/// ([MediaItemKind.fromValue]): an older build still shows a newer item.
/// Every other unexpected input (a missing id or descriptor, a value of the
/// wrong type, a descriptor [ContentDescriptorCodec] rejects) throws a
/// [FormatException] naming the field.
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
  static const String descriptor = 'descriptor';
}

final class _Encoder extends Converter<MediaItem, Map<String, Object?>> {
  const _Encoder();

  @override
  Map<String, Object?> convert(MediaItem input) => {
    _Key.id: input.id.toString(),
    _Key.kind: input.kind.value,
    if (input.spoiler) _Key.spoiler: true,
    _Key.descriptor: const ContentDescriptorCodec().encode(input.descriptor),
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
    return MediaItem(
      id: id,
      descriptor: descriptor,
      kind: MediaItemKind.fromValue(switch (input[_Key.kind]) {
        null => null,
        final String text => text,
        _ => _bad(_Key.kind),
      }),
      spoiler: switch (input[_Key.spoiler]) {
        null => false,
        final bool flag => flag,
        _ => _bad(_Key.spoiler),
      },
    );
  }

  static Never _missing(String field) =>
      throw FormatException('Media item field "$field" is missing');

  static Never _bad(String field) =>
      throw FormatException('Media item field "$field" is not valid');
}
