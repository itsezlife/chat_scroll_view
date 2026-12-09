import 'dart:convert';
import 'dart:typed_data';

import 'package:content_model/src/identity/content_descriptor.dart';
import 'package:content_model/src/identity/content_key.dart';
import 'package:content_model/src/media/media_item.dart';
import 'package:content_model/src/media/media_item_id.dart';
import 'package:content_model/src/media/media_item_kind.dart';
import 'package:content_model/src/pack/pack.dart';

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
/// | `descriptor` | the [ContentDescriptor], below |
///
/// The descriptor, every fact left out at its default (false, null,
/// `unknown`):
///
/// | Key | Value |
/// |---|---|
/// | `key` | [ContentKey.encoded] |
/// | `semanticKind` / `mediaForm` | [SemanticKind.value] / [MediaForm.value] |
/// | `animated`, `tintable`, `locked`, `streamable` | `true` |
/// | `size` | `[width, height]`, positive integers |
/// | `byteSize` | a non-negative integer |
/// | `durationUs` | the duration in microseconds, an integer |
/// | `thumbnail` | the [ThumbnailRef], a string |
/// | `preview` | `{"raster": base64}` or `{"outline": path, "box": [w, h]}` |
/// | `spokenName`, `shortcode`, `pack`, `fileName`, `mimeType`, `emoji` | strings |
///
/// The format carries no version of its own: a record that embeds it is
/// versioned, and a change here is a new version of that record.
///
/// ## Decoding
///
/// A kind, semantic kind or media form the build does not know reads as the
/// model reads one ([MediaItemKind.fromValue], [SemanticKind.fromValue],
/// [MediaForm.fromValue]): an older build still shows a newer item. Every
/// other unexpected input (a missing id or key, a value of the wrong type, a
/// size that is not two positive integers, a negative byte size, a preview
/// that is not base64) throws a [FormatException] naming the field.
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
  static const String key = 'key';
  static const String semanticKind = 'semanticKind';
  static const String mediaForm = 'mediaForm';
  static const String animated = 'animated';
  static const String tintable = 'tintable';
  static const String locked = 'locked';
  static const String streamable = 'streamable';
  static const String size = 'size';
  static const String byteSize = 'byteSize';
  static const String durationUs = 'durationUs';
  static const String thumbnail = 'thumbnail';
  static const String preview = 'preview';
  static const String raster = 'raster';
  static const String outline = 'outline';
  static const String box = 'box';
  static const String spokenName = 'spokenName';
  static const String shortcode = 'shortcode';
  static const String pack = 'pack';
  static const String fileName = 'fileName';
  static const String mimeType = 'mimeType';
  static const String emoji = 'emoji';
}

final class _Encoder extends Converter<MediaItem, Map<String, Object?>> {
  const _Encoder();

  @override
  Map<String, Object?> convert(MediaItem input) => {
    _Key.id: input.id.toString(),
    _Key.kind: input.kind.value,
    if (input.spoiler) _Key.spoiler: true,
    _Key.descriptor: _descriptor(input.descriptor),
  };

  static Map<String, Object?> _descriptor(ContentDescriptor d) => {
    _Key.key: d.key.encoded,
    if (d.semanticKind != SemanticKind.unknown)
      _Key.semanticKind: d.semanticKind.value,
    if (d.mediaForm != MediaForm.unknown) _Key.mediaForm: d.mediaForm.value,
    if (d.animated) _Key.animated: true,
    if (d.tintable) _Key.tintable: true,
    if (d.locked) _Key.locked: true,
    if (d.streamable) _Key.streamable: true,
    if (d.size case final size?) _Key.size: _size(size),
    _Key.byteSize: ?d.byteSize,
    _Key.durationUs: ?d.duration?.inMicroseconds,
    _Key.thumbnail: ?d.thumbnail?.value,
    if (d.preview case final preview?) _Key.preview: _preview(preview),
    _Key.spokenName: ?d.spokenName,
    _Key.shortcode: ?d.shortcode,
    _Key.pack: ?d.pack?.value,
    _Key.fileName: ?d.fileName,
    _Key.mimeType: ?d.mimeType,
    _Key.emoji: ?d.emoji,
  };

  static List<int> _size(ContentSize size) => [size.width, size.height];

  static Map<String, Object?> _preview(ContentPreview preview) =>
      switch (preview) {
        ContentPreview$Raster(:final encoded) => {
          _Key.raster: base64Encode(encoded),
        },
        ContentPreview$Outline(:final pathData, :final viewBox) => {
          _Key.outline: pathData,
          _Key.box: _size(viewBox),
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
      final Map<String, Object?> map => _descriptor(map),
      null => _missing(_Key.descriptor),
      _ => _bad(_Key.descriptor),
    };
    return MediaItem(
      id: id,
      descriptor: descriptor,
      kind: MediaItemKind.fromValue(_string(input, _Key.kind)),
      spoiler: _flag(input, _Key.spoiler),
    );
  }

  static ContentDescriptor _descriptor(Map<String, Object?> map) =>
      ContentDescriptor(
        key: switch (map[_Key.key]) {
          final String text => ContentKey.tryParse(text) ?? _bad(_Key.key),
          null => _missing(_Key.key),
          _ => _bad(_Key.key),
        },
        semanticKind: SemanticKind.fromValue(_string(map, _Key.semanticKind)),
        mediaForm: MediaForm.fromValue(_string(map, _Key.mediaForm)),
        animated: _flag(map, _Key.animated),
        tintable: _flag(map, _Key.tintable),
        locked: _flag(map, _Key.locked),
        streamable: _flag(map, _Key.streamable),
        size: switch (map[_Key.size]) {
          null => null,
          final Object value => _size(value, _Key.size),
        },
        byteSize: switch (map[_Key.byteSize]) {
          null => null,
          final int bytes when bytes >= 0 => bytes,
          _ => _bad(_Key.byteSize),
        },
        duration: switch (map[_Key.durationUs]) {
          null => null,
          final int us => Duration(microseconds: us),
          _ => _bad(_Key.durationUs),
        },
        thumbnail: switch (_string(map, _Key.thumbnail)) {
          final ref? => ThumbnailRef(ref),
          null => null,
        },
        preview: switch (map[_Key.preview]) {
          null => null,
          final Map<String, Object?> preview => _preview(preview),
          _ => _bad(_Key.preview),
        },
        spokenName: _string(map, _Key.spokenName),
        shortcode: _string(map, _Key.shortcode),
        pack: switch (_string(map, _Key.pack)) {
          final pack? => PackId(pack),
          null => null,
        },
        fileName: _string(map, _Key.fileName),
        emoji: _string(map, _Key.emoji),
        mimeType: _string(map, _Key.mimeType),
      );

  static ContentSize _size(Object value, String field) => switch (value) {
    [final int width, final int height] when width > 0 && height > 0 =>
      ContentSize(width, height),
    _ => _bad(field),
  };

  static ContentPreview _preview(Map<String, Object?> map) {
    switch (map) {
      case {_Key.raster: final String encoded}:
        final Uint8List bytes;
        try {
          bytes = base64Decode(encoded);
        } on FormatException {
          return _bad(_Key.preview);
        }
        return ContentPreview.raster(bytes);
      case {_Key.outline: final String path, _Key.box: final Object box}:
        return ContentPreview.outline(path, _size(box, _Key.preview));
      default:
        return _bad(_Key.preview);
    }
  }

  static String? _string(Map<String, Object?> map, String field) =>
      switch (map[field]) {
        null => null,
        final String text => text,
        _ => _bad(field),
      };

  static bool _flag(Map<String, Object?> map, String field) =>
      switch (map[field]) {
        null => false,
        final bool flag => flag,
        _ => _bad(field),
      };

  static Never _missing(String field) =>
      throw FormatException('Media item field "$field" is missing');

  static Never _bad(String field) =>
      throw FormatException('Media item field "$field" is not valid');
}
