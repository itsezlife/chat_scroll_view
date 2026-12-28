import 'package:chrome_foundation/src/strings/spent_media_strings.dart';
import 'package:chrome_foundation/src/strings/veiled_media_strings.dart';

/// Strings of the chat list: its rows' prefixes and dates, the archive row,
/// a page that failed, and what assistive technology reads of a row.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation. Which date form a row shows (time, weekday, day and month,
/// full date) is the chat list's rule; how each form reads is here.
final class ChatListStrings {
  /// Chat list strings with every member given.
  const ChatListStrings({
    required this.draft,
    required this.you,
    required this.archivedChats,
    required this.loadMoreFailed,
    required this.retry,
    required this.time,
    required this.weekday,
    required this.dayMonth,
    required this.fullDate,
    required this.unread,
    required this.mentioned,
    required this.reacted,
    required this.markedUnread,
    required this.pinned,
    required this.muted,
    required this.sending,
    required this.sent,
    required this.read,
    required this.failed,
    required this.photo,
    required this.video,
    required this.gif,
    required this.sticker,
    required this.file,
    required this.voice,
    required this.roundVideo,
    required this.location,
    required this.contact,
    required this.album,
    required this.photos,
    required this.media,
    required this.veiled,
    required this.spent,
    required this.actions,
    required this.archive,
    required this.swipe,
    required this.folders,
    required this.header,
  });

  /// The prefix of an unsent draft, without its colon ("Draft").
  final String draft;

  /// The prefix of the user's own message in a group, without its colon
  /// ("You").
  final String you;

  /// The archive row's title.
  final String archivedChats;

  /// The row at the list's end when a page did not load.
  final String loadMoreFailed;

  /// The action that asks the failed page again.
  final String retry;

  /// A local time of day; [use24h] is the device's setting.
  final String Function(DateTime local, {required bool use24h}) time;

  /// A local date's day of the week, short ("Mon").
  final String Function(DateTime local) weekday;

  /// A local date's day and month, short ("Jan 05").
  final String Function(DateTime local) dayMonth;

  /// A local date with its year ("05.01.25").
  final String Function(DateTime local) fullDate;

  /// Spoken: [count] unread messages.
  final String Function(int count) unread;

  /// Spoken: an unread message mentions the user.
  final String mentioned;

  /// Spoken: someone reacted to the user's messages since the chat was
  /// last read.
  final String reacted;

  /// Spoken: the user marked the chat unread.
  final String markedUnread;

  /// Spoken: the chat is pinned.
  final String pinned;

  /// Spoken: the chat is muted.
  final String muted;

  /// Spoken: the user's last message is sending.
  final String sending;

  /// Spoken: the user's last message is sent, not read yet.
  final String sent;

  /// Spoken: the user's last message is read.
  final String read;

  /// Spoken: the user's last message failed to send.
  final String failed;

  // --- What a preview names a message by -----------------------------------
  //
  // A row shows one of these in place of a message's words when it has none
  // (a caption takes their place), in the media colour.

  /// A photo ("Photo").
  final String photo;

  /// A video ("Video").
  final String video;

  /// A GIF ("GIF").
  final String gif;

  /// A sticker, after the emoji it stands for when known ("Sticker").
  final String sticker;

  /// A file without a name ("File"); a named one shows its name.
  final String file;

  /// A voice message ("Voice message").
  final String voice;

  /// A round video message ("Video message").
  final String roundVideo;

  /// A location ("Location").
  final String location;

  /// A contact ("Contact").
  final String contact;

  /// An album that names no count ("Album").
  final String album;

  /// An album of [count] photos ("3 photos").
  final String Function(int count) photos;

  /// An album of [count] items of more than one kind, or of videos
  /// ("3 media").
  final String Function(int count) media;

  /// A last message whose media went once it was opened.
  final SpentMediaStrings spent;

  /// A photo or a video that goes after it is opened, not opened yet.
  final VeiledMediaStrings veiled;

  /// What the user does to whole chats: the actions, the delete's
  /// question, the notices after.
  final ChatListActionStrings actions;

  /// The archive row's menu, its pull and the notices of hiding it.
  final ChatListArchiveStrings archive;

  /// The words under a row swiped aside.
  final ChatListSwipeStrings swipe;

  /// The folder tabs over the list: their titles, their menu, their edit
  /// mode, an empty folder, and the notices of the folder commands.
  final ChatListFolderStrings folders;

  /// The list's header: its title, the search field's hint, and what
  /// assistive technology reads of its bare icon cells.
  final ChatListHeaderStrings header;
}

/// Strings of the chat list's header.
final class ChatListHeaderStrings {
  /// Header strings with every member given.
  const ChatListHeaderStrings({
    required this.title,
    required this.search,
    required this.moreOptions,
    required this.settings,
  });

  /// The list's title ("Chats").
  final String title;

  /// The search field's hint, and the bar's search cell's label
  /// ("Search").
  final String search;

  /// The overflow cell's label ("More options").
  final String moreOptions;

  /// The settings cell's label ("Settings").
  final String settings;
}

/// Strings of the user's folders over the chat list: the tabs, a tab's
/// menu and edit mode, an empty folder's page, and the notices of adding
/// chats to a folder.
final class ChatListFolderStrings {
  /// Folder strings with every member given.
  const ChatListFolderStrings({
    required this.allChats,
    required this.all,
    required this.reorder,
    required this.editFolder,
    required this.editFolders,
    required this.muteAll,
    required this.unmuteAll,
    required this.markAllAsRead,
    required this.delete,
    required this.deleteTitle,
    required this.deleteQuestion,
    required this.done,
    required this.remove,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.addToFolder,
    required this.addedTo,
    required this.folderLimit,
    required this.chatLimit,
  });

  /// The first tab, the whole list ("All chats").
  final String allChats;

  /// The first tab's title when the tabs do not fit ("All").
  final String all;

  /// A tab menu's row that starts the edit mode ("Reorder").
  final String reorder;

  /// A user folder's menu row that opens its editor ("Edit folder").
  final String editFolder;

  /// The first tab's menu row that opens the folders' settings ("Edit
  /// folders").
  final String editFolders;

  /// The menu row that mutes every chat of the folder ("Mute all").
  final String muteAll;

  /// The menu row that unmutes them ("Unmute all").
  final String unmuteAll;

  /// The menu row that reads every chat of the folder ("Mark all as
  /// read").
  final String markAllAsRead;

  /// The menu row that deletes the folder ("Delete").
  final String delete;

  /// The delete question's title ("Delete folder").
  final String deleteTitle;

  /// The delete question ("Are you sure you want to delete this folder?").
  final String deleteQuestion;

  /// What ends the edit mode ("Done").
  final String done;

  /// What assistive technology reads of a tab's remove mark in the edit
  /// mode ("Remove folder").
  final String remove;

  /// An empty folder's title ("No chats found").
  final String emptyTitle;

  /// An empty folder's line ("No chats currently belong to this
  /// folder.").
  final String emptyMessage;

  /// The selection's menu row that adds the chats to a folder ("Add to
  /// folder").
  final String addToFolder;

  /// The notice after adding [count] chats to the folder [folder] ("Chat
  /// added to Work").
  final String Function(int count, String folder) addedTo;

  /// The notice when the user has as many folders as allowed ("You have
  /// reached the limit of folders.").
  final String folderLimit;

  /// The notice when a folder names as many chats as allowed ("Sorry, this
  /// folder can't have more chats.").
  final String chatLimit;
}

/// Strings of the archive row: its menu, the pull that reveals it while it
/// is hidden, and the notices of hiding and pinning it.
final class ChatListArchiveStrings {
  /// Archive strings with every member given.
  const ChatListArchiveStrings({
    required this.markAllAsRead,
    required this.hide,
    required this.pin,
    required this.hidden,
    required this.hiddenHint,
    required this.hiddenInMenu,
    required this.pinned,
    required this.pullDown,
    required this.release,
    required this.swipeToHide,
    required this.help,
  });

  /// The menu's row that reads every archived chat ("Mark all as read").
  final String markAllAsRead;

  /// The menu's row that hides the archive ("Hide above the list").
  final String hide;

  /// The menu's row that pins it back ("Pin in the list").
  final String pin;

  /// The notice's title after hiding it ("Archive hidden.").
  final String hidden;

  /// The notice's line after hiding it where a pull reveals it ("Swipe down
  /// to see the archive.").
  final String hiddenHint;

  /// The notice's line after hiding it where it moves to a menu ("You can
  /// open it from the menu.").
  final String hiddenInMenu;

  /// The notice after pinning it ("Archive pinned.").
  final String pinned;

  /// The pull's words before it arms ("Swipe down for archive").
  final String pullDown;

  /// The pull's words once armed ("Release for archive").
  final String release;

  /// The line under the first archive's notice, where the archive row
  /// hides by its swipe ("Hide the archive by swiping left on it.").
  final String swipeToHide;

  /// The help sheet shown the first time the archive opens.
  final ChatListArchiveHelpStrings help;
}

/// Strings of the archive's help sheet: what the archive is and how its
/// chats and its row move.
final class ChatListArchiveHelpStrings {
  /// Help strings with every member given.
  const ChatListArchiveHelpStrings({
    required this.title,
    required this.subtitle,
    required this.archivedTitle,
    required this.archivedText,
    required this.hidingTitle,
    required this.hidingText,
    required this.done,
  });

  /// The sheet's title ("This is your Archive").
  final String title;

  /// The line under it: what happens to an archived chat that receives a
  /// message.
  final String subtitle;

  /// The first section's title ("Archived Chats").
  final String archivedTitle;

  /// The first section's line: how a chat moves in and out.
  final String archivedText;

  /// The second section's title ("Hiding Archive").
  final String hidingTitle;

  /// The second section's line: how the archive row hides.
  final String hidingText;

  /// The button that closes the sheet ("Got it").
  final String done;
}

/// The words under a chat list row swiped aside: its action, short enough
/// for the slot under the action's glyph.
final class ChatListSwipeStrings {
  /// Swipe strings with every member given.
  const ChatListSwipeStrings({
    required this.archive,
    required this.unarchive,
    required this.pin,
    required this.unpin,
    required this.read,
    required this.unread,
    required this.mute,
    required this.unmute,
    required this.delete,
    required this.hideArchive,
    required this.pinArchive,
  });

  /// "Archive".
  final String archive;

  /// "Unarchive".
  final String unarchive;

  /// "Pin".
  final String pin;

  /// "Unpin".
  final String unpin;

  /// "Read": mark the chat as read.
  final String read;

  /// "Unread": mark the chat as unread.
  final String unread;

  /// "Mute".
  final String mute;

  /// "Unmute".
  final String unmute;

  /// "Delete".
  final String delete;

  /// "Hide": the archive row hidden above the list.
  final String hideArchive;

  /// "Pin": the hidden archive row pinned in the list again.
  final String pinArchive;
}

/// Strings of the chat list's actions on whole chats (the selection's
/// header, a chat preview's menu), the delete's question and the notices
/// they raise.
///
/// A sentence that names a chat marks the name with `**` on each side; the
/// skin draws it bold.
final class ChatListActionStrings {
  /// Action strings with every member given.
  const ChatListActionStrings({
    required this.markAsRead,
    required this.markAsUnread,
    required this.pin,
    required this.unpin,
    required this.mute,
    required this.unmute,
    required this.archive,
    required this.unarchive,
    required this.delete,
    required this.cancel,
    required this.clearSelection,
    required this.deleteChatTitle,
    required this.deleteChatQuestion,
    required this.deleteSavedQuestion,
    required this.alsoDeleteFor,
    required this.deleteChatButton,
    required this.leaveGroupTitle,
    required this.deleteAndLeaveGroupQuestion,
    required this.leaveChannelTitle,
    required this.leaveChannelQuestion,
    required this.leaveChannelButton,
    required this.deleteChatsTitle,
    required this.deleteChatsQuestion,
    required this.deleteForBothSides,
    required this.chatDeleted,
    required this.chatsDeleted,
    required this.leftGroup,
    required this.leftChannel,
    required this.undo,
    required this.notificationsMuted,
    required this.notificationsMutedFor,
    required this.notificationsUnmuted,
    required this.archived,
    required this.unarchived,
    required this.pinLimitReached,
    required this.pinned,
    required this.unpinned,
    required this.notifications,
    required this.muteForHours,
    required this.muteForDays,
    required this.muteForever,
  });

  /// "Mark as read".
  final String markAsRead;

  /// "Mark as unread".
  final String markAsUnread;

  /// "Pin".
  final String pin;

  /// "Unpin".
  final String unpin;

  /// "Mute".
  final String mute;

  /// "Unmute".
  final String unmute;

  /// "Archive".
  final String archive;

  /// "Unarchive".
  final String unarchive;

  /// "Delete".
  final String delete;

  /// "Cancel": the question's dismissing button.
  final String cancel;

  /// The selection's close, to assistive technology ("Clear selection").
  final String clearSelection;

  /// The delete question's title for a direct or saved chat
  /// ("Delete Chat").
  final String deleteChatTitle;

  /// "Are you sure you want to delete the chat with **name**?"
  final String Function(String name) deleteChatQuestion;

  /// "Are you sure you want to delete **Saved Messages**?"
  final String deleteSavedQuestion;

  /// The checkbox that deletes for the other side too ("Also delete for
  /// name").
  final String Function(String name) alsoDeleteFor;

  /// The confirming button of a direct, saved or group chat's delete
  /// ("Delete Chat").
  final String deleteChatButton;

  /// The question's title for a group ("Leave Group").
  final String leaveGroupTitle;

  /// "Are you sure you want to delete and leave the group **title**?"
  final String Function(String title) deleteAndLeaveGroupQuestion;

  /// The question's title for a channel ("Leave Channel").
  final String leaveChannelTitle;

  /// "Are you sure you want to leave **title**?"
  final String Function(String title) leaveChannelQuestion;

  /// The confirming button of a channel's leave ("Leave channel").
  final String leaveChannelButton;

  /// The question's title for several chats ("Delete 3 chats").
  final String Function(int count) deleteChatsTitle;

  /// "Are you sure you want to delete selected chats?"
  final String deleteChatsQuestion;

  /// The checkbox of several chats' delete ("Delete for both sides where
  /// possible").
  final String deleteForBothSides;

  /// The notice after a chat's delete ("Chat deleted").
  final String chatDeleted;

  /// The notice after several chats' delete ("Chats deleted.").
  final String chatsDeleted;

  /// The notice after leaving a group ("You left the group.").
  final String leftGroup;

  /// The notice after leaving a channel ("You left the channel.").
  final String leftChannel;

  /// The notices' undo ("Undo").
  final String undo;

  /// "Notifications muted".
  final String notificationsMuted;

  /// "Notifications muted for 8 hours": [duration] in words from
  /// [muteForHours] / [muteForDays]' counts.
  final String Function(String duration) notificationsMutedFor;

  /// "Notifications unmuted".
  final String notificationsUnmuted;

  /// The notice after archiving [count] chats ("Chat archived.").
  final String Function(int count) archived;

  /// The notice after unarchiving [count] chats ("Chat unarchived.").
  final String Function(int count) unarchived;

  /// "Sorry, you can't pin any more chats to the top."
  final String pinLimitReached;

  /// The notice after pinning [count] chats ("Chat pinned").
  final String Function(int count) pinned;

  /// The notice after unpinning [count] chats ("Chat unpinned").
  final String Function(int count) unpinned;

  /// The mute choices' title ("Notifications").
  final String notifications;

  /// "Mute for 1 hour" / "Mute for 8 hours"; with `asDuration` the
  /// duration alone ("8 hours").
  final String Function(int hours, {bool asDuration}) muteForHours;

  /// "Mute for 2 days"; with `asDuration` the duration alone ("2 days").
  final String Function(int days, {bool asDuration}) muteForDays;

  /// The choice that mutes for good ("Disable").
  final String muteForever;
}
