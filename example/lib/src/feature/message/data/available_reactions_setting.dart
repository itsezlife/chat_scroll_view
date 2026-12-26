import 'dart:convert';

import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:content_model/content_model.dart';

/// The server's last answer of which reactions there are, on this device: what
/// a launch shows until the server answers again.
abstract final class AvailableReactionsSetting {
  /// The record; none until a server has answered.
  static final SettingDeclaration<AvailableReactions> declaration =
      SettingDeclaration(
        namespace: 'available_reactions',
        key: 'last_answer',
        codec: const AvailableReactionsCodec().fuse(json),
        fallback: AvailableReactions.none,
      );
}

/// The available reactions ↔ a JSON list of their content keys' texts, in
/// order.
///
/// Decoding leaves out an entry that names no emoji; anything but a list
/// throws a [FormatException].
final class AvailableReactionsCodec extends Codec<AvailableReactions, Object?> {
  /// The codec.
  const AvailableReactionsCodec();

  @override
  Converter<AvailableReactions, Object?> get encoder => const _Encoder();

  @override
  Converter<Object?, AvailableReactions> get decoder => const _Decoder();
}

final class _Encoder extends Converter<AvailableReactions, Object?> {
  const _Encoder();

  @override
  Object? convert(AvailableReactions input) => [
    for (final reaction in input.order) reaction.key.encoded,
  ];
}

final class _Decoder extends Converter<Object?, AvailableReactions> {
  const _Decoder();

  @override
  AvailableReactions convert(Object? input) => switch (input) {
    final List<Object?> entries => AvailableReactions([
      for (final entry in entries)
        if (entry case final String text)
          if (ContentKey.tryParse(text) case final key?) Reaction.ofKey(key),
    ]),
    _ => throw const FormatException('The available reactions are a list'),
  };
}
