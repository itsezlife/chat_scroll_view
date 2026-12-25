import 'package:bulletins/bulletins.dart'
    show Bulletin, BulletinAction, BulletinLeading;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_outcome.dart';
import 'package:chat_ui/chat_ui.dart' show ChatMuteChoices;
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChatListActionStrings, ChatListStrings, ChromeIconId;
import 'package:content_model/content_model.dart' show ChatKind, ChatMute;

/// The chat list's outcomes as bulletins, in the words of a
/// [ChatListStrings].
abstract final class ChatListNotices {
  /// The bulletin of [outcome]. [archivePulls] says a hidden archive comes
  /// back with a pull here (else it is in the header's menu),
  /// [archiveSwipes] that its row hides by a swipe.
  static Bulletin of(
    ChatListOutcome$Done outcome,
    ChatListStrings strings, {
    required bool archivePulls,
    required bool archiveSwipes,
  }) {
    final ChatListStrings(:actions, :archive, :folders) = strings;
    return switch (outcome.notice) {
      ChatListNotice$Pinned(:final count, :final pinned) =>
        ChatBulletins.notice(
          pinned ? actions.pinned(count) : actions.unpinned(count),
        ),
      ChatListNotice$Muted(:final mute) => ChatBulletins.notice(
        _muted(actions, mute),
      ),
      ChatListNotice$Archived(:final count, :final archived) => Bulletin(
        message: archived ? actions.archived(count) : actions.unarchived(count),
        action: _undoOf(outcome),
      ),
      ChatListNotice$FirstArchived(:final count) when archiveSwipes => Bulletin(
        title: actions.archived(count),
        message: archive.swipeToHide,
      ),
      ChatListNotice$FirstArchived(:final count) => Bulletin(
        message: actions.archived(count),
      ),
      ChatListNotice$ArchiveRow(hidden: true) => Bulletin(
        title: archive.hidden,
        message: archivePulls ? archive.hiddenHint : archive.hiddenInMenu,
        leading: const BulletinLeading.icon(ChromeIconId.archive),
      ),
      ChatListNotice$ArchiveRow() => Bulletin(
        message: archive.pinned,
        leading: const BulletinLeading.icon(ChatBulletins.infoIcon),
      ),
      ChatListNotice$AddedToFolder(:final count, :final title) =>
        ChatBulletins.notice(folders.addedTo(count, title)),
      ChatListNotice$Deleted(:final kinds) => Bulletin(
        message: switch (kinds) {
          [ChatKind.group] => actions.leftGroup,
          [ChatKind.channel] => actions.leftChannel,
          [_] => actions.chatDeleted,
          _ => actions.chatsDeleted,
        },
        action: _undoOf(outcome),
      ),
    };
  }

  /// The words of a refusal for [refusal].
  static String refusedWords(
    ChatListRefusal refusal,
    ChatListStrings strings,
    AppLocalizations l10n,
  ) => switch (refusal) {
    ChatListRefusal.pinLimit => strings.actions.pinLimitReached,
    ChatListRefusal.folderLimit => strings.folders.folderLimit,
    ChatListRefusal.folderChatLimit => strings.folders.chatLimit,
    ChatListRefusal.foldersNotChanged => l10n.foldersNotChanged,
  };

  static BulletinAction? _undoOf(ChatListOutcome$Done outcome) =>
      switch (outcome.undo) {
        ChatListUndo(:final onUndo, :final onCommit) => BulletinAction.undo(
          onUndo: onUndo,
          onCommit: onCommit,
        ),
        null => null,
      };

  static String _muted(ChatListActionStrings strings, ChatMute mute) =>
      switch (mute.until) {
        null => strings.notificationsUnmuted,
        _ when mute.isForever => strings.notificationsMuted,
        final until => strings.notificationsMutedFor(
          ChatMuteChoices.wordsOf(
            strings,
            Duration(
              hours: (until.difference(DateTime.now()).inMinutes / 60).round(),
            ),
            asDuration: true,
          ),
        ),
      };
}
