import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatActivityLine, GroupStatusLine, StatusLine, StatusLine$Online;
import 'package:chat_ui/chat_ui.dart'
    show
        ChatStatusSubtitle,
        ChatSubtitle,
        PresenceStringsWording,
        StatusLineMotion;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

/// A chat header's subtitle over the account's [presence]: the connection
/// status while not online, else a send action, else the chat's status
/// line.
///
/// | Chat | Status line |
/// | --- | --- |
/// | direct, its [peer] known | the peer's status (online, last seen …), re-read at its next change |
/// | group | "N members, M online" from the group's counts (polled by the presence while open); [fallback] until they come |
/// | channel | [fallback] (no send actions) |
/// | the saved chat ([saved]) | nothing |
///
/// While built it watches what it shows: the peer's status, the group's
/// counts. Without a presence it shows [fallback].
class ChatPresenceSubtitle extends StatefulWidget {
  /// The subtitle of [chat], a chat of [kind].
  const ChatPresenceSubtitle({
    required this.chat,
    required this.kind,
    required this.connection,
    this.presence,
    this.peer,
    this.saved = false,
    this.fallback,
    this.motion = StatusLineMotion.android,
    this.style,
    this.now = DateTime.now,
    super.key,
  });

  /// The present, for the status line's form.
  final DateTime Function() now;

  /// The account's presence; null for none.
  final Presence? presence;

  /// The chat.
  final CachedChatId chat;

  /// Its kind.
  final ChatKind kind;

  /// A direct chat's other user; null while not known.
  final UserId? peer;

  /// Whether it is the user's saved chat.
  final bool saved;

  /// What shows when presence has nothing to say (a channel's subscribers,
  /// a group's members before its counts).
  final String? fallback;

  /// The connection status, which takes the line while not online.
  final ValueListenable<ConnectionStatus> connection;

  /// How the line changes.
  final StatusLineMotion motion;

  /// The words' style; the [DefaultTextStyle]'s without one.
  final TextStyle? style;

  @override
  State<ChatPresenceSubtitle> createState() => _ChatPresenceSubtitleState();
}

class _ChatPresenceSubtitleState extends State<ChatPresenceSubtitle> {
  void Function()? _$unwatch;
  final List<Listenable> _$listened = [];
  Timer? _$next;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(ChatPresenceSubtitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.presence, widget.presence) ||
        oldWidget.chat != widget.chat ||
        oldWidget.peer != widget.peer ||
        oldWidget.kind != widget.kind ||
        oldWidget.saved != widget.saved) {
      _unfollow();
      _follow();
    }
  }

  void _follow() {
    final presence = widget.presence;
    if (presence == null || widget.saved) return;
    _$unwatch = switch ((widget.kind, widget.peer)) {
      (ChatKind.direct, final peer?) => presence.watchUsers([peer]),
      (ChatKind.group, _) => presence.watchChat(widget.chat),
      _ => null,
    };
    _$listened.addAll([
      ValueListenableBridge(presence.activityOf(widget.chat)),
      if (widget.peer case final peer? when widget.kind == ChatKind.direct)
        ValueListenableBridge(presence.statusOf(peer)),
      if (widget.kind == ChatKind.group)
        ValueListenableBridge(presence.onlineOf(widget.chat)),
    ]);
    for (final listenable in _$listened) {
      listenable.addListener(_changed);
    }
  }

  void _unfollow() {
    _$unwatch?.call();
    _$unwatch = null;
    for (final listenable in _$listened) {
      listenable.removeListener(_changed);
    }
    _$listened.clear();
    _$next?.cancel();
    _$next = null;
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _unfollow();
    super.dispose();
  }

  // The line now, with the time it next reads otherwise (a peer's online
  // ending, a midnight).
  (ChatSubtitle?, DateTime?) _subtitle(PresenceStringsWording wording) {
    final fallback = switch (widget.fallback) {
      final text? => ChatSubtitle(text),
      null => null,
    };
    final presence = widget.presence;
    if (widget.saved) return (null, null);
    if (presence == null) return (fallback, null);
    final activity = wording.labelOf(
      ChatActivityLine.of(
        presence.activityOf(widget.chat).value,
        kind: widget.kind,
      ),
    );
    if (activity != null) return (ChatSubtitle.activity(activity), null);
    switch ((widget.kind, widget.peer)) {
      case (ChatKind.direct, final peer?):
        final line = StatusLine.of(
          presence.statusOf(peer).value,
          now: widget.now(),
          serverOffset: presence.serverOffset,
        );
        final use24h = MediaQuery.alwaysUse24HourFormatOf(context);
        return switch (line.words(wording, use24h: use24h)) {
          final words? => (
            ChatSubtitle(
              words,
              active: switch (line) {
                StatusLine$Online() => true,
                _ => false,
              },
            ),
            line.nextChange,
          ),
          null => (null, null),
        };
      case (ChatKind.group, _):
        final line = GroupStatusLine.of(presence.onlineOf(widget.chat).value);
        return switch (line.words(wording)) {
          final words? => (ChatSubtitle(words), null),
          null => (fallback, null),
        };
      case _:
        return (fallback, null);
    }
  }

  void _arm(DateTime? at) {
    _$next?.cancel();
    _$next = null;
    if (at == null) return;
    final wait = at.difference(widget.now());
    _$next = Timer(
      wait.isNegative ? Duration.zero : wait + const Duration(seconds: 1),
      _changed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final wording = PresenceStringsWording.of(ChromeStringsScope.of(context));
    final (subtitle, next) = _subtitle(wording);
    _arm(next);
    return ChatStatusSubtitle(
      subtitle: subtitle,
      connection: widget.connection,
      motion: widget.motion,
      style: widget.style ?? DefaultTextStyle.of(context).style,
      group: widget.kind == ChatKind.group,
    );
  }
}
