import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_messages_copy_format.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_media_saves.dart'
    show ChatSaveSource;
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/data/message_menu_lookup.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_emoji_packs.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_action_id.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_media.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_offer.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_reactions.dart';
import 'package:chat_ui/chat_ui.dart'
    show
        MessageMenuContent$Gif,
        MessageMenuContent$Sticker,
        MessageMenuEntry,
        MessageMenuGesture,
        MessageMenuGestureOutcome,
        MessageMenuInlineHit,
        MessageMenuPoint,
        MessageMenuLife,
        MessageMenuPolicy,
        MessageMenuQuery,
        MessageMenuSelection,
        MessageMenuSubject,
        MessageMenuTextSelection;
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeInputClass;
import 'package:content_model/content_model.dart'
    show LibraryEdit, MediaItem, MediaItemKind;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:message_media/message_media.dart'
    show LinkPreviewHitPart, MediaHitPart, MediaItemAction, MediaPart;

/// The **message menu** of an open chat.
///
/// Created once with the chat's messages, its selection and its
/// [ChatActions]. Every trigger asks it, and it asks the one
/// [MessageMenuPolicy], so no menu is assembled anywhere else:
///
/// * [offerOf] reads what the policy needs of a request ([queryOf]) and
///   answers what the menu offers, each entry with what it acts on;
/// * [present] shows the offer ([ChatSurfaces.openMessageMenu]) and runs the
///   choice;
/// * [run] runs a chosen row's command, which checks the rights again (they
///   may have changed while the menu was up), and tells [onOutcome] what it
///   came to.
///
/// A host with a menu of its own takes [offerOf] and [run] and draws the
/// rest.
final class MessageMenuSession {
  /// The menu of the messages of [dataSource], running [actions].
  ///
  /// [policy] picks the entries' platform for a present; null picks the
  /// running one ([policyOf]).
  ///
  /// [excludeActionIds] drops rows by id after the policy answered (e.g.
  /// omit Reply / Forward where the chat cannot support them).
  MessageMenuSession({
    required this.dataSource,
    required this.actions,
    required this.onOutcome,
    required this.surfaces,
    this.selection,
    this.policy,
    this.reactions,
    this.excludeActionIds,
    this.emojiPacks,
    MessageMenuLookup? lookup,
    this.onLogs,
    this.isGone,
    this.isGroup = false,
  }) : lookup = lookup ?? MessageMenuLookup(dataSource);

  /// The messages the menu opens on.
  final ChatDataSource dataSource;

  /// The chat's commands the rows run, and what the user may do now.
  final ChatActions actions;

  /// Hears what each chosen row came to.
  final ValueChanged<ChatActionOutcome> onOutcome;

  /// Where the menu is shown.
  final ChatSurfaces surfaces;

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

  /// The chat's reactions: the strip and its picker, and who reacted. Null
  /// offers none.
  final MessageMenuReactions? reactions;

  /// Opens the Logs screen on the events of the message with the given id
  /// ([MessageMenuEntry.logs]). The entry is in the menu of one message
  /// while this is set; the host sets it in debug builds only.
  final ValueChanged<int>? onLogs;

  /// Whether what the message with the given id had went once it was opened;
  /// null where nothing goes.
  final bool Function(int messageId)? isGone;

  /// Whether the chat is a group or a channel.
  final bool isGroup;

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
    final offer = offerOf(request, (policy ?? policyOf)(context));
    if (offer == null) return;
    _sessionOpen = true;
    try {
      final result = await surfaces.openMessageMenu(
        context,
        offer,
        selectionPolicy: selectionPolicy,
        // Closes when the row's message leaves or moves (a provisional
        // outgoing row the tail move shifts).
        row: dataSource.rowPresence(request.messageId),
        packs: emojiPacks?.source,
        reactions: reactions,
      );
      if (!context.mounted || result == null) return;
      await run(offer, result);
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
        delivery: actions.delivery.menuDeliveryOf(id),
        hasText:
            actions.hasOpenWords(id) ||
            ChatCopiedMessage.of([
              id,
            ], dataSource).any((message) => message.markdown.trim().isNotEmpty),
        hasMedia: media.isNotEmpty,
        album: media.length > 1,
        editable: actions.canEdit(id),
        editPending: actions.delivery.isEditPending(id),
        hasEmojiPacks: idle && (emojiPacks?.of(id).isNotEmpty ?? false),
        content: idle ? lookup.contentOf(id) : null,
        canSaveTone: idle && actions.canSaveTone(id),
        life: switch (dataSource.getMessage(id)) {
          _ when isGone?.call(id) ?? false => MessageMenuLife.gone,
          final message? when message.selfDestructs => MessageMenuLife.goes,
          _ => MessageMenuLife.stays,
        },
      ),
      point: switch (request.partId) {
        final part when MessageDelivery.isFailedBadge(part) =>
          MessageMenuPoint.statusBadge,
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
      protection: actions.protectionOf(_targetsOf(request)),
      writeAccess: actions.writeAccess,
      pressedPhoto: switch (MessageMenuMediaRows.itemOf(request, media)) {
        MediaItem(kind: MediaItemKind.photo) => true,
        _ => false,
      },
      selectsByPointer: selectionPolicy is ChatSelectionPolicy$Desktop,
      hasLogs: onLogs != null,
      isGroup: isGroup,
    );
  }

  /// What the menu of [request] offers under [policy]; null when it opens
  /// none: the gesture opens none there, or there is nothing to offer.
  MessageMenuOffer? offerOf(
    ChatMessageMenuRequest request,
    MessageMenuPolicy policy,
  ) {
    final query = queryOf(request);
    if (!_opens(policy, gestureOf(request), query)) return null;
    final answer = policy.answer(query);
    final id = request.messageId;
    final mediaTargets = answer.entries.contains(MessageMenuEntry.media)
        ? _mediaTargetsOf(request)
        : const <MediaItem>[];
    return MessageMenuOffer(
      request: request,
      policy: policy,
      entries: answer.entries,
      strip: switch ((answer.reactions, reactions)) {
        (true, final reactions?) => reactions.stripAt(id),
        _ => MessageMenuReactions.none,
      },
      chosen: reactions?.chosenAt(id) ?? const {},
      reactors: request.membership == ChatMessageMenuMembership.idle
          ? reactions?.reactorsAt(id)
          : null,
      targets: _targetsOf(request),
      content: query.subject.content,
      emojiPacks: answer.entries.contains(MessageMenuEntry.emojiPacks)
          ? (emojiPacks?.of(id) ?? const [])
          : const [],
      mediaTargets: mediaTargets,
      itemActions: switch (mediaTargets) {
        [final item] => _itemActionsOf(id, item),
        _ => const {},
      },
      saveEntry: mediaTargets.isEmpty
          ? null
          : actions.saveEntryOf(id, mediaTargets, part: request.partId),
      excluded: {...?excludeActionIds},
    );
  }

  // The per-item rows offered on [item]: what protection allows, and on a
  // file only the rows of the platform's table that have a file to act on.
  Set<MediaItemAction> _itemActionsOf(int messageId, MediaItem item) =>
      MessageMenuMediaRows.offeredOf(
        item,
        actions.itemActionsOf(messageId, item),
        fileRows: AppPlatformPolicy.current().fileRowActions,
        canShare: actions.canShareFiles,
        canReveal: actions.canReveal(item),
      );

  // The messages an entry of the whole menu acts on.
  List<int> _targetsOf(ChatMessageMenuRequest request) => request.overSelection
      ? (selection?.selectedIds.toList(growable: false) ?? const <int>[])
      : [request.messageId];

  /// Runs what the user chose of [offer], and tells [onOutcome] what it came
  /// to.
  Future<void> run(MessageMenuOffer offer, ChatMessageMenuResult result) async {
    final MessageMenuOffer(
      :request,
      :targets,
      :content,
      :mediaTargets,
      :saveEntry,
    ) = offer;
    final messageId = request.messageId;
    switch (result) {
      case ChatMessageMenuReactionResult(
        :final reaction,
        :final slot,
        :final picture,
        :final source,
      ):
        onOutcome(
          actions.react(
            messageId,
            reaction,
            origin: picture ?? slot,
            source: source,
          ),
        );
      case ChatMessageMenuItemResult(:final itemId):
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
            (item) => actions.forward([messageId]),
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
          MessageMenuActionId.edit => actions.beginEdit(
            messageId,
            item: MessageMenuMediaRows.itemOf(
              request,
              lookup.mediaOf(messageId),
            ),
          ),
          MessageMenuActionId.emojiPacks => actions.library.openEmojiPacks(
            offer.emojiPacks,
          ),
          MessageMenuActionId.viewPack => await actions.library.openPack(
            switch (content) {
              MessageMenuContent$Sticker(:final pack) => pack,
              _ => null,
            },
          ),
          MessageMenuActionId.addFavourite => switch (content) {
            MessageMenuContent$Sticker(:final key) => actions.library.edit(
              LibraryEdit.favouriteSticker(key),
            ),
            _ => null,
          },
          MessageMenuActionId.removeFavourite => switch (content) {
            MessageMenuContent$Sticker(:final key) => actions.library.edit(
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
          MessageMenuActionId.saveTone => await actions.saveTone(messageId),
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
}
