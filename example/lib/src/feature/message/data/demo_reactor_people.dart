import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ReactionChipPerson,
        ReactionChipPerson$Me,
        ReactionChipPerson$Member,
        ReactionChipPerson$Peer;
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// The people of the chat of [host] as its reactions show them: on the
/// chips, in the menu's row and page, in a chip's popup.
final class DemoReactorPeople {
  /// The people of [host]'s chat.
  const DemoReactorPeople(this.host);

  /// The chat screen's seams.
  final ChatBodyHost host;

  /// What the lists of who reacted are drawn with.
  ReactorPeople get people => ReactorPeople(
    nameOf: nameOf,
    personBuilder: picture,
    set: host.reactionSet,
  );

  /// A person's name. The chat's rows name their senders, not their ids, so
  /// a member goes by the id.
  String nameOf(ReactionChipPerson person) => switch (person) {
    ReactionChipPerson$Me() => host.ownName,
    ReactionChipPerson$Peer() => host.peerName,
    ReactionChipPerson$Member(:final user) => 'Участник ${user.value}',
  };

  /// A person's round picture.
  Widget picture(BuildContext context, ReactionChipPerson person, double size) {
    final (id, title) = switch (person) {
      ReactionChipPerson$Me() => ('me', host.ownName),
      ReactionChipPerson$Peer() => ('peer', host.peerName),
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
      host.onOpenUser?.call(reactors.personOf(reactor));
}
