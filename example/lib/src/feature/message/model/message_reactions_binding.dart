import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ReactionChipPerson,
        ReactionChipPerson$Me,
        ReactionChipPerson$Member,
        ReactionChipPerson$Peer;
import 'package:chat_scroll_view_example/src/common/content/app_reaction_set.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_ui/chat_ui.dart'
    show
        ChatReactions,
        QuickReactionArea,
        ReactionFlight,
        UnreadReactionsController;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueChanged, immutable;
import 'package:flutter/widgets.dart' show Widget;

/// What the messages of one chat need to show their reactions and to take the
/// user's: beside `MessageBodyContext`'s media seams, the reactions'.
///
/// Without a [chat] a message shows the reactions it came with, and a press
/// on a chip does nothing.
@immutable
final class MessageReactionsBinding {
  /// The reactions of a chat of [kind], drawn with [set].
  const MessageReactionsBinding({
    this.chat,
    this.set = const AppReactionSet.none(),
    this.kind = ChatKind.direct,
    this.flight,
    this.unread,
    this.offeredAt,
    this.ownName,
    this.peerName,
    this.onOpenUser,
  });

  /// The chat's reactions, the user's pending choices over the server's.
  final ChatReactions? chat;

  /// The reactions there are, and what draws each.
  final AppReactionSet set;

  /// The kind of the chat, which orders the chips.
  final ChatKind kind;

  /// Takes a chosen reaction to its chip; null for a chat without one.
  final ReactionFlight? flight;

  /// The chat's unread reactions; null for a chat without a count of them.
  final UnreadReactionsController? unread;

  /// What the quick reaction control of the message at a row offers now, the
  /// quick reaction first; without it a message has no control.
  final List<Reaction> Function(int id)? offeredAt;

  /// The user's name, whose initial is on their reaction chips' picture; null
  /// for the app's word for them.
  final String? ownName;

  /// The other user's name in a direct chat; null for the app's word.
  final String? peerName;

  /// Opens a person who reacted; null opens nobody.
  final ValueChanged<ReactionChipPerson>? onOpenUser;

  /// The name of [person] in [l10n]'s language. The chat's rows name their
  /// senders, not their ids, so a member goes by the id.
  String nameOf(ReactionChipPerson person, AppLocalizations l10n) =>
      switch (person) {
        ReactionChipPerson$Me() => ownName ?? l10n.reactorOwnName,
        ReactionChipPerson$Peer() => peerName ?? l10n.reactorPeerName,
        ReactionChipPerson$Member(:final user) => l10n.reactorMember(
          user.value,
        ),
      };

  /// The bubble of the message at row [id], [own] when it is the user's,
  /// with its quick reaction control.
  Widget quickReaction({
    required int id,
    required bool own,
    required Widget bubble,
  }) => switch (offeredAt) {
    final of? => QuickReactionArea(
      message: id,
      onLeft: own,
      reactionsOf: () => of(id),
      child: bubble,
    ),
    null => bubble,
  };
}
