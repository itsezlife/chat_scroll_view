import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ReactionChipPerson,
        ReactionChipPerson$Me,
        ReactionChipPerson$Member,
        ReactionChipPerson$Peer;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_reactions_binding.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// The people of a chat as its reactions show them: on the chips, in the
/// menu's row and page, in a chip's popup.
final class ChatReactorPeople {
  /// The people of [chat], named in [l10n]'s language.
  const ChatReactorPeople(this.chat, this.l10n);

  /// The chat's reaction seams.
  final MessageReactionsBinding chat;

  /// The app's texts.
  final AppLocalizations l10n;

  /// What the lists of who reacted are drawn with.
  ReactorPeople get people =>
      ReactorPeople(nameOf: nameOf, personBuilder: picture, set: chat.set);

  /// A person's name.
  String nameOf(ReactionChipPerson person) => chat.nameOf(person, l10n);

  /// A person's round picture.
  Widget picture(BuildContext context, ReactionChipPerson person, double size) {
    final (id, title) = switch (person) {
      ReactionChipPerson$Me() => ('me', nameOf(person)),
      ReactionChipPerson$Peer() => ('peer', nameOf(person)),
      // A letter of its own tells one member from another.
      ReactionChipPerson$Member(:final user) => (
        '$user',
        String.fromCharCode(0x41 + user.value % 26),
      ),
    };
    return ChatAvatar(
      chat: id,
      title: title,
      size: size,
      textSize: size * 0.45,
      saved: false,
      picture: false,
    );
  }

  /// The user pressed [reactor] in a list of [reactors].
  void open(MessageReactors reactors, Reactor reactor) =>
      chat.onOpenUser?.call(reactors.personOf(reactor));
}
