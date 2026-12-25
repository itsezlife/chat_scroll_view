import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/message_reaction_choice.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/demo_reactor_people.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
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

/// A message's reactions with what their chips need of the chat, for whichever
/// layout the message has to place them.
@immutable
final class DemoMessageReactions {
  /// The [reactions] of the message [messageId].
  const DemoMessageReactions({
    required this.messageId,
    required this.reactions,
    required this.own,
    required this.host,
    this.outbox,
    this.selection,
  });

  /// The message.
  final int messageId;

  /// What it shows.
  final MessageReactions reactions;

  /// Whether it is the user's.
  final bool own;

  /// The chat screen's seams: the reaction set and the chat's kind.
  final ChatBodyHost host;

  /// Takes the presses; null leaves the chips without any.
  final DemoOutboxChat? outbox;

  /// The chat's selection.
  final ChatSelectionController? selection;

  /// Whether the message has none now.
  bool get isEmpty => reactions.isEmpty;
}

/// The reaction chips of a message, pressed through the chat's reactions
/// (`ReactionTrigger.chip`); a long press or a secondary click opens who chose
/// the reaction, where that is readable. While messages are being selected a
/// press is the message's.
class DemoReactionChips extends StatelessWidget {
  /// The chips of [of], a message of [kind].
  const DemoReactionChips({
    required this.of,
    required this.kind,
    this.time,
    this.padding = EdgeInsetsDirectional.zero,
    this.resizes = false,
    super.key,
  });

  /// The message's reactions.
  final DemoMessageReactions of;

  /// What the message is.
  final ReactionMessageKind kind;

  /// The message's time, when the row places it.
  final Widget? time;

  /// The room around the chips while there are any.
  final EdgeInsetsDirectional padding;

  /// Whether the row's size goes along a change (a bubble that does not
  /// change with it on its own).
  final bool resizes;

  @override
  Widget build(BuildContext context) => switch (of.selection) {
    final selection? => ListenableBuilder(
      listenable: selection,
      builder: (context, _) =>
          _chips(context, pressed: !selection.isSelectionMode),
    ),
    null => _chips(context, pressed: true),
  };

  // Opens who chose the chip's reaction; null where that is not readable,
  // which leaves a secondary click to the message's menu.
  ReactionChipLongPress? _reactors(BuildContext context) {
    final DemoMessageReactions(:messageId, :reactions, :host, :outbox) = of;
    final reactors = outbox?.reactions.reactorsAt(messageId, kind: host.kind);
    if (reactors == null ||
        !reactions.counts.any((entry) => reactors.opensFrom(entry.reaction))) {
      return null;
    }
    final people = DemoReactorPeople(host);
    return (reaction, chip) => ReactorsPopup.show(
      context,
      reactors: reactors,
      reaction: reaction,
      chip: chip,
      people: people.people,
      onOpenUser: (reactor) => people.open(reactors, reactor),
    );
  }

  Widget _chips(BuildContext context, {required bool pressed}) =>
      UnreadReactionsSight(
        controller: of.host.unreadReactions,
        message: of.outbox?.reactions.serverIdAt(of.messageId),
        id: of.messageId,
        reactions: of.reactions,
        child: _row(context, pressed: pressed),
      );

  Widget _row(BuildContext context, {required bool pressed}) {
    final DemoMessageReactions(:messageId, :host, :outbox) = of;
    return ReactionChips(
      reactions: of.reactions,
      set: host.reactionSet,
      kind: host.kind,
      message: kind,
      own: of.own,
      personBuilder: DemoReactorPeople(host).picture,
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
      onLongPress: pressed ? _reactors(context) : null,
    );
  }
}
