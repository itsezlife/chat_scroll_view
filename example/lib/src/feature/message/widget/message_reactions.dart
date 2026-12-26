import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/message_reaction_choice.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_reactions_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/chat_reactor_people.dart';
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
    required this.chat,
    required this.builder,
    super.key,
  });

  /// The message.
  final IChatMessage message;

  /// The chat's reactions, which know the pending choices; without them the
  /// message's own show.
  final ChatReactions? chat;

  /// Builds the row.
  final Widget Function(BuildContext context, MessageReactions reactions)
  builder;

  @override
  State<MessageReactionsBuilder> createState() =>
      _MessageReactionsBuilderState();
}

class _MessageReactionsBuilderState extends State<MessageReactionsBuilder> {
  late MessageReactions _reactions = _read();

  MessageReactions _read() => switch ((widget.chat, widget.message)) {
    (final chat?, final message) => chat.effectiveAt(message.id),
    (null, ChatMessage$User(:final reactions?)) => reactions,
    _ => MessageReactions.none,
  };

  void _onChanged() {
    final next = _read();
    if (next != _reactions) setState(() => _reactions = next);
  }

  @override
  void initState() {
    super.initState();
    widget.chat?.changes.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(MessageReactionsBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.chat, widget.chat)) {
      oldWidget.chat?.changes.removeListener(_onChanged);
      widget.chat?.changes.addListener(_onChanged);
    }
    _reactions = _read();
  }

  @override
  void dispose() {
    widget.chat?.changes.removeListener(_onChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _reactions);
}

/// A message's reactions with what their chips need of the chat, for whichever
/// layout the message has to place them.
@immutable
final class MessageRowReactions {
  /// The [reactions] of the message [messageId].
  const MessageRowReactions({
    required this.messageId,
    required this.reactions,
    required this.own,
    required this.chat,
    this.selection,
  });

  /// The message.
  final int messageId;

  /// What it shows.
  final MessageReactions reactions;

  /// Whether it is the user's.
  final bool own;

  /// The chat's seams, which take the presses.
  final MessageReactionsBinding chat;

  /// The chat's selection.
  final ChatSelectionController? selection;

  /// Whether the message has none now.
  bool get isEmpty => reactions.isEmpty;
}

/// The reaction chips of a message, pressed through the chat's reactions
/// (`ReactionTrigger.chip`); a long press or a secondary click opens who chose
/// the reaction, where that is readable. While messages are being selected a
/// press is the message's.
class MessageReactionChips extends StatelessWidget {
  /// The chips of [of], a message of [kind].
  const MessageReactionChips({
    required this.of,
    required this.kind,
    this.time,
    this.padding = EdgeInsetsDirectional.zero,
    this.resizes = false,
    super.key,
  });

  /// The message's reactions.
  final MessageRowReactions of;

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
  Widget build(BuildContext context) => ListenableBuilder(
    // What draws a reaction may come after the row, with the server's set.
    listenable: Listenable.merge([of.selection, of.chat.set.available]),
    builder: (context, _) =>
        _chips(context, pressed: !(of.selection?.isSelectionMode ?? false)),
  );

  // Opens who chose the chip's reaction; null where that is not readable,
  // which leaves a secondary click to the message's menu.
  ReactionChipLongPress? _reactors(BuildContext context) {
    final MessageRowReactions(:messageId, :reactions, :chat) = of;
    final reactors = chat.chat?.reactorsAt(messageId, kind: chat.kind);
    if (reactors == null ||
        !reactions.counts.any((entry) => reactors.opensFrom(entry.reaction))) {
      return null;
    }
    final people = ChatReactorPeople(chat, context.l10n);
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
        controller: of.chat.unread,
        message: of.chat.chat?.serverIdAt(of.messageId),
        id: of.messageId,
        reactions: of.reactions,
        child: _row(context, pressed: pressed),
      );

  Widget _row(BuildContext context, {required bool pressed}) {
    final MessageRowReactions(:messageId, :chat) = of;
    return ReactionChips(
      reactions: of.reactions,
      set: chat.set,
      kind: chat.kind,
      message: kind,
      own: of.own,
      personBuilder: (context, person, size) =>
          ChatReactorPeople(chat, context.l10n).picture(context, person, size),
      time: time,
      padding: padding,
      resizes: resizes,
      flight: chat.flight,
      messageId: messageId,
      onPressed: switch (chat.chat) {
        final reactions? when pressed => (reaction) => MessageReactionChoice(
          reactions: reactions,
          flight: chat.flight,
        ).choose(messageId, reaction, ReactionTrigger.chip),
        _ => null,
      },
      onLongPress: pressed ? _reactors(context) : null,
    );
  }
}
