import 'package:chat_scroll_view/src/chat_list/chat_list_actions.dart';
import 'package:content_model/content_model.dart' show ChatSummary;
import 'package:meta/meta.dart';

/// The one swipe action a chat list offers, as the user sets it: the same
/// for every row and every tab of the list.
///
/// A host keeps the user's choice ([ChatListController.swipeAction]); none
/// chosen yet means the policy's default (`ChatListSwipePolicy.defaultAction`).
enum ChatSwipeAction {
  /// No swipe: the rows do not move sideways.
  none,

  /// Archive the chat (unarchive inside the archive).
  archive,

  /// Pin or unpin the chat.
  pin,

  /// Mark the chat as read, or as unread when it is read.
  read,

  /// Mute or unmute the chat.
  mute,

  /// Delete the chat.
  delete,

  /// Page to the next folder: the horizontal drag is the folder pager's,
  /// and a row swipes only when the account has no folders, then as
  /// [archive].
  changeFolder;

  /// The action a list takes for this setting: [changeFolder] reads as
  /// [archive] when the account has no [filters] (no folder to page to).
  ChatSwipeAction resolvedFor({required bool filters}) =>
      this == changeFolder && !filters ? archive : this;
}

/// What a swipe does to one row: the action in the form the row's state
/// gives it.
enum ChatSwipeForm {
  /// Move the chat to the archive.
  archive,

  /// Take the chat out of the archive.
  unarchive,

  /// Pin the chat.
  pin,

  /// Take the chat's pin off.
  unpin,

  /// Mark the chat as read.
  read,

  /// Mark the chat as unread.
  unread,

  /// Mute the chat.
  mute,

  /// Unmute the chat.
  unmute,

  /// Delete the chat.
  delete,

  /// Hide the archive row above the list.
  hideArchive,

  /// Pin the hidden archive row in the list again.
  pinArchive,
}

/// How a swipe past its threshold ends.
enum ChatSwipeCommit {
  /// The action runs on release and the row returns to rest; the chat
  /// stays in the list.
  springBack,

  /// The row flies out of the list and the action runs when it is out;
  /// the chat leaves the list.
  flyOut,
}

/// Where a row is listed, for the swipe's rules.
enum ChatSwipePlace {
  /// The main list ("All chats").
  main,

  /// The archive's own list.
  archive,

  /// A user's folder.
  filter,

  /// A user's folder that leaves read chats out: a chat marked read there
  /// leaves it.
  unreadFilter,
}

/// What one row offers a swipe: its [form] and how it [commit]s.
@immutable
final class ChatSwipeOffer {
  /// An offer of [form], committing by [commit].
  const ChatSwipeOffer(this.form, this.commit);

  /// What the swipe does.
  final ChatSwipeForm form;

  /// How it ends past the threshold.
  final ChatSwipeCommit commit;

  @override
  bool operator ==(Object other) =>
      other is ChatSwipeOffer && other.form == form && other.commit == commit;

  @override
  int get hashCode => Object.hash(form, commit);

  @override
  String toString() => 'ChatSwipeOffer(${form.name}, ${commit.name})';
}

/// Which swipe a row offers: the rule table over the list's setting, the
/// row's state and where it is listed. Pure, read by the controller and
/// any skin.
///
/// A chat's row ([chat]):
///
/// | Setting | Place | Chat | Offer |
/// | --- | --- | --- | --- |
/// | none | any | any | none |
/// | any but none | archive | any | unarchive, fly out |
/// | change folder | main, filter | the account has folders | none (the pager's drag) |
/// | change folder | main | no folders | as archive |
/// | archive | main | the saved chat | none |
/// | archive | filter, unread filter | any | none (the pager's drag) |
/// | archive | main | other | archive, fly out |
/// | pin | main, filter | pinned / not | unpin / pin, spring back |
/// | read | main, filter | unread or marked / read | read / unread, spring back |
/// | read | unread filter | unread or marked | read, fly out (it leaves the folder) |
/// | mute | main, filter | muted / not | unmute / mute, spring back |
/// | delete | main, filter | any | delete, spring back |
///
/// The archive row ([archiveRow]): none for the setting none, or change
/// folder with folders; else hide (fly out) while it is pinned in the
/// list, pin (spring back) while it is hidden and pulled into view.
///
/// The folder pager's drag ([pagerSwipes]) is the other side of the same
/// table: a horizontal drag goes to the pager exactly where the rows give
/// it up.
///
/// | Setting | Place | The horizontal drag goes to |
/// | --- | --- | --- |
/// | change folder | main, filter | the pager |
/// | archive | main | the row |
/// | archive | filter, unread filter | the pager |
/// | pin, read, mute, delete | any | the row (folders change by a tap on a tab) |
/// | none | main, filter | the pager (no row swipes) |
/// | any | archive | the row (the archive's list has no pager) |
abstract final class ChatSwipeActionOf {
  /// The offer of [chat]'s row under the list's [action] setting, listed
  /// in [place], with [filters] when the account has folders; [policy]
  /// names the saved chat. Null: the row does not swipe.
  static ChatSwipeOffer? chat(
    ChatSummary chat, {
    required ChatSwipeAction action,
    ChatSwipePlace place = ChatSwipePlace.main,
    bool filters = false,
    ChatListActionPolicy policy = const ChatListActionPolicy(),
  }) {
    if (action == ChatSwipeAction.none) return null;
    if (place == ChatSwipePlace.archive) {
      return const ChatSwipeOffer(
        ChatSwipeForm.unarchive,
        ChatSwipeCommit.flyOut,
      );
    }
    final inFilter = place != ChatSwipePlace.main;
    final unread = chat.unreadCount > 0 || chat.markedUnread;
    return switch (action.resolvedFor(filters: filters)) {
      ChatSwipeAction.none || ChatSwipeAction.changeFolder => null,
      ChatSwipeAction.archive when policy.isSaved(chat) || inFilter => null,
      ChatSwipeAction.archive => const ChatSwipeOffer(
        ChatSwipeForm.archive,
        ChatSwipeCommit.flyOut,
      ),
      ChatSwipeAction.pin => ChatSwipeOffer(
        chat.pinnedRank == null ? ChatSwipeForm.pin : ChatSwipeForm.unpin,
        ChatSwipeCommit.springBack,
      ),
      ChatSwipeAction.read => ChatSwipeOffer(
        unread ? ChatSwipeForm.read : ChatSwipeForm.unread,
        unread && place == ChatSwipePlace.unreadFilter
            ? ChatSwipeCommit.flyOut
            : ChatSwipeCommit.springBack,
      ),
      ChatSwipeAction.mute => ChatSwipeOffer(
        chat.muted ? ChatSwipeForm.unmute : ChatSwipeForm.mute,
        ChatSwipeCommit.springBack,
      ),
      ChatSwipeAction.delete => const ChatSwipeOffer(
        ChatSwipeForm.delete,
        ChatSwipeCommit.springBack,
      ),
    };
  }

  /// Whether the folder pager takes a horizontal drag on the list in
  /// [place] under the list's [action] setting (see the class docs). False
  /// without [filters]: no folder to page to.
  static bool pagerSwipes({
    required ChatSwipeAction action,
    required ChatSwipePlace place,
    required bool filters,
  }) {
    if (!filters || place == ChatSwipePlace.archive) return false;
    return switch (action.resolvedFor(filters: filters)) {
      ChatSwipeAction.none || ChatSwipeAction.changeFolder => true,
      ChatSwipeAction.archive => place != ChatSwipePlace.main,
      ChatSwipeAction.pin ||
      ChatSwipeAction.read ||
      ChatSwipeAction.mute ||
      ChatSwipeAction.delete => false,
    };
  }

  /// The offer of the archive row under the list's [action] setting, the
  /// row [hidden] above the list or pinned in it, with [filters] when the
  /// account has folders. Null: the row does not swipe.
  static ChatSwipeOffer? archiveRow({
    required ChatSwipeAction action,
    required bool hidden,
    bool filters = false,
  }) => switch (action.resolvedFor(filters: filters)) {
    ChatSwipeAction.none || ChatSwipeAction.changeFolder => null,
    _ when hidden => const ChatSwipeOffer(
      ChatSwipeForm.pinArchive,
      ChatSwipeCommit.springBack,
    ),
    _ => const ChatSwipeOffer(
      ChatSwipeForm.hideArchive,
      ChatSwipeCommit.flyOut,
    ),
  };
}
