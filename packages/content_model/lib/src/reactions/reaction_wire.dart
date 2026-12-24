import 'dart:convert';
import 'dart:typed_data';

import 'package:content_model/src/identity/content_key.dart';
import 'package:content_model/src/reactions/reaction.dart';

/// What the reaction codecs' JSON shares: the envelope with its version,
/// and a reaction as its key's encoded text. Internal: not exported from
/// the package barrel.
abstract final class ReactionWire {
  static const int _version = 1;
  static const String _versionKey = 'v';

  /// [fields] as the bytes of one versioned JSON object.
  static Uint8List encode(Map<String, Object?> fields) =>
      utf8.encode(jsonEncode({_versionKey: _version, ...fields}));

  /// The fields of [bytes]; throws a [FormatException] for anything but
  /// this version's JSON object.
  static Map<String, Object?> decode(Uint8List bytes) =>
      switch (jsonDecode(utf8.decode(bytes))) {
        final Map<String, Object?> fields
            when fields[_versionKey] == _version =>
          fields,
        _ => throw const FormatException('Not a reactions object of version 1'),
      };

  /// The text of [reaction].
  static String textOf(Reaction reaction) => reaction.key.encoded;

  /// The reaction [text] names, or null for a form of a later build; throws
  /// a [FormatException] when it is no text.
  static Reaction? reactionOf(Object? text) => switch (text) {
    final String text => switch (ContentKey.tryParse(text)) {
      final key? => Reaction.ofKey(key),
      null => null,
    },
    _ => throw FormatException('Not a reaction', text),
  };
}
