import 'dart:convert';
import 'dart:typed_data';

import 'package:content_model/src/reactions/message_reactions_codec.dart';
import 'package:content_model/src/reactions/reaction.dart';
import 'package:content_model/src/reactions/reaction_wire.dart';

/// One user's reactions to a message as bytes and back: what an action
/// journal keeps of a choice on its way to the server.
/// ([MessageReactionsCodec] is the whole picture's.)
///
/// Encoding: UTF-8 JSON, the reactions in the order chosen, each as its
/// content key's encoded text:
///
/// ```json
/// {"v": 1, "set": ["<key>", "<key>"]}
/// ```
///
/// Decoding: a reaction of a form this build does not know is left out and
/// the rest is kept; unknown fields are ignored. Anything else that is not
/// this form throws a [FormatException].
final class ReactionSetCodec extends Codec<List<Reaction>, Uint8List> {
  /// The one codec; it holds no state.
  const ReactionSetCodec();

  @override
  Converter<List<Reaction>, Uint8List> get encoder => const _Encoder();

  @override
  Converter<Uint8List, List<Reaction>> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String set = 'set';
}

final class _Encoder extends Converter<List<Reaction>, Uint8List> {
  const _Encoder();

  @override
  Uint8List convert(List<Reaction> input) => ReactionWire.encode({
    _Key.set: [for (final reaction in input) ReactionWire.textOf(reaction)],
  });
}

final class _Decoder extends Converter<Uint8List, List<Reaction>> {
  const _Decoder();

  @override
  List<Reaction> convert(Uint8List input) =>
      switch (ReactionWire.decode(input)) {
        {_Key.set: final List<Object?> set} => List.unmodifiable([
          for (final text in set) ?ReactionWire.reactionOf(text),
        ]),
        _ => throw const FormatException('A reaction set without its set'),
      };
}
