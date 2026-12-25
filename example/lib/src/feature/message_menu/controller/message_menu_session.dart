import 'dart:async';

import 'package:bulletins/bulletins.dart' show BulletinSurfaces;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_messages_copy_format.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_media_saves.dart'
    show ChatSaveSource;
import 'package:chat_scroll_view_example/src/feature/media_save/model/chat_save_entries.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart'
    show FailedBadgePart;
import 'package:chat_scroll_view_example/src/feature/message_menu/data/message_menu_lookup.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_icons.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_label.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_emoji_packs.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_media.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeIconId, ChromeInputClass;
import 'package:content_model/content_model.dart'
    show LibraryEdit, MediaItem, MediaItemKind, PackId;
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
  /// [MessageMenu.onLogs]).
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
  /// (`ChatActions.forwardItem`).
  static const forwardItem = 'forward_item';

  /// Delete the one item of an album the press was on
  /// (`ChatActions.deleteItem`).
  static const deleteItem = 'delete_item';
}

/// The rows of the message menu's entries: each [MessageMenuEntry] as the
/// platform labels it. Which entries a menu has, and in which order, is
/// [MessageMenuPolicy]'s.
abstract final class MessageMenuCatalog {
  /// Default reaction glyphs for the reaction row.
  static const List<String> mobileReactions = <String>[
    '👍',
    '❤️',
    '🔥',
    '🥰',
    '👏',
    '😁',
    '🤔',
    '🎉',
  ];

  /// The id of [entry]; null for [MessageMenuEntry.media], which the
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
    MessageMenuEntry.logs => MessageMenuActionId.messageLogs,
    MessageMenuEntry.emojiPacks => MessageMenuActionId.emojiPacks,
  };

  /// The row of [entry] under [policy] in [l10n]'s language, [content] the
  /// message's sticker (whose pack row reads by whether it is installed);
  /// null for [MessageMenuEntry.media] and [MessageMenuEntry.emojiPacks], which
  /// are drawn on their own.
  static ChatMessageMenuItem? rowOf(
    MessageMenuEntry entry,
    MessageMenuPolicy policy, {
    required AppLocalizations l10n,
    MessageMenuContent? content,
  }) {
    final id = idOf(entry);
    if (id == null || entry == MessageMenuEntry.emojiPacks) return null;
    final (label, icon) = _lookOf(entry, policy, content);
    return ChatMessageMenuItem(id: id, label: label.text(l10n), icon: icon);
  }

  static (MessageMenuLabel, IconData) _lookOf(
    MessageMenuEntry entry,
    MessageMenuPolicy policy,
    MessageMenuContent? content,
  ) => switch (entry) {
    MessageMenuEntry.retry => (
      MessageMenuLabel.retry,
      MessageMenuIcons.of(ChromeIconId.retry),
    ),
    MessageMenuEntry.reply => (
      MessageMenuLabel.reply,
      MessageMenuIcons.of(ChromeIconId.reply),
    ),
    MessageMenuEntry.copy => (
      MessageMenuLabel.copy,
      MessageMenuIcons.of(ChromeIconId.copy),
    ),
    MessageMenuEntry.copySelectedMessages => (
      MessageMenuLabel.copySelectedMessages,
      MessageMenuIcons.of(ChromeIconId.copy),
    ),
    MessageMenuEntry.copySelectedText => (
      MessageMenuLabel.copySelectedText,
      MessageMenuIcons.of(ChromeIconId.copy),
    ),
    MessageMenuEntry.copyLink => (
      MessageMenuLabel.copyLink,
      MessageMenuIcons.of(ChromeIconId.link),
    ),
    MessageMenuEntry.copyCode => (
      MessageMenuLabel.copyCode,
      MessageMenuIcons.of(ChromeIconId.code),
    ),
    MessageMenuEntry.addFavourite => (
      MessageMenuLabel.addFavourite,
      MessageMenuIcons.of(ChromeIconId.favourite),
    ),
    MessageMenuEntry.removeFavourite => (
      switch (policy) {
        MessageMenuPolicy$Android() ||
        MessageMenuPolicy$Web() => MessageMenuLabel.deleteFavourite,
        MessageMenuPolicy$IOS() ||
        MessageMenuPolicy$Desktop() => MessageMenuLabel.removeFavourite,
      },
      MessageMenuIcons.of(ChromeIconId.unfavourite),
    ),
    MessageMenuEntry.viewPack => (
      switch ((policy, content)) {
        (MessageMenuPolicy$Android(), _) => MessageMenuLabel.addToStickers,
        (
          MessageMenuPolicy$Desktop(),
          MessageMenuContent$Sticker(packInstalled: false),
        ) =>
          MessageMenuLabel.addStickers,
        (MessageMenuPolicy$Desktop(), _) => MessageMenuLabel.viewStickerSet,
        (MessageMenuPolicy$IOS() || MessageMenuPolicy$Web(), _) =>
          MessageMenuLabel.viewPack,
      },
      MessageMenuIcons.of(ChromeIconId.stickers),
    ),
    MessageMenuEntry.saveGif => (
      switch (policy) {
        MessageMenuPolicy$Android() ||
        MessageMenuPolicy$Web() => MessageMenuLabel.saveToGifs,
        MessageMenuPolicy$IOS() ||
        MessageMenuPolicy$Desktop() => MessageMenuLabel.saveGif,
      },
      MessageMenuIcons.of(ChromeIconId.gif),
    ),
    MessageMenuEntry.media ||
    MessageMenuEntry.emojiPacks => throw StateError('$entry has no plain row'),
    MessageMenuEntry.edit => (
      MessageMenuLabel.edit,
      MessageMenuIcons.of(ChromeIconId.edit),
    ),
    MessageMenuEntry.pin => (
      MessageMenuLabel.pin,
      MessageMenuIcons.of(ChromeIconId.pin),
    ),
    MessageMenuEntry.forward || MessageMenuEntry.forwardItem => (
      MessageMenuLabel.forward,
      MessageMenuIcons.of(ChromeIconId.forward),
    ),
    MessageMenuEntry.forwardSelected => (
      MessageMenuLabel.forwardSelected,
      MessageMenuIcons.of(ChromeIconId.forward),
    ),
    MessageMenuEntry.cancelSending || MessageMenuEntry.cancelSendingItem => (
      switch (policy) {
        MessageMenuPolicy$Android() ||
        MessageMenuPolicy$Web() => MessageMenuLabel.cancelSending,
        MessageMenuPolicy$IOS() => MessageMenuLabel.cancelSendingTitled,
        MessageMenuPolicy$Desktop() => MessageMenuLabel.cancelUpload,
      },
      MessageMenuIcons.of(ChromeIconId.delete),
    ),
    // Android names the cancel of an edit as the cancel of a send.
    MessageMenuEntry.cancelEditing => (
      switch (policy) {
        MessageMenuPolicy$Android() => MessageMenuLabel.cancelSending,
        MessageMenuPolicy$IOS() => MessageMenuLabel.cancelEditingTitled,
        MessageMenuPolicy$Desktop() ||
        MessageMenuPolicy$Web() => MessageMenuLabel.cancelEditing,
      },
      MessageMenuIcons.of(ChromeIconId.close),
    ),
    MessageMenuEntry.deleteUnsent ||
    MessageMenuEntry.delete ||
    MessageMenuEntry.deleteItem => (
      MessageMenuLabel.delete,
      MessageMenuIcons.of(ChromeIconId.delete),
    ),
    MessageMenuEntry.deleteSelected => (
      MessageMenuLabel.deleteSelected,
      MessageMenuIcons.of(ChromeIconId.delete),
    ),
    MessageMenuEntry.select => (
      MessageMenuLabel.selectMessage,
      MessageMenuIcons.of(ChromeIconId.select),
    ),
    MessageMenuEntry.selectUpTo => (
      MessageMenuLabel.selectUpTo,
      MessageMenuIcons.of(ChromeIconId.selectUpTo),
    ),
    MessageMenuEntry.clearSelection => (
      MessageMenuLabel.clearSelection,
      MessageMenuIcons.of(ChromeIconId.deselect),
    ),
    MessageMenuEntry.logs => (
      MessageMenuLabel.messageLogs,
      MessageMenuIcons.of(ChromeIconId.log),
    ),
  };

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

/// Host-owned **message menu** session.
///
/// Wire once with data source, selection, and the chat's [ChatActions], whose
/// outcomes go to [onOutcome]: a chosen row runs its command, which checks the
/// rights again (they may have changed while the menu was up). Present
/// each [ChatMessageMenuRequest] via [present] (and an item's options from
/// their semantics action via [presentItem]): every trigger asks the one
/// [MessageMenuPolicy] for its entries and the reaction row, so no menu is
/// assembled anywhere else. Chrome stays on package [ChatMessageMenu.show].
final class MessageMenu {
  /// Creates a host message menu bound to [dataSource] and [actions].
  ///
  /// [policy] picks the entries' platform for a present; null picks the
  /// running one ([policyOf]). [reactions] `null` shows
  /// [MessageMenuCatalog.mobileReactions] where the policy shows the row; an
  /// empty list omits it; a non-empty list replaces the glyphs.
  ///
  /// [excludeActionIds] drops rows by id after the policy answered (e.g.
  /// omit Reply / Forward where the chat cannot support them).
  MessageMenu({
    required this.dataSource,
    required this.actions,
    required this.onOutcome,
    this.selection,
    this.policy,
    List<String>? reactions,
    this.excludeActionIds,
    this.emojiPacks,
    MessageMenuLookup? lookup,
    this.onLogs,
  }) : lookup = lookup ?? MessageMenuLookup(dataSource),
       _reactionsOverride = reactions;

  /// The messages the menu opens on.
  final ChatDataSource dataSource;

  /// The chat's commands the rows run, and what the user may do now.
  final ChatActions actions;

  /// Hears what each chosen row came to.
  final ValueChanged<ChatActionOutcome> onOutcome;

  /// What the menu reads of a message.
  final MessageMenuLookup lookup;

  /// Optional selection facade for Select / Clear / bulk membership and
  /// **selection policy** (the presentation's platform family).
  final ChatSelectionController? selection;

  /// The entries' platform for the present at the given context; null for
  /// [policyOf].
  final MessageMenuPolicy Function(BuildContext context)? policy;

  /// Action ids to omit from every present (capability / chat policy).
  final Iterable<String>? excludeActionIds;

  /// The packs of a message's custom emoji, offered under the actions of a
  /// sent message that is not part of a selection; null offers none.
  final MessageEmojiPacks? emojiPacks;

  /// Opens the Logs screen on the events of the message with the given id
  /// ([MessageMenuActionId.messageLogs]). The row is in the menu of one
  /// message while this is set; the host sets it in debug builds only.
  final ValueChanged<int>? onLogs;

  final List<String>? _reactionsOverride;

  var _sessionOpen = false;

  /// Whether a session is currently presenting.
  bool get isPresenting => _sessionOpen;

  /// **Selection policy** used for presentation.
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
    final media = lookup.mediaOf(id);
    final idle = request.membership == ChatMessageMenuMembership.idle;
    return MessageMenuQuery(
      subject: MessageMenuSubject(
        delivery: _deliveryOf(id),
        hasText: ChatCopiedMessage.of([
          id,
        ], dataSource).any((message) => message.markdown.trim().isNotEmpty),
        hasMedia: media.isNotEmpty,
        album: media.length > 1,
        editable: actions.canEdit(id),
        editPending: actions.delivery.isEditPending(id),
        content: idle ? lookup.contentOf(id) : null,
      ),
      point: switch (request.partId) {
        FailedBadgePart() => MessageMenuPoint.statusBadge,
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
      protection: actions.protectionOf(
        _targetsOf(request, _selectedOf(request)),
      ),
      writeAccess: actions.writeAccess,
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

    final l10n = context.l10n;
    final selectPolicy = selectionPolicy;
    final selectedSnapshot = _selectedOf(request);
    final idle = request.membership == ChatMessageMenuMembership.idle;
    final content = idle ? lookup.contentOf(request.messageId) : null;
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
        : actions.saveEntryOf(
            request.messageId,
            mediaTargets,
            part: request.partId,
          );
    final mediaRows = MessageMenuMediaRows.rowsForTargets(
      mediaTargets,
      (item) => _itemRowsOf(request.messageId, item),
      l10n: l10n,
      saveEntry: saveEntry,
    );
    final rows = <ChatMessageMenuItem>[
      for (final entry in answer.entries)
        if (entry == MessageMenuEntry.media)
          ...mediaRows
        else if (MessageMenuCatalog.rowOf(
              entry,
              menuPolicy,
              l10n: l10n,
              content: content,
            )
            case final row?) ...[
          row,
        ],
    ];
    final presentation = AppPlatformPolicy.current().messageMenuPresentationFor(
      selectPolicy,
    );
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
    final reactions = answer.reactions
        ? (_reactionsOverride ?? MessageMenuCatalog.mobileReactions)
        : const <String>[];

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
      items: [
        ...MessageMenuCatalog.excluding(rows, excludeActionIds),
        if (onLogs != null && idle)
          ChatMessageMenuItem(
            id: MessageMenuActionId.messageLogs,
            label: MessageMenuLabel.messageLogs.text(l10n),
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
      ],
      reactions: reactions,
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
      // The menu is a surface of its own (MessageMenuSurface).
      transitionBuilder: surface.transition,
      presence: row,
      isPresent: () => row.isPresent,
    );
    surface.leave(surfaces);
    if (!context.mounted || result == null) return;
    await _dispatch(
      request: request,
      result: result,
      selectedSnapshot: selectedSnapshot,
      emojiPacks: packs,
      content: content,
      mediaTargets: mediaTargets,
      saveEntry: saveEntry,
    );
  }

  // The per-item rows offered on [item]: what protection allows, and on a
  // file only the rows of the platform's table that have a file to act on.
  Set<MediaItemAction> _itemRowsOf(int messageId, MediaItem item) =>
      MessageMenuMediaRows.offeredOf(
        item,
        actions.itemActionsOf(messageId, item),
        fileRows: AppPlatformPolicy.current().fileRowActions,
        canShare: actions.canShareFiles,
        canReveal: actions.canReveal(item),
      );

  MessageMenuDelivery _deliveryOf(int id) => switch (actions.delivery) {
    final delivery when delivery.isFailed(id) => MessageMenuDelivery.failed,
    final delivery when delivery.isSending(id) => MessageMenuDelivery.sending,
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
  }) async {
    final messageId = request.messageId;
    switch (result) {
      case ChatMessageMenuReactionResult(:final reaction):
        onOutcome(actions.react(messageId, reaction));
      case ChatMessageMenuItemResult(:final itemId):
        final targets = _targetsOf(request, selectedSnapshot);
        final outcome = switch (itemId) {
          MessageMenuActionId.retry => actions.retry(messageId),
          MessageMenuActionId.deleteUnsent ||
          MessageMenuActionId.cancelSendingMessage => actions.deleteUnsent(
            messageId,
          ),
          MessageMenuActionId.cancelSending => _onPressedItem(
            request,
            (item) => actions.cancelSending(messageId, item),
          ),
          MessageMenuActionId.cancelEditing => actions.cancelEditing(messageId),
          MessageMenuActionId.forwardItem => _onPressedItem(
            request,
            (item) => actions.forwardItem(messageId, item),
          ),
          MessageMenuActionId.deleteItem => _onPressedItem(
            request,
            (item) => actions.deleteItem(messageId, item),
          ),
          MessageMenuActionId.copySelected => await actions.copyTextSelection(
            messageId,
            request.selectedTextSnapshot ?? '',
          ),
          MessageMenuActionId.copyLink => switch (request.inlineHit) {
            ChatInlineHit$Link(:final url) => await actions.copyLink(url),
            ChatInlineHit$BodyPart(partId: LinkPreviewHitPart()) =>
              switch (lookup.linkPreviewUrlOf(messageId)) {
                final url? => await actions.copyLink('$url'),
                null => null,
              },
            _ => null,
          },
          MessageMenuActionId.copyCode => switch (request.inlineHit) {
            ChatInlineHit$Code(:final code) => await actions.copyCode(
              messageId,
              code,
            ),
            _ => null,
          },
          MessageMenuActionId.copy => await actions.copyMessages(
            targets,
            endsSelection: request.overSelection,
          ),
          MessageMenuActionId.delete => actions.delete(targets),
          MessageMenuActionId.edit => actions.beginEdit(messageId),
          MessageMenuActionId.emojiPacks => actions.openEmojiPacks(emojiPacks),
          MessageMenuActionId.viewPack => await actions.openPack(
            switch (content) {
              MessageMenuContent$Sticker(:final pack) => pack,
              _ => null,
            },
          ),
          MessageMenuActionId.addFavourite => switch (content) {
            MessageMenuContent$Sticker(:final key) => actions.editLibrary(
              LibraryEdit.favouriteSticker(key),
            ),
            _ => null,
          },
          MessageMenuActionId.removeFavourite => switch (content) {
            MessageMenuContent$Sticker(:final key) => actions.editLibrary(
              LibraryEdit.unfavouriteSticker(key),
            ),
            _ => null,
          },
          MessageMenuActionId.saveGif => switch (content) {
            MessageMenuContent$Gif(:final key) => actions.saveGif(
              messageId,
              key,
            ),
            _ => null,
          },
          MessageMenuMediaRows.saveId => switch (saveEntry) {
            final entry? => actions.save(
              messageId,
              mediaTargets,
              entry,
              source: mediaTargets.length > 1
                  ? ChatSaveSource.album
                  : ChatSaveSource.menu,
            ),
            null => null,
          },
          MessageMenuActionId.reply => actions.reply(messageId),
          MessageMenuActionId.pin => actions.pin(messageId),
          MessageMenuActionId.forward => actions.forward(targets),
          _ => null,
        };
        if (outcome != null) return onOutcome(outcome);
        _applyHere(request, itemId, mediaTargets);
    }
  }

  // The rows that are the menu's own: the selection's, the Logs, and the
  // per-item actions, one outcome per item they reach.
  void _applyHere(
    ChatMessageMenuRequest request,
    String itemId,
    List<MediaItem> mediaTargets,
  ) {
    final messageId = request.messageId;
    switch (itemId) {
      case MessageMenuActionId.select:
        selection?.startSelection(messageId);
      case MessageMenuActionId.selectUpTo:
        if ((selection, request.selectUpToIds) case (
          final selection?,
          final chain? && [_, ...],
        )) {
          selection.replaceSelectedIds({...selection.selectedIds, ...chain});
        }
      case MessageMenuActionId.clearSelection:
        selection?.clear();
      case MessageMenuActionId.messageLogs:
        onLogs?.call(messageId);
      default:
        if (MessageMenuMediaRows.actionOf(itemId) case final action?) {
          for (final item in mediaTargets) {
            final outcome = actions.actOn(messageId, item, action);
            onOutcome(outcome);
            // Told once for the whole album.
            if (outcome case ChatActionOutcome$Denied()) return;
          }
        }
    }
  }

  // Runs [command] on the item the press was on; null when it was on none.
  ChatActionOutcome? _onPressedItem(
    ChatMessageMenuRequest request,
    ChatActionOutcome Function(MediaItem item) command,
  ) => switch (_pressedItemOf(request)) {
    final item? => command(item),
    null => null,
  };

  // The item the press was on (its options or its media), or null.
  MediaItem? _pressedItemOf(ChatMessageMenuRequest request) =>
      MessageMenuMediaRows.itemOf(request, lookup.mediaOf(request.messageId));

  List<MediaItem> _mediaTargetsOf(ChatMessageMenuRequest request) =>
      MessageMenuMediaRows.targetsOf(
        request,
        lookup.mediaOf(request.messageId),
        reach: AppPlatformPolicy.current().mediaMenuReach,
        card: lookup.cardMediaOf(request.messageId),
      );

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
          child: Padding(
            padding: const EdgeInsets.only(
              left: ChatMessageMenuReactions.startOverhang,
              right: ChatMessageMenuReactions.endOverhang,
            ),
            child: button,
          ),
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
