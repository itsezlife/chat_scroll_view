import 'dart:convert';
import 'dart:ui' show Size;

import 'package:chat_ui/src/floating/floating_media_place.dart';
import 'package:chat_ui/src/floating/floating_media_places.dart';

/// Kept places ↔ JSON.
///
/// ```json
/// [{"slot": "round", "width": 390, "height": 844, "right": true, "top": 72},
///  {"slot": "round", "right": true, "bottom": false, "area": "chat"}]
/// ```
///
/// Decoding is lenient: what cannot be read is left out, and text that is no
/// such record is no places.
final class FloatingMediaPlacesCodec
    extends Codec<Map<FloatingMediaPlaceKey, FloatingMediaPlace>, String> {
  /// Creates the codec.
  const FloatingMediaPlacesCodec();

  @override
  Converter<Map<FloatingMediaPlaceKey, FloatingMediaPlace>, String>
  get encoder => const _Encoder();

  @override
  Converter<String, Map<FloatingMediaPlaceKey, FloatingMediaPlace>>
  get decoder => const _Decoder();
}

abstract final class _Key {
  static const String slot = 'slot';
  static const String width = 'width';
  static const String height = 'height';
  static const String right = 'right';
  static const String top = 'top';
  static const String bottom = 'bottom';
  static const String area = 'area';
}

final class _Encoder
    extends Converter<Map<FloatingMediaPlaceKey, FloatingMediaPlace>, String> {
  const _Encoder();

  @override
  String convert(Map<FloatingMediaPlaceKey, FloatingMediaPlace> input) =>
      jsonEncode([
        for (final MapEntry(:key, value: place) in input.entries)
          {
            _Key.slot: key.slot,
            _Key.width: ?key.window?.width,
            _Key.height: ?key.window?.height,
            _Key.right: place.isRight,
            ...switch (place) {
              FloatingMediaPlace$Side(:final top) => {_Key.top: top},
              FloatingMediaPlace$Corner(:final isBottom, :final area) => {
                _Key.bottom: isBottom,
                _Key.area: ?area,
              },
            },
          },
      ]);
}

final class _Decoder
    extends Converter<String, Map<FloatingMediaPlaceKey, FloatingMediaPlace>> {
  const _Decoder();

  @override
  Map<FloatingMediaPlaceKey, FloatingMediaPlace> convert(String input) {
    final Object? json;
    try {
      json = jsonDecode(input);
    } on FormatException {
      return {};
    }
    final places = <FloatingMediaPlaceKey, FloatingMediaPlace>{};
    if (json is! List<Object?>) return places;
    for (final kept in json) {
      if (kept
          case {_Key.slot: final String slot, _Key.right: final bool isRight} &&
              final Map<String, Object?> fields) {
        final window = switch (fields) {
          {_Key.width: final num width, _Key.height: final num height} => Size(
            width.toDouble(),
            height.toDouble(),
          ),
          _ => null,
        };
        final place = switch (fields) {
          {_Key.top: final num top} => FloatingMediaPlace.side(
            isRight: isRight,
            top: top.toDouble(),
          ),
          {_Key.bottom: final bool isBottom} => FloatingMediaPlace.corner(
            isRight: isRight,
            isBottom: isBottom,
            area: switch (fields[_Key.area]) {
              final String area => area,
              _ => null,
            },
          ),
          _ => null,
        };
        if (place != null) places[(slot: slot, window: window)] = place;
      }
    }
    return places;
  }
}
