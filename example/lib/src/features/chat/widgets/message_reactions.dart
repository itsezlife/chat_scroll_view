import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/models/chat_message.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/message_reaction_choice.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_body_host.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// Builds a row with the reactions its message shows now, again only when
/// they are others: the server's, which come with the message, under the
/// user's pending choice, which changes while the row stays as it is.
class MessageReactionsBuilder extends StatefulWidget {
  /// Follows the reactions of [message].
  const MessageReactionsBuilder({
    required this.message,
    required this.outbox,
    required this.builder,
    super.key,
  });

  /// The message.
  final IChatMessage message;

  /// The chat's outbox binding, which holds the pending choices; without
  /// one the message's own reactions show.
  final DemoOutboxChat? outbox;

  /// Builds the row.
  final Widget Function(BuildContext context, MessageReactions reactions)
  builder;

  @override
  State<MessageReactionsBuilder> createState() =>
      _MessageReactionsBuilderState();
}

class _MessageReactionsBuilderState extends State<MessageReactionsBuilder> {
  late MessageReactions _reactions = _read();

  MessageReactions _read() => switch ((widget.outbox, widget.message)) {
    (final outbox?, final message) => outbox.reactions.effectiveAt(message.id),
    (null, UserChatMessage(:final reactions?)) => reactions,
    _ => MessageReactions.none,
  };

  void _onChanged() {
    final next = _read();
    if (next != _reactions) setState(() => _reactions = next);
  }

  @override
  void initState() {
    super.initState();
    widget.outbox?.reactions.changes.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(MessageReactionsBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.outbox, widget.outbox)) {
      oldWidget.outbox?.reactions.changes.removeListener(_onChanged);
      widget.outbox?.reactions.changes.addListener(_onChanged);
    }
    _reactions = _read();
  }

  @override
  void dispose() {
    widget.outbox?.reactions.changes.removeListener(_onChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _reactions);
}

/// The reaction chips of the message [messageId], pressed through the chat's
/// reactions (`ReactionTrigger.chip`). While messages are being selected a
/// press is the message's.
class DemoReactionChips extends StatelessWidget {
  /// The chips of [reactions].
  const DemoReactionChips({
    required this.messageId,
    required this.reactions,
    required this.message,
    required this.own,
    required this.host,
    this.time,
    this.padding = EdgeInsetsDirectional.zero,
    this.resizes = false,
    this.outbox,
    this.selection,
    super.key,
  });

  /// The message.
  final int messageId;

  /// What it shows.
  final MessageReactions reactions;

  /// What the message is.
  final ReactionMessageKind message;

  /// Whether it is the user's.
  final bool own;

  /// The message's time, when the row places it.
  final Widget? time;

  /// The room around the chips while there are any.
  final EdgeInsetsDirectional padding;

  /// Whether the row's size goes along a change (a bubble that does not
  /// change with it on its own).
  final bool resizes;

  /// The chat screen's seams: the reaction set and the chat's kind.
  final ChatBodyHost host;

  /// Takes the presses; null leaves the chips without any.
  final DemoOutboxChat? outbox;

  /// The chat's selection.
  final ChatSelectionController? selection;

  @override
  Widget build(BuildContext context) => switch (selection) {
    final selection? => ListenableBuilder(
      listenable: selection,
      builder: (context, _) => _chips(pressed: !selection.isSelectionMode),
    ),
    null => _chips(pressed: true),
  };

  Widget _person(BuildContext context, ReactionChipPerson person, double size) {
    final (id, title) = switch (person) {
      ReactionChipPerson$Me() => ('me', host.ownName),
      ReactionChipPerson$Peer() => ('peer', host.peerName),
      // The chat's rows name their senders, not their ids: a letter of its
      // own tells one member from another.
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

  Widget _chips({required bool pressed}) => ReactionChips(
    reactions: reactions,
    set: host.reactionSet,
    kind: host.kind,
    message: message,
    own: own,
    personBuilder: _person,
    time: time,
    padding: padding,
    resizes: resizes,
    flight: host.reactionFlight,
    messageId: messageId,
    onPressed: switch (outbox) {
      final outbox? when pressed => (reaction) => MessageReactionChoice(
        reactions: outbox.reactions,
        flight: host.reactionFlight,
      ).choose(messageId, reaction, ReactionTrigger.chip),
      _ => null,
    },
  );
}
