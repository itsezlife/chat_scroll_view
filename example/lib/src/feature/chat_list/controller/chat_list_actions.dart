import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    as list
    show ChatListActions;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatFilterCounter,
        ChatListCommandResult$Done,
        ChatListCommandResult$FilterChatLimit,
        ChatListCommandResult$FilterLimit,
        ChatListCommandResult$PinLimit,
        ChatListScope,
        ChatListSwipeState,
        ChatSwipeForm;
import 'package:chat_scroll_view_example/src/feature/chat_list/controller/chat_list_session.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_outcome.dart';
import 'package:chat_ui/chat_ui.dart' show ChatPreviewAction;
import 'package:content_model/content_model.dart'
    show
        CachedChatId,
        ChatDeletion,
        ChatFilter,
        ChatFolder,
        ChatMute,
        ChatSummary;

/// The user's commands on a [ChatListSession]'s chats: from the selection,
/// a row's swipe, a preview's menu and a folder tab's menu, each answering
/// a [ChatListOutcome] the page shows.
///
/// | Command | Selection | Swipe | Preview |
/// | --- | --- | --- | --- |
/// | pin | quiet, or denied and the selection kept | quiet, or denied | notice, or denied |
/// | mute | one chat asks for how long, several for good; notice | for good; notice | for good; notice |
/// | read | quiet | quiet | quiet |
/// | archive | notice with Undo; the first on the device: the hint | the same | the same |
/// | delete | asks, then notice with Undo | the same | the same |
///
/// A command that finds nothing left to do (a second tap of a burst: the
/// selection has ended, the chat has gone already) is quiet and writes
/// nothing.
final class ChatListActions {
  /// The commands on [_session]'s chats.
  ChatListActions(this._session);

  final ChatListSession _session;

  static const ChatListOutcome _quiet = ChatListOutcome.quiet();

  // --- The selection ---------------------------------------------------------

  List<ChatSummary> get _selected => [
    for (final chat in _session.controller.selected)
      ?_session.data.chatOf(chat),
  ];

  /// What the selection's header offers, each in the form that applies to
  /// all of the selected chats.
  list.ChatListActions get offered =>
      list.ChatListActions.of(_selected, policy: _session.policy);

  /// Pins or unpins the selected chats on the page shown.
  ChatListOutcome pinSelected() {
    final controller = _session.controller;
    if (!controller.selecting) return _quiet;
    final result = _session.commands.setPinned(
      controller.selected,
      pinned: offered.pin,
      scope: controller.scope,
    );
    if (result case ChatListCommandResult$Done()) {
      controller.clearSelection();
      return _quiet;
    }
    return const ChatListOutcome.refused(ChatListRefusal.pinLimit);
  }

  /// Mutes or unmutes the selected chats; one chat to mute asks for how
  /// long.
  ChatListOutcome muteSelected() {
    final chats = {..._session.controller.selected};
    if (chats.isEmpty) return _quiet;
    if (!offered.mute) return mute(chats, const ChatMute.off());
    return chats.length == 1
        ? ChatListOutcome.asksMute(chats)
        : mute(chats, ChatMute.forever);
  }

  /// Asks to delete the selected chats.
  ChatListOutcome deleteSelected() => _askDelete(_selected);

  /// Archives or unarchives the selected chats; quiet when neither is
  /// offered.
  ChatListOutcome archiveSelected() {
    final archived = offered.archive;
    final chats = {..._session.controller.selected};
    if (chats.isEmpty || archived == null) return _quiet;
    _session.controller.clearSelection();
    return _archive(chats, archived: archived);
  }

  /// Marks the selected chats read, or unread when all are read.
  ChatListOutcome markSelected() {
    final controller = _session.controller;
    if (!controller.selecting) return _quiet;
    if (offered.markRead) {
      _session.commands.markRead(controller.selected);
    } else {
      _session.commands.markUnread(controller.selected);
    }
    controller.clearSelection();
    return _quiet;
  }

  /// Puts the selected chats into [folder].
  ChatListOutcome addSelectedTo(ChatFilter folder) {
    final chats = {..._session.controller.selected};
    if (chats.isEmpty) return _quiet;
    final result = _session.commands.addToFilter(chats, folder.id);
    _session.controller.clearSelection();
    return switch (result) {
      ChatListCommandResult$Done() => ChatListOutcome.done(
        ChatListNotice.addedToFolder(chats.length, folder.title),
      ),
      ChatListCommandResult$FilterChatLimit() => const ChatListOutcome.refused(
        ChatListRefusal.folderChatLimit,
      ),
      ChatListCommandResult$FilterLimit() => const ChatListOutcome.refused(
        ChatListRefusal.folderLimit,
      ),
      ChatListCommandResult$PinLimit() => const ChatListOutcome.refused(
        ChatListRefusal.pinLimit,
      ),
    };
  }

  // --- The answers to what was asked -----------------------------------------

  /// Mutes [chats] for as long as [mute] says, or unmutes them; ends their
  /// selection.
  ChatListOutcome mute(Set<CachedChatId> chats, ChatMute mute) {
    final muted = mute.mutedAt(DateTime.now());
    if (!chats.any((chat) => _session.data.chatOf(chat)?.muted == !muted)) {
      return _quiet;
    }
    _session.commands.setMuted(chats, mute);
    _session.controller.clearSelection();
    return ChatListOutcome.done(ChatListNotice.muted(mute));
  }

  /// Deletes the chats of [answer], each its way; ends their selection.
  /// They leave the list at once, and the server hears of it when the Undo
  /// has gone unused.
  ChatListOutcome delete(Map<ChatSummary, ChatDeletion> answer) {
    final deletions = {
      for (final MapEntry(key: chat, value: how) in answer.entries)
        if (_session.data.chatOf(chat.chat) != null) chat: how,
    };
    if (deletions.isEmpty) return _quiet;
    _session.controller.clearSelection();
    final running = [
      for (final MapEntry(key: chat, value: how) in deletions.entries)
        _session.commands.deleteChat(chat.chat, how),
    ];
    return ChatListOutcome.done(
      ChatListNotice.deleted([for (final chat in deletions.keys) chat.kind]),
      undo: ChatListUndo(
        onUndo: () {
          for (final deletion in running) {
            deletion.undo();
          }
        },
        onCommit: () {
          for (final deletion in running) {
            deletion.commit();
          }
        },
      ),
    );
  }

  // --- A row -----------------------------------------------------------------

  /// Runs a row's committed [swipe]. The archive row's own (hide, pin) the
  /// controller ran already.
  ChatListOutcome swipe(ChatListSwipeState swipe) {
    final summary = switch (swipe.chat) {
      final chat? => _session.data.chatOf(chat),
      null => null,
    };
    if (summary == null) return _quiet;
    final chats = {summary.chat};
    return switch (swipe.offer.form) {
      ChatSwipeForm.archive => _archive(chats, archived: true),
      ChatSwipeForm.unarchive => _archive(chats, archived: false),
      // Only the refusal is noticed: the row shows the pin.
      ChatSwipeForm.pin => _pinFromSwipe(chats, pinned: true),
      ChatSwipeForm.unpin => _pinFromSwipe(chats, pinned: false),
      ChatSwipeForm.read => _mark(chats, read: true),
      ChatSwipeForm.unread => _mark(chats, read: false),
      ChatSwipeForm.mute => mute(chats, ChatMute.forever),
      ChatSwipeForm.unmute => mute(chats, const ChatMute.off()),
      ChatSwipeForm.delete => _askDelete([summary]),
      ChatSwipeForm.hideArchive || ChatSwipeForm.pinArchive => _quiet,
    };
  }

  /// Runs [action] of [chat]'s preview menu.
  ChatListOutcome preview(ChatSummary chat, ChatPreviewAction action) {
    final chats = {chat.chat};
    return switch (action) {
      ChatPreviewAction.markRead => _mark(chats, read: true),
      ChatPreviewAction.markUnread => _mark(chats, read: false),
      ChatPreviewAction.pin => _pinFromPreview(chat.chat, pinned: true),
      ChatPreviewAction.unpin => _pinFromPreview(chat.chat, pinned: false),
      ChatPreviewAction.mute => mute(chats, ChatMute.forever),
      ChatPreviewAction.unmute => mute(chats, const ChatMute.off()),
      ChatPreviewAction.archive => _archive(chats, archived: true),
      ChatPreviewAction.unarchive => _archive(chats, archived: false),
      ChatPreviewAction.delete => _askDelete([chat]),
    };
  }

  ChatListOutcome _pinFromSwipe(
    Set<CachedChatId> chats, {
    required bool pinned,
  }) => switch (_session.commands.setPinned(chats, pinned: pinned)) {
    ChatListCommandResult$PinLimit() => const ChatListOutcome.refused(
      ChatListRefusal.pinLimit,
    ),
    _ => _quiet,
  };

  ChatListOutcome _pinFromPreview(CachedChatId chat, {required bool pinned}) {
    final scope = _session.controller.scope;
    // As the page shown has it: a folder has pins of its own.
    final changes = _session.data
        .chatsOf(scope)
        .any(
          (shown) => shown.chat == chat && (shown.pinnedRank != null) != pinned,
        );
    if (!changes) return _quiet;
    return switch (_session.commands.setPinned(
      {chat},
      pinned: pinned,
      scope: scope,
    )) {
      ChatListCommandResult$Done() => ChatListOutcome.done(
        ChatListNotice.pinned(1, pinned: pinned),
      ),
      _ => const ChatListOutcome.refused(ChatListRefusal.pinLimit),
    };
  }

  ChatListOutcome _mark(Set<CachedChatId> chats, {required bool read}) {
    if (read) {
      _session.commands.markRead(chats);
    } else {
      _session.commands.markUnread(chats);
    }
    return _quiet;
  }

  // Chats gone meanwhile are not asked about.
  ChatListOutcome _askDelete(List<ChatSummary> chats) {
    final listed = [
      for (final chat in chats)
        if (_session.data.chatOf(chat.chat) != null) chat,
    ];
    return listed.isEmpty ? _quiet : ChatListOutcome.asksDelete(listed);
  }

  // --- A folder tab ----------------------------------------------------------

  /// Mutes for good, or unmutes, every one of [chats], a folder's.
  ChatListOutcome muteAll(Set<ChatSummary> chats, {required bool muted}) =>
      mute({
        for (final chat in chats) chat.chat,
      }, muted ? ChatMute.forever : const ChatMute.off());

  /// Reads every unread chat of [scope].
  ChatListOutcome markAllRead(ChatListScope scope) => _mark({
    for (final chat in _session.data.chatsOf(scope))
      if (ChatFilterCounter.isUnread(chat)) chat.chat,
  }, read: true);

  // --- The archive -----------------------------------------------------------

  ChatListOutcome _archive(Set<CachedChatId> chats, {required bool archived}) {
    final to = archived ? ChatFolder.archive : ChatFolder.main;
    final changes = chats.any(
      (chat) => switch (_session.data.chatOf(chat)) {
        final summary? => summary.folder != to,
        null => false,
      },
    );
    if (!changes) return _quiet;
    if (_session.isArchive && !archived) {
      // Closed, the page's Undo is the list's below.
      if (_session.unarchive(chats)) return _quiet;
    } else {
      _session.commands.setArchived(chats, archived: archived);
    }
    return this.archived(chats, archived: archived);
  }

  /// What [chats], just archived or unarchived, tell: the change with its
  /// Undo, or the hint of the first archive on the device.
  ChatListOutcome archived(Set<CachedChatId> chats, {required bool archived}) {
    if (archived && _takeArchiveHint()) {
      return ChatListOutcome.done(ChatListNotice.firstArchived(chats.length));
    }
    return ChatListOutcome.done(
      ChatListNotice.archived(chats.length, archived: archived),
      undo: ChatListUndo(
        onUndo: () => _session.commands.setArchived(chats, archived: !archived),
      ),
    );
  }

  // Due once on the device, and not while the archive row is hidden
  // already. Due, it is marked shown.
  bool _takeArchiveHint() {
    final shown = _session.dependencies.stores.archiveHintShown;
    if (shown.value.value || _session.archiveRow.isHidden) return false;
    unawaited(shown.set(true));
    return true;
  }
}
