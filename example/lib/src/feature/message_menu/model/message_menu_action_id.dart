import 'package:chat_scroll_view/chat_scroll_view.dart';

/// Stable action ids of the message menu's rows.
///
/// String values match [ChatMessageMenuAction.id] on the package presenter.
/// Labels change with the platform and with bulk vs single; **ids** stay
/// stable for [MessageMenuSession] dispatch and [MessageMenuSession.excludeActionIds].
abstract final class MessageMenuActionId {
  /// Reply to the target message.
  static const reply = 'reply';

  /// Copy message body / selected set as text (label varies).
  static const copy = 'copy';

  /// Copy the live **text selection** snapshot from the request.
  static const copySelected = 'copy_selected';

  /// Copy the URL from an inline link hit on the request.
  static const copyLink = 'copy_link';

  /// Copy the code payload from an inline code hit on the request.
  static const copyCode = 'copy_code';

  /// Pin the target message.
  static const pin = 'pin';

  /// Forward the target message or selected set (label varies).
  static const forward = 'forward';

  /// Edit the target message.
  static const edit = 'edit';

  /// Delete the target message or selected set (label varies).
  static const delete = 'delete';

  /// Enter **message selection** starting at the target.
  static const select = 'select';

  /// Extend **message selection** from the nearest selected id through
  /// [ChatMessageMenuRequest.selectUpToIds].
  static const selectUpTo = 'select_up_to';

  /// Clear the selected set.
  static const clearSelection = 'clear_selection';

  /// Open the packs of the message's custom emoji: the "contains emoji from
  /// N packs" entry under the actions ([MessageEmojiPacks]).
  static const emojiPacks = 'emoji_packs';

  /// Open the pack sheet of the message's sticker.
  static const viewPack = 'view_pack';

  /// Mark the message's sticker as a favourite.
  static const addFavourite = 'add_favourite';

  /// Take the message's sticker out of the favourites.
  static const removeFavourite = 'remove_favourite';

  /// Save the message's GIF.
  static const saveGif = 'save_gif';

  /// Make a notification tone of the message's audio.
  static const saveTone = 'save_tone';

  /// Open the Logs screen on the message's events (debug builds; see
  /// [MessageMenuSession.onLogs]).
  static const messageLogs = 'message_logs';

  /// Send a failed message again (`ChatActions.retry`).
  static const retry = 'retry';

  /// Delete a message the server does not have: its send is cancelled and
  /// its row goes (`ChatActions.deleteUnsent`).
  static const deleteUnsent = 'delete_unsent';

  /// Cancel the sending of the one item the press was on
  /// (`ChatActions.cancelSending`).
  static const cancelSending = 'cancel_sending';

  /// Cancel the sending of the whole message on its way
  /// (`ChatActions.deleteUnsent`).
  static const cancelSendingMessage = 'cancel_sending_message';

  /// Cancel an edit on its way: the message goes back to its text before
  /// (`ChatActions.cancelEditing`).
  static const cancelEditing = 'cancel_editing';

  /// Forward the one item of an album the press was on
  /// (`ChatActions.forward`).
  static const forwardItem = 'forward_item';

  /// Delete the one item of an album the press was on
  /// (`ChatActions.deleteItem`).
  static const deleteItem = 'delete_item';
}
