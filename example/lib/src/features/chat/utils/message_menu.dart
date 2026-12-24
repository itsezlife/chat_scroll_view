import 'dart:async';

import 'package:bulletins/bulletins.dart' show BulletinSurfaces;
import 'package:chat_capabilities/chat_capabilities.dart'
    show ProtectionFlags, WriteAccess;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/app/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/demo_reaction_set.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_delivery.dart'
    show DemoErrorBadgePart;
import 'package:chat_scroll_view_example/src/features/chat/save/chat_save_entries.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_copy.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_copy_feedback.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_messages_copy_format.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/message_emoji_packs.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/message_menu_icons.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/message_menu_media.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/message_menu_picker.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/message_menu_policy.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/message_menu_reactors.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/message_menu_chrome.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/message_menu_reaction.dart';
import 'package:chat_ui/chat_ui.dart' show ReactionFlight;
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeIconId, ChromeInputClass;
import 'package:content_model/content_model.dart'
    show
        LibraryEdit,
        MediaItem,
        MediaItemKind,
        PackId,
        PickSource,
        Reaction,
        ReactionStrip,
        RichClipboard;
import 'package:content_model/content_model.dart' as model show RichText;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:message_media/message_media.dart'
    show LinkPreviewHitPart, MediaHitPart, MediaItemAction, MediaPart;

/// Stable action ids of the message menu's rows.
///
/// String values match [ChatMessageMenuAction.id] on the package presenter.
/// Labels change with the platform and with bulk vs single; **ids** stay
/// stable for [MessageMenu] dispatch and [MessageMenu.excludeActionIds].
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

  /// Open the Logs screen on the message's events (debug builds; see
  /// [MessageMenuActions.onMessageLogs]).
  static const messageLogs = 'message_logs';

  /// Send a failed message again ([MessageMenuActions.onRetry]).
  static const retry = 'retry';

  /// Delete a message the server does not have: its send is cancelled and
  /// its row goes ([MessageMenuActions.onDeleteUnsent]).
  static const deleteUnsent = 'delete_unsent';

  /// Cancel the sending of the one item the press was on
  /// ([MessageMenuActions.onCancelSending]).
  static const cancelSending = 'cancel_sending';

  /// Cancel the sending of the whole message on its way
  /// ([MessageMenuActions.onDeleteUnsent]).
  static const cancelSendingMessage = 'cancel_sending_message';

  /// Cancel an edit on its way: the message goes back to its text before
  /// ([MessageMenuActions.onCancelEditing]).
  static const cancelEditing = 'cancel_editing';

  /// Forward the one item of an album the press was on
  /// ([MessageMenuActions.onForwardItem]).
  static const forwardItem = 'forward_item';

  /// Delete the one item of an album the press was on
  /// ([MessageMenuActions.onDeleteItem]).
  static const deleteItem = 'delete_item';
}

/// The rows of the message menu's entries: each [MessageMenuEntry] as the
/// platform labels it. Which entries a menu has, and in which order, is
/// [MessageMenuPolicy]'s.
abstract final class MessageMenuCatalog {
  /// The id of [entry]'s row; null for [MessageMenuEntry.media], which the
  /// per-item rows fill ([MessageMenuMediaRows]).
  static String? idOf(MessageMenuEntry entry) => switch (entry) {
    MessageMenuEntry.retry => MessageMenuActionId.retry,
    MessageMenuEntry.reply => MessageMenuActionId.reply,
    MessageMenuEntry.copy ||
    MessageMenuEntry.copySelectedMessages => MessageMenuActionId.copy,
    MessageMenuEntry.copySelectedText => MessageMenuActionId.copySelected,
    MessageMenuEntry.copyLink => MessageMenuActionId.copyLink,
    MessageMenuEntry.copyCode => MessageMenuActionId.copyCode,
    MessageMenuEntry.addFavourite => MessageMenuActionId.addFavourite,
    MessageMenuEntry.removeFavourite => MessageMenuActionId.removeFavourite,
    MessageMenuEntry.viewPack => MessageMenuActionId.viewPack,
    MessageMenuEntry.saveGif => MessageMenuActionId.saveGif,
    MessageMenuEntry.media => null,
    MessageMenuEntry.edit => MessageMenuActionId.edit,
    MessageMenuEntry.pin => MessageMenuActionId.pin,
    MessageMenuEntry.forward ||
    MessageMenuEntry.forwardSelected => MessageMenuActionId.forward,
    MessageMenuEntry.forwardItem => MessageMenuActionId.forwardItem,
    MessageMenuEntry.deleteItem => MessageMenuActionId.deleteItem,
    MessageMenuEntry.cancelSending => MessageMenuActionId.cancelSendingMessage,
    MessageMenuEntry.cancelSendingItem => MessageMenuActionId.cancelSending,
    MessageMenuEntry.cancelEditing => MessageMenuActionId.cancelEditing,
    MessageMenuEntry.deleteUnsent => MessageMenuActionId.deleteUnsent,
    MessageMenuEntry.delete ||
    MessageMenuEntry.deleteSelected => MessageMenuActionId.delete,
    MessageMenuEntry.select => MessageMenuActionId.select,
    MessageMenuEntry.selectUpTo => MessageMenuActionId.selectUpTo,
    MessageMenuEntry.clearSelection => MessageMenuActionId.clearSelection,
  };

  /// The row of [entry] under [policy], [content] the message's sticker
  /// (whose pack row reads by whether it is installed); null for
  /// [MessageMenuEntry.media].
  static ChatMessageMenuItem? rowOf(
    MessageMenuEntry entry,
    MessageMenuPolicy policy, {
    MessageMenuContent? content,
  }) {
    final id = idOf(entry);
    if (id == null) return null;
    final (label, icon) = _lookOf(entry, policy, content);
    return ChatMessageMenuItem(id: id, label: label, icon: icon);
  }

  static (String, IconData) _lookOf(
    MessageMenuEntry entry,
    MessageMenuPolicy policy,
    MessageMenuContent? content,
  ) => switch (entry) {
    MessageMenuEntry.retry => (
      'Retry',
      MessageMenuIcons.of(ChromeIconId.retry),
    ),
    MessageMenuEntry.reply => (
      'Reply',
      MessageMenuIcons.of(ChromeIconId.reply),
    ),
    MessageMenuEntry.copy => ('Copy', MessageMenuIcons.of(ChromeIconId.copy)),
    MessageMenuEntry.copySelectedMessages => (
      'Copy Selected as Text',
      MessageMenuIcons.of(ChromeIconId.copy),
    ),
    MessageMenuEntry.copySelectedText => (
      'Copy Selected Text',
      MessageMenuIcons.of(ChromeIconId.copy),
    ),
    MessageMenuEntry.copyLink => (
      'Copy link',
      MessageMenuIcons.of(ChromeIconId.link),
    ),
    MessageMenuEntry.copyCode => (
      'Copy code',
      MessageMenuIcons.of(ChromeIconId.code),
    ),
    MessageMenuEntry.addFavourite => (
      'Add to Favorites',
      MessageMenuIcons.of(ChromeIconId.favourite),
    ),
    MessageMenuEntry.removeFavourite => (
      switch (policy) {
        MessageMenuPolicy$Android() ||
        MessageMenuPolicy$Web() => 'Delete from Favorites',
        MessageMenuPolicy$IOS() ||
        MessageMenuPolicy$Desktop() => 'Remove from Favorites',
      },
      MessageMenuIcons.of(ChromeIconId.unfavourite),
    ),
    MessageMenuEntry.viewPack => (
      switch ((policy, content)) {
        (MessageMenuPolicy$Android(), _) => 'Add to Stickers',
        (
          MessageMenuPolicy$Desktop(),
          MessageMenuContent$Sticker(packInstalled: false),
        ) =>
          'Add stickers',
        (MessageMenuPolicy$Desktop(), _) => 'View sticker set',
        (MessageMenuPolicy$IOS() || MessageMenuPolicy$Web(), _) => 'View Pack',
      },
      MessageMenuIcons.of(ChromeIconId.stickers),
    ),
    MessageMenuEntry.saveGif => (
      switch (policy) {
        MessageMenuPolicy$Android() ||
        MessageMenuPolicy$Web() => 'Save to GIFs',
        MessageMenuPolicy$IOS() || MessageMenuPolicy$Desktop() => 'Save GIF',
      },
      MessageMenuIcons.of(ChromeIconId.gif),
    ),
    MessageMenuEntry.media => ('', MessageMenuIcons.of(ChromeIconId.image)),
    MessageMenuEntry.edit => ('Edit', MessageMenuIcons.of(ChromeIconId.edit)),
    MessageMenuEntry.pin => ('Pin', MessageMenuIcons.of(ChromeIconId.pin)),
    MessageMenuEntry.forward || MessageMenuEntry.forwardItem => (
      'Forward',
      MessageMenuIcons.of(ChromeIconId.forward),
    ),
    MessageMenuEntry.forwardSelected => (
      'Forward Selected',
      MessageMenuIcons.of(ChromeIconId.forward),
    ),
    MessageMenuEntry.cancelSending || MessageMenuEntry.cancelSendingItem => (
      switch (policy) {
        MessageMenuPolicy$Android() ||
        MessageMenuPolicy$Web() => 'Cancel sending',
        MessageMenuPolicy$IOS() => 'Cancel Sending',
        MessageMenuPolicy$Desktop() => 'Cancel upload',
      },
      MessageMenuIcons.of(ChromeIconId.delete),
    ),
    // Android names the cancel of an edit as the cancel of a send.
    MessageMenuEntry.cancelEditing => (
      switch (policy) {
        MessageMenuPolicy$Android() => 'Cancel sending',
        MessageMenuPolicy$IOS() => 'Cancel Editing',
        MessageMenuPolicy$Desktop() ||
        MessageMenuPolicy$Web() => 'Cancel editing',
      },
      MessageMenuIcons.of(ChromeIconId.close),
    ),
    MessageMenuEntry.deleteUnsent ||
    MessageMenuEntry.delete ||
    MessageMenuEntry.deleteItem => (
      'Delete',
      MessageMenuIcons.of(ChromeIconId.delete),
    ),
    MessageMenuEntry.deleteSelected => (
      'Delete Selected',
      MessageMenuIcons.of(ChromeIconId.delete),
    ),
    MessageMenuEntry.select => (
      'Select',
      MessageMenuIcons.of(ChromeIconId.select),
    ),
    MessageMenuEntry.selectUpTo => (
      'Select up to this message',
      MessageMenuIcons.of(ChromeIconId.selectUpTo),
    ),
    MessageMenuEntry.clearSelection => (
      'Clear Selection',
      MessageMenuIcons.of(ChromeIconId.deselect),
    ),
  };

  /// The rows that copy something of the message.
  static const Set<String> _copyActionIds = {
    MessageMenuActionId.copy,
    MessageMenuActionId.copySelected,
    MessageMenuActionId.copyLink,
    MessageMenuActionId.copyCode,
  };

  /// Whether the row [actionId] copies something of the message.
  static bool isCopyAction(String actionId) =>
      _copyActionIds.contains(actionId);

  /// Drops rows whose [ChatMessageMenuItem.id] is in [excludeActionIds].
  static List<ChatMessageMenuItem> excluding(
    List<ChatMessageMenuItem> items,
    Iterable<String>? excludeActionIds,
  ) {
    if (excludeActionIds == null) return items;
    final banned = excludeActionIds is Set<String>
        ? excludeActionIds
        : excludeActionIds.toSet();
    if (banned.isEmpty) return items;
    return [
      for (final item in items)
        if (item is! ChatMessageMenuAction || !banned.contains(item.id)) item,
    ];
  }
}

/// Host verbs applied when a [MessageMenu] session chooses an action.
@immutable
final class MessageMenuActions {
  /// Creates the host action bundle.
  const MessageMenuActions({
    required this.onDelete,
    required this.onEdit,
    this.onDeleteSelected,
    this.onReply,
    this.onPin,
    this.onForward,
    this.onReact,
    this.onCopy,
    this.onCopySelected,
    this.onCopyLink,
    this.onCopyCode,
    this.onEmojiPacks,
    this.onViewPack,
    this.onLibraryEdit,
    this.onNotice,
    this.onMessageLogs,
    this.onDenied,
    this.onMediaAction,
    this.onMediaSave,
    this.onRetry,
    this.onDeleteUnsent,
    this.onCancelSending,
    this.onCancelEditing,
    this.onForwardItem,
    this.onDeleteItem,
  });

  /// Forwards [item] alone of the album with the given id: the item the
  /// press was on ([MessageMenuActionId.forwardItem]). Null shows the
  /// default notice.
  final void Function(int messageId, MediaItem item)? onForwardItem;

  /// Deletes [item] alone of the album with the given id, which keeps its
  /// other items ([MessageMenuActionId.deleteItem]).
  final void Function(int messageId, MediaItem item)? onDeleteItem;

  /// Cancels the sending of [item] of the message with the given id, which
  /// is on its way: the item the press was on
  /// ([MessageMenuActionId.cancelSending]).
  final void Function(int messageId, MediaItem item)? onCancelSending;

  /// Cancels the edit on its way of the message with the given id, which
  /// goes back to its text before ([MessageMenuActionId.cancelEditing]).
  final ValueChanged<int>? onCancelEditing;

  /// Sends the failed message with the given id again
  /// ([MessageMenuActionId.retry]).
  final ValueChanged<int>? onRetry;

  /// Deletes the message with the given id that the server does not have:
  /// a failed one, or one on its way, whose send is cancelled
  /// ([MessageMenuActionId.deleteUnsent],
  /// [MessageMenuActionId.cancelSendingMessage]).
  final ValueChanged<int>? onDeleteUnsent;

  /// A per-item row chosen on a media item of the message with the given
  /// id: the item and its action (save, copy, share).
  final void Function(int messageId, MediaItem item, MediaItemAction action)?
  onMediaAction;

  /// The save entry chosen on media of the message with the given id: the
  /// items it saves (one, or a whole album) and the entry, which says where.
  /// Protection is the saver's to check again: it may have changed while
  /// the menu was up.
  final void Function(
    int messageId,
    List<MediaItem> items,
    ChatSaveEntry entry,
  )?
  onMediaSave;

  /// Delete one message.
  final ValueChanged<int> onDelete;

  /// Edit one message.
  final ValueChanged<int> onEdit;

  /// Delete the selected set (preferred over repeated [onDelete] when set).
  final ValueChanged<Iterable<int>>? onDeleteSelected;

  /// Optional reply handler; default feedback when null.
  final ValueChanged<int>? onReply;

  /// Optional pin handler; default feedback when null.
  final ValueChanged<int>? onPin;

  /// Optional forward handler; receives target id and selected ids when
  /// over-selection.
  final void Function(int messageId, List<int> selectedIds)? onForward;

  /// The user chose a reaction for the message with the given id in the
  /// strip or the full picker, `picture` where its picture was on the screen
  /// and `source` how it was found; default feedback when null.
  final void Function(
    int messageId,
    Reaction reaction,
    Rect picture,
    PickSource source,
  )?
  onReact;

  /// After [MessageMenuActionId.copy] wrote the clipboard (message body or
  /// selected set as text). Receives the copied plain text.
  final ValueChanged<String>? onCopy;

  /// After [MessageMenuActionId.copySelected] wrote the live text-selection
  /// snapshot.
  final ValueChanged<String>? onCopySelected;

  /// After [MessageMenuActionId.copyLink] wrote the inline link URL.
  final ValueChanged<String>? onCopyLink;

  /// After [MessageMenuActionId.copyCode] wrote the inline code payload.
  final ValueChanged<String>? onCopyCode;

  /// Opens the packs of the message's custom emoji, each once, in order
  /// ([MessageMenuActionId.emojiPacks]).
  final ValueChanged<List<PackId>>? onEmojiPacks;

  /// Opens the pack of the message's sticker ([MessageMenuActionId.viewPack]).
  final ValueChanged<PackId>? onViewPack;

  /// Applies the library edit a content row asks for: a favourite added or
  /// taken away, a GIF saved.
  final ValueChanged<LibraryEdit>? onLibraryEdit;

  /// Shows what a demo row with no handler would do (a reaction, a reply, a
  /// pin, a forward): the host's bulletin. Nothing shows when null.
  final ValueChanged<String>? onNotice;

  /// A row chosen while the menu was up whose entry protection took away
  /// meanwhile (Forward, Save GIF; `MessageMenuPolicy.deniedBy`): the row's
  /// id and the message's. A copy row is refused through the selection
  /// facade instead (`ChatSelectionController.refusesCopy`), which reports
  /// it.
  final void Function(String actionId, int messageId)? onDenied;

  /// Opens the Logs screen on the events of the message with the given id
  /// ([MessageMenuActionId.messageLogs]). The row is in the menu of one
  /// message while this is set; the host sets it in debug builds only.
  final ValueChanged<int>? onMessageLogs;
}

/// Host-owned **message menu** session.
///
/// Wire once with data source, selection, and [MessageMenuActions]. Present
/// each [ChatMessageMenuRequest] via [present] (and an item's options from
/// their semantics action via [presentItem]): every trigger asks the one
/// [MessageMenuPolicy] for its entries and the reaction row, so no menu is
/// assembled anywhere else. Chrome stays on package [ChatMessageMenu.show].
final class MessageMenu {
  /// Creates a host message menu bound to [dataSource] and [actions].
  ///
  /// [policy] picks the entries' platform for a present; null picks the
  /// running one ([policyOf]).
  ///
  /// [excludeActionIds] drops rows by id after the policy answered (e.g.
  /// omit Reply / Forward where the chat cannot support them).
  MessageMenu({
    required this.dataSource,
    required this.actions,
    required this.clipboard,
    this.selection,
    this.policy,
    this.reactionsOf,
    this.chosenOf,
    this.picker,
    this.reactionFlight,
    this.excludeActionIds,
    this.canEdit,
    this.emojiPacks,
    this.reactors,
    this.contentOf,
    this.protectionOf,
    this.writeAccess,
    this.mediaOf,
    this.itemActionsOf,
    this.saveEntryOf,
    this.cardMediaOf,
    this.linkPreviewUrlOf,
    this.isFailed,
    this.isSending,
    this.isEditPending,
  });

  /// Presence + copy text source.
  final ChatDataSource dataSource;

  /// Outcome handlers for chosen rows / reactions.
  final MessageMenuActions actions;

  /// Where the copy rows write: messages and code as rich text, so a paste
  /// into the composer brings back their entities (ADR 032).
  final RichClipboard clipboard;

  /// Optional selection facade for Select / Clear / bulk membership and
  /// **selection policy** (presentation and copy format).
  final ChatSelectionController? selection;

  /// The entries' platform for the present at the given context; null for
  /// [policyOf].
  final MessageMenuPolicy Function(BuildContext context)? policy;

  /// Action ids to omit from every present (capability / chat policy).
  final Iterable<String>? excludeActionIds;

  /// Whether the message with the given id may be edited (whose it is, what
  /// it is), or null for every message.
  final bool Function(int messageId)? canEdit;

  /// The packs of a message's custom emoji, offered under the actions of a
  /// sent message that is not part of a selection; null offers none.
  final MessageEmojiPacks? emojiPacks;

  /// Who reacted, a row and its page in the menu of a message outside a
  /// selection; null offers none.
  final MessageMenuReactors? reactors;

  /// The sticker or GIF the message with the given id is, or null.
  final MessageMenuContent? Function(int messageId)? contentOf;

  /// What protection denies for the messages with the given ids, read as
  /// the menu opens and again when a row is chosen; null denies nothing.
  final ProtectionFlags Function(Iterable<int> messageIds)? protectionOf;

  /// Whether the user may write in the chat, read as the menu opens; null
  /// may.
  final WriteAccess Function()? writeAccess;

  /// The media items of the message with the given id; null offers no
  /// per-item rows.
  final List<MediaItem> Function(int messageId)? mediaOf;

  /// The per-item actions the chat allows on an item of the message with
  /// the given id (`MediaItemAction.allowedItemActions` over its
  /// protection), read as the menu opens on the item; null allows none.
  final Set<MediaItemAction> Function(int messageId, MediaItem item)?
  itemActionsOf;

  /// The save entry a menu of the message with the given id offers over its
  /// media targets, [part] the request's touched part
  /// (`ChatMediaSaves.entryFor`); null offers none. Read as the menu opens.
  final ChatSaveEntry? Function(
    int messageId,
    List<MediaItem> targets, {
    Object? part,
  })?
  saveEntryOf;

  /// The media item of the link preview card of the message with the given
  /// id, which a press on the card's media reaches; null for none.
  final MediaItem? Function(int messageId)? cardMediaOf;

  /// The address of the link preview card of the message with the given
  /// id, which Copy link on the card writes; null leaves the row inert.
  final Uri? Function(int messageId)? linkPreviewUrlOf;

  /// Whether the message with the given id is the user's own that failed
  /// to send. Null fails none.
  final bool Function(int messageId)? isFailed;

  /// Whether the message with the given id is the user's own on its way.
  /// Null sends none.
  final bool Function(int messageId)? isSending;

  /// Whether the message with the given id has an edit the server has not
  /// applied yet. Null has none.
  final bool Function(int messageId)? isEditPending;

  /// What the strip offers over the message with the given id where the
  /// policy shows the strip; no reactions leave it out. Null offers the
  /// whole set. Read as the menu opens.
  final ReactionStrip Function(int messageId)? reactionsOf;

  /// The user's own reactions of the message with the given id, marked in the
  /// strip and the picker. Null marks none.
  final Set<Reaction> Function(int messageId)? chosenOf;

  /// The full picker a strip that expands opens. Null expands none.
  final MessageMenuPicker? picker;

  /// The chat's reaction flight, which takes a chosen picture out of the
  /// strip.
  final ReactionFlight? reactionFlight;

  var _sessionOpen = false;

  /// Whether a session is currently presenting.
  bool get isPresenting => _sessionOpen;

  /// **Selection policy** used for presentation and the copy format.
  ChatSelectionPolicy get selectionPolicy =>
      selection?.selectionPolicy ?? ChatSelectionPolicy.forPlatform();

  /// The running platform's entries: the app's family, and in a browser
  /// the input the user drives it with now ([ChromeInputClass.of]), never
  /// the desktop preset.
  static MessageMenuPolicy policyOf(BuildContext context) {
    if (kIsWeb) {
      return MessageMenuPolicy.web(touch: ChromeInputClass.of(context).isTouch);
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.fuchsia => const MessageMenuPolicy.android(),
      TargetPlatform.iOS => const MessageMenuPolicy.iOS(),
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux => const MessageMenuPolicy.desktop(),
    };
  }

  /// Opens a **message menu session** for [request], with the entries the
  /// policy answers; nothing opens where the platform's gesture
  /// ([ChatMessageMenuRequest.gesture]) opens no menu
  /// ([MessageMenuPolicy.outcomeOf]) or the policy answers no entries. Does
  /// not clear membership or text selection on open. Silent when a session
  /// is already open.
  Future<void> present(
    BuildContext context,
    ChatMessageMenuRequest request,
  ) async {
    if (_sessionOpen) return;
    final menuPolicy = (policy ?? policyOf)(context);
    final query = queryOf(request);
    if (!_opens(menuPolicy, gestureOf(request), query)) return;
    _sessionOpen = true;
    try {
      await _present(context, request, menuPolicy, query);
    } finally {
      _sessionOpen = false;
    }
  }

  /// Whether [request] opens a menu on the platform at [context]: its
  /// gesture opens one there and the policy answers entries.
  bool opensOn(BuildContext context, ChatMessageMenuRequest request) => _opens(
    (policy ?? policyOf)(context),
    gestureOf(request),
    queryOf(request),
  );

  /// The policy's gesture for the viewport's [request].
  static MessageMenuGesture gestureOf(ChatMessageMenuRequest request) =>
      switch (request.gesture) {
        ChatMessageMenuGesture.primaryTap => MessageMenuGesture.tap,
        ChatMessageMenuGesture.secondaryTap =>
          MessageMenuGesture.secondaryClick,
        ChatMessageMenuGesture.longPress => MessageMenuGesture.longPress,
      };

  static bool _opens(
    MessageMenuPolicy policy,
    MessageMenuGesture gesture,
    MessageMenuQuery query,
  ) =>
      policy.outcomeOf(gesture, query) == MessageMenuGestureOutcome.menu &&
      policy.answer(query).opens;

  /// Answers a long press on [request]'s message
  /// (`ChatScrollView.onMessageLongPress`): true when the platform's long
  /// press there is the menu, which it then opens, or nothing; false when
  /// it is the viewport's selection.
  bool takesLongPress(BuildContext context, ChatMessageMenuRequest request) {
    final outcome = (policy ?? policyOf)(
      context,
    ).outcomeOf(gestureOf(request), queryOf(request));
    switch (outcome) {
      case MessageMenuGestureOutcome.selection:
        return false;
      case MessageMenuGestureOutcome.none:
        return true;
      case MessageMenuGestureOutcome.menu:
        unawaited(present(context, request));
        return true;
    }
  }

  /// Opens the menu of the item [part] names in the message [messageId]
  /// over [rect], the item's global rect: the options affordance's
  /// semantics action, which has no menu request of the viewport's. It asks
  /// the policy as the options themselves do.
  Future<void> presentItem(
    BuildContext context,
    int messageId,
    MediaHitPart part,
    Rect rect,
  ) => present(
    context,
    ChatMessageMenuRequest(
      messageId: messageId,
      slotGlobal: rect,
      tapGlobal: rect.center,
      inlineHit: ChatInlineHit.bodyPart(
        messageId: messageId,
        partId: MediaHitPart(part.itemId, part: MediaPart.options),
        role: ChatBodyPartRole.menu,
        rect: rect,
      ),
    ),
  );

  /// The question [request] asks the policy.
  MessageMenuQuery queryOf(ChatMessageMenuRequest request) {
    final id = request.messageId;
    final media = mediaOf?.call(id) ?? const <MediaItem>[];
    final idle = request.membership == ChatMessageMenuMembership.idle;
    return MessageMenuQuery(
      subject: MessageMenuSubject(
        delivery: _deliveryOf(id),
        hasText: ChatCopiedMessage.of([
          id,
        ], dataSource).any((message) => message.markdown.trim().isNotEmpty),
        hasMedia: media.isNotEmpty,
        album: media.length > 1,
        editable: canEdit?.call(id) ?? true,
        editPending: isEditPending?.call(id) ?? false,
        content: idle ? contentOf?.call(id) : null,
      ),
      point: switch (request.partId) {
        DemoErrorBadgePart() => MessageMenuPoint.statusBadge,
        MediaHitPart(part: MediaPart.options) => MessageMenuPoint.options,
        MediaHitPart() => MessageMenuPoint.media,
        _ when request.pointState == ChatMessageMenuPointState.outside =>
          MessageMenuPoint.beside,
        _ => MessageMenuPoint.bubble,
      },
      hit: switch (request.inlineHit) {
        ChatInlineHit$Link() ||
        ChatInlineHit$BodyPart(
          partId: LinkPreviewHitPart(),
        ) => MessageMenuInlineHit.link,
        ChatInlineHit$Code() => MessageMenuInlineHit.code,
        _ => MessageMenuInlineHit.none,
      },
      selection: switch (request.membership) {
        ChatMessageMenuMembership.idle => MessageMenuSelection.none,
        ChatMessageMenuMembership.uponSelected =>
          MessageMenuSelection.pressedSelected,
        ChatMessageMenuMembership.elsewhere =>
          MessageMenuSelection.pressedNotSelected,
      },
      canSelectUpTo: request.canSelectUpTo,
      textSelection: switch (request) {
        ChatMessageMenuRequest(overlapsTextSelection: true) =>
          MessageMenuTextSelection.pressedOnRange,
        ChatMessageMenuRequest(hasTextSelection: true) =>
          MessageMenuTextSelection.elsewhere,
        _ => MessageMenuTextSelection.none,
      },
      protection:
          protectionOf?.call(_targetsOf(request, _selectedOf(request))) ??
          ProtectionFlags.none,
      writeAccess: writeAccess?.call() ?? const WriteAccess.canWrite(),
      pressedPhoto: switch (MessageMenuMediaRows.itemOf(request, media)) {
        MediaItem(kind: MediaItemKind.photo) => true,
        _ => false,
      },
    );
  }

  Future<void> _present(
    BuildContext context,
    ChatMessageMenuRequest request,
    MessageMenuPolicy menuPolicy,
    MessageMenuQuery query,
  ) async {
    final answer = menuPolicy.answer(query);
    if (!answer.opens) return;

    final selectPolicy = selectionPolicy;
    final selectedSnapshot = _selectedOf(request);
    final idle = request.membership == ChatMessageMenuMembership.idle;
    final content = idle ? contentOf?.call(request.messageId) : null;
    final packs = _deliveryOf(request.messageId) == MessageMenuDelivery.sent
        ? _emojiPacksFor(request, selectPolicy)
        : const <PackId>[];
    // The media the menu reaches, where the policy puts its rows: the
    // pressed item, or beside the media what the platform's reach says (the
    // whole album, the first item or none).
    final mediaTargets = answer.entries.contains(MessageMenuEntry.media)
        ? _mediaTargetsOf(request)
        : const <MediaItem>[];
    final saveEntry = mediaTargets.isEmpty
        ? null
        : saveEntryOf?.call(
            request.messageId,
            mediaTargets,
            part: request.partId,
          );
    final mediaRows = switch (itemActionsOf) {
      final actionsOf? => MessageMenuMediaRows.rowsForTargets(
        mediaTargets,
        (item) => actionsOf(request.messageId, item),
        saveEntry: saveEntry,
      ),
      null => const <ChatMessageMenuItem>[],
    };
    // Each row's entry, for the protection check when it is chosen.
    final entryOf = <String, MessageMenuEntry>{};
    final rows = <ChatMessageMenuItem>[
      for (final entry in answer.entries)
        if (entry == MessageMenuEntry.media)
          ...mediaRows
        else if (MessageMenuCatalog.rowOf(entry, menuPolicy, content: content)
            case final row?) ...[
          row,
        ],
    ];
    for (final entry in answer.entries) {
      if (MessageMenuCatalog.idOf(entry) case final id?) entryOf[id] = entry;
    }
    final reacted = idle ? reactors?.open(request.messageId) : null;
    final presentation = AppPlatformPolicy.current().messageMenuPresentationFor(
      selectPolicy,
    );
    final stripLayout = ChatMessageMenuStripLayout.of(presentation);
    final surfaceBuilder = MessageMenuChrome.surfaceBuilderFor(presentation);
    // The Android menu holds the contains-emoji entry in its own card,
    // under a gap band, and the desktop menu under a separator; elsewhere
    // it is a card under the menu.
    final packsLook = switch (presentation) {
      _ when MessageMenuChrome.isAndroidSheet(presentation) =>
        MessageContainsEmojiLook.androidRow,
      _ when MessageMenuChrome.isDesktopPopup(presentation) =>
        MessageContainsEmojiLook.pointerRow,
      _ => MessageContainsEmojiLook.card,
    };
    final packsInCard = packsLook != MessageContainsEmojiLook.card;
    final packsSource = emojiPacks?.source;
    final strip = switch ((answer.reactions, reactionsOf)) {
      (true, final reactionsOf?) => reactionsOf(request.messageId),
      (true, null) => (
        reactions: const DemoReactionSet().order,
        expands: false,
        flatGrid: false,
      ),
      (false, _) => (
        reactions: const <Reaction>[],
        expands: false,
        flatGrid: false,
      ),
    };
    final chosen = chosenOf?.call(request.messageId) ?? const <Reaction>{};

    final items = [
      ...MessageMenuCatalog.excluding(rows, excludeActionIds),
      if (actions.onMessageLogs != null && idle)
        ChatMessageMenuItem(
          id: MessageMenuActionId.messageLogs,
          label: 'Logs of this message',
          icon: MessageMenuIcons.of(ChromeIconId.log),
        ),
      if (packsInCard && packs.isNotEmpty && packsSource != null) ...[
        ChatMessageMenuItem.custom(
          builder: (_) => switch (packsLook) {
            MessageContainsEmojiLook.pointerRow =>
              const MessageMenuPointerSeparator(),
            _ => const MessageMenuGapBand(),
          },
        ),
        ChatMessageMenuItem.entry(
          id: MessageMenuActionId.emojiPacks,
          // Wraps to the card's width; it does not widen it.
          builder: (context, onSelect) => _NoIntrinsicWidth(
            child: MessageContainsEmojiButton(
              packs: packs,
              source: packsSource,
              onTap: onSelect,
              look: packsLook,
            ),
          ),
        ),
      ],
    ];

    // Closes when the row's message leaves or moves (a provisional
    // outgoing row the tail move shifts).
    final row = dataSource.rowPresence(request.messageId);
    final surface = MessageMenuSurface();
    final surfaces = BulletinSurfaces.maybeOf(context);
    final result = await ChatMessageMenu.show(
      context: context,
      presentation: presentation,
      messageRect: request.slotGlobal,
      tapGlobal: request.tapGlobal,
      surfaceRect: request.surfaceGlobal,
      surfaceShape: request.surfaceShape,
      visibleRect: request.bandGlobal,
      items:
          reacted?.withRow(context, items, presentation: presentation) ?? items,
      reactions: strip.reactions,
      chosenReactions: chosen,
      expandBuilder: (context, slot) => MessageMenuReactionExpand(slot: slot),
      pickerBuilder: picker?.builderOf(
        request.messageId,
        strip,
        chosen: chosen,
        flight: reactionFlight,
      ),
      reactionBuilder: MessageMenuReaction.slotsOf(
        reactionFlight,
        layout: stripLayout,
      ),
      selectionPolicy: selectPolicy,
      menuBuilder: switch ((packs, emojiPacks)) {
        _ when packsInCard => null,
        ([_, ...], final emojiPacks?) => (context, slots) => _WithEmojiPacks(
          slots: slots,
          button: MessageContainsEmojiButton(
            packs: packs,
            source: emojiPacks.source,
            onTap: () => slots.onSelectItem(MessageMenuActionId.emojiPacks),
            surfaceBuilder: surfaceBuilder,
          ),
        ),
        _ => null,
      },
      // The chrome's rows, surface and appear motion, as every other menu
      // and overlay of the app moves (MessageMenuChrome).
      itemBuilder: MessageMenuChrome.itemBuilderFor(presentation),
      surfaceBuilder: surfaceBuilder,
      transitionBuilder: MessageMenuChrome.transition,
      // The menu and its picker are a surface of their own
      // (MessageMenuSurface).
      rootBuilder: surface.root,
      presence: row,
      isPresent: () => row.isPresent,
    );
    surface.leave(surfaces);
    reacted?.end();
    if (!context.mounted || result == null) return;
    await _dispatch(
      request: request,
      result: result,
      selectedSnapshot: selectedSnapshot,
      emojiPacks: packs,
      content: content,
      mediaTargets: mediaTargets,
      saveEntry: saveEntry,
      entryOf: entryOf,
      stripLayout: stripLayout,
    );
  }

  MessageMenuDelivery _deliveryOf(int id) =>
      switch ((isFailed?.call(id) ?? false, isSending?.call(id) ?? false)) {
        (true, _) => MessageMenuDelivery.failed,
        (_, true) => MessageMenuDelivery.sending,
        _ => MessageMenuDelivery.sent,
      };

  List<int> _selectedOf(ChatMessageMenuRequest request) => request.overSelection
      ? (selection?.selectedIds.toList(growable: false) ?? const <int>[])
      : const <int>[];

  List<int> _targetsOf(ChatMessageMenuRequest request, List<int> selected) =>
      request.overSelection ? selected : [request.messageId];

  Future<void> _dispatch({
    required ChatMessageMenuRequest request,
    required ChatMessageMenuResult result,
    required List<int> selectedSnapshot,
    required List<PackId> emojiPacks,
    required MessageMenuContent? content,
    required List<MediaItem> mediaTargets,
    required ChatSaveEntry? saveEntry,
    required Map<String, MessageMenuEntry> entryOf,
    required ChatMessageMenuStripLayout stripLayout,
  }) async {
    switch (result) {
      case ChatMessageMenuReactionResult(
        :final reaction,
        :final slot,
        :final picture,
        :final source,
      ):
        if (actions.onReact case final onReact?) {
          onReact(
            request.messageId,
            reaction,
            picture ?? stripLayout.pictureIn(slot),
            source,
          );
          return;
        }
        actions.onNotice?.call('Reacted $reaction');
      case ChatMessageMenuItemResult(:final itemId):
        // Protection may have changed while the menu was up.
        final targets = _targetsOf(request, selectedSnapshot);
        if ((entryOf[itemId], protectionOf?.call(targets)) case (
          final entry?,
          final flags?,
        ) when MessageMenuPolicy.deniedBy(flags, entry)) {
          if (MessageMenuCatalog.isCopyAction(itemId)) {
            selection?.refusesCopy(targets);
          } else {
            actions.onDenied?.call(itemId, request.messageId);
          }
          return;
        }
        switch (itemId) {
          case MessageMenuActionId.retry:
            actions.onRetry?.call(request.messageId);
          case MessageMenuActionId.deleteUnsent ||
              MessageMenuActionId.cancelSendingMessage:
            actions.onDeleteUnsent?.call(request.messageId);
          case MessageMenuActionId.cancelSending:
            if (_pressedItemOf(request) case final item?) {
              actions.onCancelSending?.call(request.messageId, item);
            }
          case MessageMenuActionId.cancelEditing:
            actions.onCancelEditing?.call(request.messageId);
          case MessageMenuActionId.forwardItem:
            if (_pressedItemOf(request) case final item?) {
              if (actions.onForwardItem case final onForwardItem?) {
                onForwardItem(request.messageId, item);
                return;
              }
              actions.onNotice?.call(MessageMenuActionId.forwardItem);
            }
          case MessageMenuActionId.deleteItem:
            if (_pressedItemOf(request) case final item?) {
              actions.onDeleteItem?.call(request.messageId, item);
            }
          case MessageMenuActionId.copySelected:
            final text = request.selectedTextSnapshot;
            if (text == null || text.isEmpty) return;
            // The live selection with its spans; its plain snapshot when the
            // selection has gone since the menu opened.
            await clipboard.write(switch (selection?.textSelectionContent()) {
              final content? => ChatCopy.selection(content),
              null => model.RichText.plain(text),
            });
            ChatCopyFeedback.endSelection(selection);
            actions.onCopySelected?.call(text);
          case MessageMenuActionId.copyLink:
            final url = switch (request.inlineHit) {
              ChatInlineHit$Link(:final url) => url,
              ChatInlineHit$BodyPart(partId: LinkPreviewHitPart()) =>
                linkPreviewUrlOf?.call(request.messageId)?.toString(),
              _ => null,
            };
            if (url == null) return;
            await clipboard.write(model.RichText.plain(url));
            actions.onCopyLink?.call(url);
          case MessageMenuActionId.copyCode:
            final hit = request.inlineHit;
            if (hit is! ChatInlineHit$Code) return;
            await clipboard.write(ChatCopy.code(hit.code));
            actions.onCopyCode?.call(hit.code);
          case MessageMenuActionId.copy:
            final copied = ChatMessagesCopyFormat.forPolicy(
              selectionPolicy,
            ).compose(ChatCopiedMessage.of(targets, dataSource));
            if (copied.isEmpty) return;
            await clipboard.write(copied);
            if (request.overSelection) ChatCopyFeedback.endSelection(selection);
            actions.onCopy?.call(copied.plain);
          case MessageMenuActionId.delete:
            if (request.overSelection) {
              if (actions.onDeleteSelected case final deleteSelected?) {
                deleteSelected(selectedSnapshot);
              } else {
                selectedSnapshot.forEach(actions.onDelete);
              }
              selection?.clear();
              return;
            }
            actions.onDelete(request.messageId);
          case MessageMenuActionId.edit:
            actions.onEdit(request.messageId);
          case MessageMenuActionId.select:
            selection?.startSelection(request.messageId);
          case MessageMenuActionId.selectUpTo:
            final chain = request.selectUpToIds;
            if (chain == null || chain.isEmpty || selection == null) return;
            selection!.replaceSelectedIds({
              ...selection!.selectedIds,
              ...chain,
            });
          case MessageMenuActionId.emojiPacks:
            actions.onEmojiPacks?.call(emojiPacks);
          case MessageMenuActionId.viewPack:
            if (content case MessageMenuContent$Sticker(:final pack?)) {
              actions.onViewPack?.call(pack);
            }
          case MessageMenuActionId.addFavourite:
            if (content case MessageMenuContent$Sticker(:final key)) {
              actions.onLibraryEdit?.call(LibraryEdit.favouriteSticker(key));
            }
          case MessageMenuActionId.removeFavourite:
            if (content case MessageMenuContent$Sticker(:final key)) {
              actions.onLibraryEdit?.call(LibraryEdit.unfavouriteSticker(key));
            }
          case MessageMenuActionId.saveGif:
            if (content case MessageMenuContent$Gif(:final key)) {
              actions.onLibraryEdit?.call(LibraryEdit.saveGif(key));
            }
          case MessageMenuActionId.clearSelection:
            selection?.clear();
          case MessageMenuActionId.messageLogs:
            actions.onMessageLogs?.call(request.messageId);
          case MessageMenuMediaRows.saveId:
            if (saveEntry != null) {
              actions.onMediaSave?.call(
                request.messageId,
                mediaTargets,
                saveEntry,
              );
            }
          case MessageMenuActionId.reply:
            if (actions.onReply case final onReply?) {
              onReply(request.messageId);
              return;
            }
            actions.onNotice?.call(MessageMenuActionId.reply);
          case MessageMenuActionId.pin:
            if (actions.onPin case final onPin?) {
              onPin(request.messageId);
              return;
            }
            actions.onNotice?.call(MessageMenuActionId.pin);
          case MessageMenuActionId.forward:
            if (actions.onForward case final onForward?) {
              onForward(request.messageId, selectedSnapshot);
              return;
            }
            actions.onNotice?.call(
              request.overSelection
                  ? 'forward ${selectedSnapshot.length}'
                  : MessageMenuActionId.forward,
            );
          default:
            if (MessageMenuMediaRows.actionOf(itemId) case final action?) {
              for (final item in mediaTargets) {
                // Protection may have changed while the menu was up.
                if (itemActionsOf
                        ?.call(request.messageId, item)
                        .contains(action) ??
                    false) {
                  actions.onMediaAction?.call(request.messageId, item, action);
                }
              }
            }
        }
    }
  }

  // The item the press was on (its options or its media), or null.
  MediaItem? _pressedItemOf(ChatMessageMenuRequest request) =>
      switch (mediaOf) {
        final of? => MessageMenuMediaRows.itemOf(
          request,
          of(request.messageId),
        ),
        null => null,
      };

  List<MediaItem> _mediaTargetsOf(ChatMessageMenuRequest request) =>
      switch (mediaOf) {
        final of? => MessageMenuMediaRows.targetsOf(
          request,
          of(request.messageId),
          reach: AppPlatformPolicy.current().mediaMenuReach,
          card: cardMediaOf?.call(request.messageId),
        ),
        null => const [],
      };

  // Offered on the message alone: the button is built only for the menu of
  // one message, not over a selection, and not beside the
  // bubble on desktop, where the menu is Select alone.
  List<PackId> _emojiPacksFor(
    ChatMessageMenuRequest request,
    ChatSelectionPolicy policy,
  ) {
    final emojiPacks = this.emojiPacks;
    if (emojiPacks == null ||
        request.membership != ChatMessageMenuMembership.idle) {
      return const [];
    }
    return switch ((request.pointState, policy)) {
      (ChatMessageMenuPointState.outside, ChatSelectionPolicy$Desktop()) =>
        const [],
      _ => emojiPacks.of(request.messageId),
    };
  }
}

/// The default menu column with the contains-emoji entry under the action
/// card, 8 px apart.
///
/// As wide as the column: the entry wraps its text to the card's width and
/// does not widen the menu.
class _WithEmojiPacks extends StatelessWidget {
  const _WithEmojiPacks({required this.slots, required this.button});

  final ChatMessageMenuSlots slots;
  final Widget button;

  @override
  Widget build(BuildContext context) => IntrinsicWidth(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChatMessageMenuColumn(slots: slots),
        const SizedBox(height: 8),
        _NoIntrinsicWidth(
          child: Padding(padding: slots.stripLayout.cardInsets, child: button),
        ),
      ],
    ),
  );
}

/// Reports no intrinsic width, so [child] takes the width the others set.
class _NoIntrinsicWidth extends SingleChildRenderObjectWidget {
  const _NoIntrinsicWidth({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderNoIntrinsicWidth();
}

class _RenderNoIntrinsicWidth extends RenderProxyBox {
  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;
}
