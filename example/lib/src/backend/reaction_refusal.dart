import 'package:content_model/content_model.dart' show ReactionDenial;

/// Why a server refused the user's reactions, by the code it rejected the
/// action with: every server names the refusals of a chat's rules alike.
abstract final class ReactionRefusal {
  /// The chat has no reactions.
  static const String off = 'reactions_off';

  /// The user may not react in the chat.
  static const String notAllowed = 'reaction_not_allowed';

  /// The chat takes other reactions than the one chosen.
  static const String notInList = 'reaction_not_in_list';

  /// The user may not choose a custom emoji.
  static const String customUnavailable = 'custom_reaction_unavailable';

  /// The message has as many different reactions as it takes.
  static const String distinctLimit = 'reaction_limit';

  /// The denial [code] stands for; null for a refusal that is not the chat's
  /// rules (the message is gone, the user is not in the chat).
  static ReactionDenial? denialOf(String code) => switch (code) {
    off => ReactionDenial.off,
    notAllowed => ReactionDenial.notAllowed,
    notInList => ReactionDenial.notInChatList,
    customUnavailable => ReactionDenial.customUnavailable,
    distinctLimit => ReactionDenial.distinctLimit,
    _ => null,
  };
}
