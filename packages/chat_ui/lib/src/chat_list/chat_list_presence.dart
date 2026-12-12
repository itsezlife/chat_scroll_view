import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatActivityLine;
import 'package:chat_ui/src/presence/chat_activity_text.dart';
import 'package:chat_ui/src/presence/presence_strings_wording.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

/// What a chat list reads of presence beside each row: the send actions
/// alive in a chat and the status of a direct chat's user, with a watch
/// while the row is on screen.
///
/// The host implements it over its presence model; the list asks per row,
/// so a chat that starts typing rebuilds its own row only. The row's value
/// (`ChatListRow`) never carries presence: it changes every few seconds,
/// the summary does not.
abstract interface class ChatListPresence {
  /// The send actions alive in [chat].
  ValueListenable<ChatActivity> activityOf(ChatSummary chat);

  /// The status of [chat]'s user, which lights the online dot; null for a
  /// chat that never shows it (a group, a channel, the saved chat).
  ValueListenable<UserStatus?>? statusOf(ChatSummary chat);

  /// [chat]'s row is on screen: what it shows is kept current until the
  /// returned function is called (once).
  void Function() watch(ChatSummary chat);
}

/// One chat list row over [presence]: watches [chat] while built, and
/// builds [builder] with the row's send action label (null when nobody
/// acts) and whether its user is online (null for a chat without the dot).
///
/// The words come from the scope's chrome strings
/// ([PresenceStringsWording]); the form of the line from the chat's kind
/// ([ChatActivityLine.of]).
class ChatListPresenceRow extends StatefulWidget {
  /// The row of [chat] over [presence].
  const ChatListPresenceRow({
    required this.presence,
    required this.chat,
    required this.builder,
    this.saved = false,
    super.key,
  });

  /// The presence read.
  final ChatListPresence presence;

  /// The chat the row shows.
  final ChatSummary chat;

  /// Whether the chat is the user's saved chat: never a dot, never an
  /// action.
  final bool saved;

  /// The row, with what presence says of it.
  final Widget Function(
    BuildContext context, {
    required ChatActivityLabel? activity,
    required bool? online,
  })
  builder;

  @override
  State<ChatListPresenceRow> createState() => _ChatListPresenceRowState();
}

class _ChatListPresenceRowState extends State<ChatListPresenceRow> {
  void Function()? _$release;

  @override
  void initState() {
    super.initState();
    _watch();
  }

  @override
  void didUpdateWidget(ChatListPresenceRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.presence, widget.presence) ||
        oldWidget.chat.chat != widget.chat.chat ||
        oldWidget.chat.peer != widget.chat.peer ||
        oldWidget.saved != widget.saved) {
      _$release?.call();
      _watch();
    }
  }

  void _watch() {
    _$release = widget.saved ? null : widget.presence.watch(widget.chat);
  }

  @override
  void dispose() {
    _$release?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.saved) {
      return widget.builder(context, activity: null, online: null);
    }
    final activity = widget.presence.activityOf(widget.chat);
    final status = widget.presence.statusOf(widget.chat);
    return ListenableBuilder(
      listenable: Listenable.merge([activity, ?status]),
      builder: (context, _) {
        final line = ChatActivityLine.of(
          activity.value,
          kind: widget.chat.kind,
        );
        final wording = PresenceStringsWording.of(
          ChromeStringsScope.of(context),
        );
        return widget.builder(
          context,
          activity: wording.labelOf(line),
          online: switch (status) {
            final status? => switch (status.value) {
              UserStatus$Online() => true,
              _ => false,
            },
            null => null,
          },
        );
      },
    );
  }
}
