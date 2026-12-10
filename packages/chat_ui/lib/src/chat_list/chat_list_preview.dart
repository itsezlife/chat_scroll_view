import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatListActionPolicy, ChatListActions;
import 'package:chat_ui/src/open/chat_preview.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show ChatSummary;
import 'package:flutter/widgets.dart';

/// Where a held press on a chat list row opens the chat's preview: the
/// row's leading [avatarZone] across its full height (the trailing one
/// right to left). A long press elsewhere on the row selects it.
abstract final class ChatPreviewHit {
  /// The zone's width from the row's leading edge: 60.
  static const double avatarZone = 60;

  /// Whether [local], a point in a row [width] wide laid out in
  /// [direction], is in the zone.
  static bool inAvatarZone(
    Offset local,
    double width, {
    TextDirection direction = TextDirection.ltr,
  }) => switch (direction) {
    TextDirection.ltr => local.dx < avatarZone,
    TextDirection.rtl => local.dx >= width - avatarZone,
  };
}

/// What a row of a chat preview's menu does to its chat.
enum ChatPreviewAction {
  /// Marks the chat read.
  markRead,

  /// Marks the chat unread.
  markUnread,

  /// Moves the chat to the archive.
  archive,

  /// Brings the chat back from the archive.
  unarchive,

  /// Pins the chat on top of its folder.
  pin,

  /// Takes the chat's pin off.
  unpin,

  /// Mutes the chat's notifications for good.
  mute,

  /// Turns the chat's notifications back on.
  unmute,

  /// Deletes the chat (asking first), or leaves it.
  delete,
}

/// A row of a chat preview's menu, before the chat says which form it
/// takes (read or unread, pin or unpin, …).
enum ChatPreviewRow {
  /// Mark as read / Mark as unread.
  read,

  /// Archive / Unarchive.
  archive,

  /// Pin / Unpin.
  pin,

  /// Mute / Unmute.
  mute,

  /// Delete.
  delete,
}

/// The rows of a chat preview's menu, in order: a value with presets.
///
/// | Row | Shown when | Form |
/// | --- | --- | --- |
/// | read | always | read when the chat has unread messages or is marked unread, else unread |
/// | archive | the preset has it, and the chat is not the user's saved one | unarchive in the archive, else archive |
/// | pin | the chat is pinned, or its folder pins one more | unpin when pinned, else pin |
/// | mute | the chat is not the user's saved one | unmute when muted, else mute |
/// | delete | always | — |
@immutable
final class ChatPreviewMenu {
  /// A menu of [rows], in their order.
  const ChatPreviewMenu({required this.rows});

  /// Android's menu: read, pin, mute, delete.
  static const ChatPreviewMenu $Android = ChatPreviewMenu(
    rows: [
      ChatPreviewRow.read,
      ChatPreviewRow.pin,
      ChatPreviewRow.mute,
      ChatPreviewRow.delete,
    ],
  );

  /// iOS's menu: Android's with archive after read (drawn in the Android
  /// look).
  static const ChatPreviewMenu $IOS = ChatPreviewMenu(
    rows: [
      ChatPreviewRow.read,
      ChatPreviewRow.archive,
      ChatPreviewRow.pin,
      ChatPreviewRow.mute,
      ChatPreviewRow.delete,
    ],
  );

  /// The rows, in order.
  final List<ChatPreviewRow> rows;

  /// The actions of [chat]'s menu under [policy], with [pinned] chats
  /// pinned in its folder now.
  List<ChatPreviewAction> actionsOf(
    ChatSummary chat, {
    required int pinned,
    ChatListActionPolicy policy = const ChatListActionPolicy(),
  }) {
    final offered = ChatListActions.of([chat], policy: policy);
    final saved = policy.isSaved(chat);
    final isPinned = chat.pinnedRank != null;
    return [
      for (final row in rows)
        ?switch (row) {
          ChatPreviewRow.read =>
            offered.markRead
                ? ChatPreviewAction.markRead
                : ChatPreviewAction.markUnread,
          ChatPreviewRow.archive => switch (offered.archive) {
            true => ChatPreviewAction.archive,
            false => ChatPreviewAction.unarchive,
            null => null,
          },
          ChatPreviewRow.pin when isPinned => ChatPreviewAction.unpin,
          ChatPreviewRow.pin =>
            policy.canPin(chat.folder, pinned: pinned, adding: 1)
                ? ChatPreviewAction.pin
                : null,
          ChatPreviewRow.mute when saved => null,
          ChatPreviewRow.mute =>
            offered.mute ? ChatPreviewAction.mute : ChatPreviewAction.unmute,
          ChatPreviewRow.delete => ChatPreviewAction.delete,
        },
    ];
  }

  @override
  bool operator ==(Object other) =>
      other is ChatPreviewMenu &&
      other.rows.length == rows.length &&
      Iterable<int>.generate(
        rows.length,
      ).every((i) => other.rows[i] == rows[i]);

  @override
  int get hashCode => Object.hashAll(rows);
}

/// The chat list's **chat preview**: a held press on a row's avatar shows
/// the chat in a card over the list (the real chat screen, in preview), its
/// menu under it; a tap on the card, or a pull up in the passive card,
/// opens the chat fully, keeping everything it loaded.
///
/// The site of the peek core (`PeekSession`) for the chat list: it chooses
/// the policy (`PeekPolicy.chatPreview` with its menu in portrait,
/// `PeekPolicy.chatPreviewPassive` with none in landscape: hold, pull up 60
/// to open, lift to close), builds the menu's rows from [menu] and the
/// chat's summary, and hands the chosen action to [onAction] once the card
/// is going (a pin 100 ms later, so the list reorders after the card has
/// left). The action's notice is the host's, on the list (the card mounts
/// no feedback host and is gone by then).
///
/// The card shows [chat]'s screen under a [ChatPreviewScope], under one
/// global key: the expand moves that same screen, its state, its source and
/// what it loaded, into the route [onExpand] pushes (the key reparents it
/// in the frame the card goes). The preview ends as the expand starts
/// ([ChatPreviewController.expand]): the screen turns into the full chat
/// (its composer, its header) while the card fills the window and
/// bounces, and the read gate opens with the route current. A press on the
/// preview's header opens the chat fully, as a tap on the card does.
///
/// Made by the host, which hands it to `ChatListView.preview`.
final class ChatListPreview {
  /// A preview of [chat]'s screens.
  const ChatListPreview({
    required this.chat,
    required this.onAction,
    required this.onExpand,
    this.menu = ChatPreviewMenu.$Android,
    this.peeks,
    this.scrim = ChromeScrimPreset.peekCard,
  });

  /// Builds a chat's screen, the one a tap on its row opens.
  final Widget Function(BuildContext context, ChatSummary chat) chat;

  /// Does a menu row's action, after the card started to go, with the
  /// context the preview was shown from (the list's): its notice goes to
  /// the list's host. Not called once that context is gone.
  final void Function(
    BuildContext context,
    ChatSummary chat,
    ChatPreviewAction action,
  )
  onAction;

  /// Opens the chat fully: pushes a route whose page is [screen], with no
  /// transition (the card already fills the window). A future keeps other
  /// opens off until it completes.
  final FutureOr<void> Function(ChatSummary chat, Widget screen) onExpand;

  /// The menu's rows.
  final ChatPreviewMenu menu;

  /// The host's peeks: one at a time, its back, its blur setting.
  final PeekController? peeks;

  /// The scrim under the card.
  final ChromeScrimPreset scrim;

  /// Whether a preview opened over [context] now is passive: the window is
  /// wider than tall (no room for the menu under the card).
  static bool passiveIn(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width > size.height;
  }

  /// Opens the preview of [chat] as the hold of a press at [origin] on its
  /// row elapsed, with [actions] in its menu (portrait; a passive card has
  /// none). [guard] runs the expand's open (the list's open guard); null
  /// runs it straight. Null when the peeks refuse it (one is up).
  PeekSession<ChatSummary>? show(
    BuildContext context, {
    required ChatSummary chat,
    required List<ChatPreviewAction> actions,
    Offset? origin,
    bool Function(FutureOr<void> Function() open)? guard,
  }) {
    final passive = passiveIn(context);
    final strings = ChromeStringsScope.chatListOf(context).actions;
    void act(ChatSummary chat, ChatPreviewAction action) {
      if (context.mounted) onAction(context, chat, action);
    }

    final key = GlobalKey<_PreviewedChatState>();
    PeekSession<ChatSummary>? session;
    final screen = _PreviewedChat(
      key: key,
      onReady: () => session?.ready(),
      child: this.chat(context, chat),
    );
    final entries = passive
        ? const <ChromeMenuEntry>[]
        : [for (final action in actions) _entryOf(strings, chat, action, act)];
    // The screen's ready reads the session once it is up.
    session = PeekSession.show<ChatSummary>(
      context,
      source: chat,
      policy: passive ? PeekPolicy.chatPreviewPassive : PeekPolicy.chatPreview,
      frame: PeekCardFrame<ChatSummary>(
        content: (context, _) => screen,
        menu: entries.isEmpty ? null : (_) => entries,
      ),
      controller: peeks,
      scrim: scrim,
      origin: origin,
      onExpand: (summary) {
        FutureOr<void> open() => onExpand(summary, screen);
        if (guard != null) {
          guard(open);
        } else {
          unawaited(Future.sync(open));
        }
        key.currentState?.expand();
      },
    );
    // The screen becomes the full chat as the expand starts, in the frame
    // the card snaps to the window: it keeps its rows where they were while
    // its composer and header come in.
    if (session case final session?) {
      void onPhase() {
        switch (session.phase.value) {
          case PeekPhase$Expanding():
            key.currentState?.expand();
          case PeekPhase$Idle():
            session.phase.removeListener(onPhase);
          case _:
            break;
        }
      }

      session.phase.addListener(onPhase);
    }
    return session;
  }

  ChromeMenuEntry _entryOf(
    ChatListActionStrings strings,
    ChatSummary chat,
    ChatPreviewAction action,
    void Function(ChatSummary chat, ChatPreviewAction action) onAction,
  ) {
    final (id, label, icon) = switch (action) {
      ChatPreviewAction.markRead => (
        'read',
        strings.markAsRead,
        ChromeIconId.markRead,
      ),
      ChatPreviewAction.markUnread => (
        'unread',
        strings.markAsUnread,
        ChromeIconId.markUnread,
      ),
      ChatPreviewAction.archive => (
        'archive',
        strings.archive,
        ChromeIconId.archive,
      ),
      ChatPreviewAction.unarchive => (
        'unarchive',
        strings.unarchive,
        ChromeIconId.unarchive,
      ),
      ChatPreviewAction.pin => ('pin', strings.pin, ChromeIconId.pin),
      ChatPreviewAction.unpin => ('unpin', strings.unpin, ChromeIconId.unpin),
      ChatPreviewAction.mute => ('mute', strings.mute, ChromeIconId.mute),
      ChatPreviewAction.unmute => (
        'unmute',
        strings.unmute,
        ChromeIconId.unmute,
      ),
      ChatPreviewAction.delete => (
        'delete',
        strings.delete,
        ChromeIconId.delete,
      ),
    };
    // A pin reorders the list under the card: it waits until the card has
    // left, so the row is seen moving.
    final reorders =
        action == ChatPreviewAction.pin || action == ChatPreviewAction.unpin;
    return ChromeMenuEntry.action(
      id: id,
      label: label,
      icon: ChromeIcon(icon),
      destructive: action == ChatPreviewAction.delete,
      onSelected: reorders
          ? () => Timer(PeekTiming.reorderDelay, () => onAction(chat, action))
          : () => onAction(chat, action),
    );
  }
}

/// The previewed screen under its global key: it owns the preview's
/// controller, so the controller goes where the screen goes (into the full
/// route on an expand) and is disposed with it.
class _PreviewedChat extends StatefulWidget {
  const _PreviewedChat({required this.onReady, required this.child, super.key});

  final VoidCallback onReady;
  final Widget child;

  @override
  State<_PreviewedChat> createState() => _PreviewedChatState();
}

class _PreviewedChatState extends State<_PreviewedChat> {
  late final ChatPreviewController _preview = ChatPreviewController();

  @override
  void initState() {
    super.initState();
    // The card opens once the chat's first frame is ready, or after the
    // controller's timeout.
    unawaited(
      _preview.ready.then((_) {
        if (mounted && _preview.value) widget.onReady();
      }),
    );
  }

  void expand() => _preview.expand();

  @override
  void dispose() {
    _preview.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ChatPreviewScope(controller: _preview, child: widget.child);
}
