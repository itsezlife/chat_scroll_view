import 'dart:convert';
import 'dart:typed_data';

import 'package:content_model/src/presence/user_status.dart';
import 'package:content_model/src/reactions/message_reactions.dart';
import 'package:content_model/src/reactions/reaction_set_codec.dart';
import 'package:content_model/src/reactions/reaction_wire.dart';

/// A message's whole reaction picture as bytes and back: what a message
/// cache keeps in one column. ([ReactionSetCodec] is the user's own set's.)
///
/// Encoding: UTF-8 JSON; reactions as their content key's encoded text,
/// dates in microseconds since the epoch, flags only when true:
///
/// ```json
/// {
///   "v": 1,
///   "counts": [{"r": "<key>", "n": 3, "own": 0}],
///   "recent": [{"u": 7, "r": "<key>", "at": 0, "unread": true, "mine": true}],
///   "list": true
/// }
/// ```
///
/// `own` is the place among the user's own, absent when the reaction is not
/// theirs.
///
/// Decoding: a count or a reactor whose reaction is of a form this build
/// does not know is left out and the rest is kept; unknown fields are
/// ignored. Anything else that is not this form throws a [FormatException];
/// a cache then treats the message as one without a picture.
final class MessageReactionsCodec extends Codec<MessageReactions, Uint8List> {
  /// The one codec; it holds no state.
  const MessageReactionsCodec();

  @override
  Converter<MessageReactions, Uint8List> get encoder => const _Encoder();

  @override
  Converter<Uint8List, MessageReactions> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String counts = 'counts';
  static const String recent = 'recent';
  static const String canSeeList = 'list';

  static const String reaction = 'r';
  static const String count = 'n';
  static const String chosenOrder = 'own';

  static const String user = 'u';
  static const String date = 'at';
  static const String unread = 'unread';
  static const String mine = 'mine';
}

final class _Encoder extends Converter<MessageReactions, Uint8List> {
  const _Encoder();

  @override
  Uint8List convert(MessageReactions input) => ReactionWire.encode({
    _Key.counts: [
      for (final entry in input.counts)
        {
          _Key.reaction: ReactionWire.textOf(entry.reaction),
          _Key.count: entry.count,
          _Key.chosenOrder: ?entry.chosenOrder,
        },
    ],
    if (input.recent.isNotEmpty)
      _Key.recent: [
        for (final reactor in input.recent)
          {
            _Key.user: reactor.user.value,
            _Key.reaction: ReactionWire.textOf(reactor.reaction),
            _Key.date: reactor.date.microsecondsSinceEpoch,
            if (reactor.unread) _Key.unread: true,
            if (reactor.mine) _Key.mine: true,
          },
      ],
    if (input.canSeeList) _Key.canSeeList: true,
  });
}

final class _Decoder extends Converter<Uint8List, MessageReactions> {
  const _Decoder();

  @override
  MessageReactions convert(Uint8List input) {
    final fields = ReactionWire.decode(input);
    return switch ((fields[_Key.counts], fields[_Key.recent] ?? const [])) {
      (final List<Object?> counts, final List<Object?> recent) =>
        MessageReactions(
          [for (final entry in counts) ?_count(entry)],
          recent: [for (final entry in recent) ?_reactor(entry)],
          canSeeList: fields[_Key.canSeeList] == true,
        ),
      _ => throw const FormatException('A reaction picture without its lists'),
    };
  }

  ReactionCount? _count(Object? json) => switch (json) {
    {_Key.reaction: final Object text, _Key.count: final int count}
        when count > 0 =>
      switch ((ReactionWire.reactionOf(text), json[_Key.chosenOrder])) {
        (final reaction?, final int? order) => ReactionCount(
          reaction,
          count: count,
          chosenOrder: order,
        ),
        (null, _) => null,
        _ => throw FormatException('Not a reaction count', json),
      },
    _ => throw FormatException('Not a reaction count', json),
  };

  Reactor? _reactor(Object? json) => switch (json) {
    {
      _Key.user: final int user,
      _Key.reaction: final Object text,
      _Key.date: final int date,
    } =>
      switch (ReactionWire.reactionOf(text)) {
        final reaction? => Reactor(
          user: UserId(user),
          reaction: reaction,
          date: DateTime.fromMicrosecondsSinceEpoch(date, isUtc: true),
          unread: json[_Key.unread] == true,
          mine: json[_Key.mine] == true,
        ),
        null => null,
      },
    _ => throw FormatException('Not a reactor', json),
  };
}
