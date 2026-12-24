import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_sync_dto.dart';
import 'package:content_model/content_model.dart';

/// The demo backend's reactions as the domain's, and back.
///
/// On the wire a reaction is its content key's encoded text, dates are Unix
/// seconds, and a refusal is a slug. A count or a reactor whose reaction is
/// of a form this build does not know is left out and the rest is kept, as
/// the cache's codec does.
abstract final class BackendReactionsAdapter {
  /// A message's picture; null for none, and when nothing in it is known.
  static MessageReactions? pictureOf(BackendReactionsDto? dto) {
    if (dto == null) return null;
    final picture = MessageReactions(
      [for (final count in dto.counts) ?_countOf(count)],
      recent: reactorsOf(dto.recent),
      canSeeList: dto.canSeeList,
    );
    return picture.isEmpty ? null : picture;
  }

  /// Reactors, in their order.
  static List<Reactor> reactorsOf(List<BackendReactorDto> dtos) => [
    for (final dto in dtos)
      if (_reactionOf(dto.reaction) case final reaction?)
        Reactor(
          user: UserId(dto.userId),
          reaction: reaction,
          date: DateTime.fromMillisecondsSinceEpoch(
            dto.date * 1000,
            isUtc: true,
          ),
          unread: dto.unread,
          mine: dto.mine,
        ),
  ];

  /// [reaction] as the backend names it.
  static String textOf(Reaction reaction) => reaction.key.encoded;

  /// Why a reaction was refused, by the slug an action was rejected with;
  /// null for a refusal that is not the chat's rules (the message is gone,
  /// the user is not in the chat).
  static ReactionDenial? denialOf(String slug) => switch (slug) {
    'reactions_off' => ReactionDenial.off,
    'reaction_not_allowed' => ReactionDenial.notAllowed,
    'reaction_not_in_list' => ReactionDenial.notInChatList,
    'custom_reaction_unavailable' => ReactionDenial.customUnavailable,
    'reaction_limit' => ReactionDenial.distinctLimit,
    _ => null,
  };

  static ReactionCount? _countOf(BackendReactionCountDto dto) =>
      switch (_reactionOf(dto.reaction)) {
        final reaction? when dto.count > 0 => ReactionCount(
          reaction,
          count: dto.count,
          chosenOrder: dto.chosenOrder,
        ),
        _ => null,
      };

  static Reaction? _reactionOf(String text) =>
      switch (ContentKey.tryParse(text)) {
        final key? => Reaction.ofKey(key),
        null => null,
      };
}
