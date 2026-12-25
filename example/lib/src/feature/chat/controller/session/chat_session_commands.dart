import 'dart:async';

import 'package:chat_capabilities/chat_capabilities.dart' show CapabilityAction;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/not_built.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/util/chat_copy_feedback.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_bodies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_composer.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_files.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_media.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_messages.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_rights.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_messages_copy_format.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_selection_actions.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/model/journal_view.dart'
    show JournalFilter;
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_media_saves.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_editability.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/controller/message_menu_session.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_policy.dart'
    show MessageMenuContent, MessageMenuDelivery;
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_emoji_packs.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_media.dart'
    show MessageMenuMediaRows;
import 'package:chat_scroll_view_example/src/feature/packs/data/chat_pack_targets.dart';
import 'package:content_model/content_model.dart'
    show
        ChatCorrelation,
        ChatDiagnostics,
        ChatEventCategory,
        ChatEventLevel,
        ContentDescriptor,
        ContentKey,
        LinkPreviewMediaSlot,
        LinkPreviewWire,
        MediaItem,
        MediaItemId,
        MediaItemKind,
        PackId,
        PackInstallState,
        SemanticKind;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart' show BuildContext, Rect;
import 'package:message_media/message_media.dart';

/// What the user does to the messages of the open chat: the menu of a
/// message, the actions on the selected ones, and what a tap in a body means.
final class ChatSession$Commands {
  /// The commands over the groups they act on. [offersLogs] is whether the
  /// menu of one message opens its Logs.
  ChatSession$Commands(
    TeardownStack teardowns, {
    required OpenedChat chat,
    required Dependencies dependencies,
    required ChatSession$Feedback feedback,
    required ChatSession$Rights rights,
    required ChatSession$Messages messages,
    required ChatSession$Files files,
    required ChatSession$Media media,
    required ChatSession$Composer composer,
    required ChatSession$Bodies bodies,
    required ChatSelectionController selection,
    required ChatSurfaces surfaces,
    required bool offersLogs,
  }) : _chat = chat,
       _dependencies = dependencies,
       _feedback = feedback,
       _rights = rights,
       _messages = messages,
       _files = files,
       _media = media,
       _composer = composer,
       _bodies = bodies,
       _selection = selection,
       _surfaces = surfaces {
    menu = _makeMenu(offersLogs: offersLogs);
    selectionActions = teardowns.own(
      ChatSelectionActions(
        l10n: () => feedback.l10n,
        selection: selection,
        onSelectText: _selectText,
        onCopy: copySelected,
        canCopy: rights.protection.canCopy,
        onEdit: _editSelected,
        canEdit: canEdit,
        onDelete: () => _delete(selection.selectedIds),
        saveEntryOf: files.saves.selectionEntryOf,
        // A started save ends the selection, as a delete does.
        onSave: (entry) {
          if (files.saves.saveSelection(selection.selectedIds, entry) != null) {
            selection.clear();
          }
        },
      ),
      (actions) => actions.dispose(),
    );
  }

  final OpenedChat _chat;
  final Dependencies _dependencies;
  final ChatSession$Feedback _feedback;
  final ChatSession$Rights _rights;
  final ChatSession$Messages _messages;
  final ChatSession$Files _files;
  final ChatSession$Media _media;
  final ChatSession$Composer _composer;
  final ChatSession$Bodies _bodies;
  final ChatSelectionController _selection;
  final ChatSurfaces _surfaces;

  /// The menu of a message.
  late final MessageMenu menu;

  /// The actions on the selected messages, for the header.
  late final ChatSelectionActions selectionActions;

  // --- The menu of a message -------------------------------------------------

  MessageMenu _makeMenu({required bool offersLogs}) {
    final source = _chat.source;
    final outbox = _chat.outbox.binding;
    final describe = _dependencies.describe;
    return MessageMenu(
      dataSource: source,
      clipboard: _dependencies.clipboard,
      selection: _selection,
      canEdit: canEdit,
      actions: MessageMenuActions(
        onDelete: (messageId) => _delete([messageId]),
        onDeleteSelected: _delete,
        onEdit: _beginEdit,
        onCopy: (text) => _showCopied(ChatCopyKind.messages, text),
        onCopySelected: (text) => _showCopied(ChatCopyKind.textSelection, text),
        onCopyLink: (text) => _showCopied(ChatCopyKind.link, text),
        onCopyCode: (text) => _showCopied(ChatCopyKind.code, text),
        onEmojiPacks: (packs) => unawaited(_composer.openEmojiPacks(packs)),
        onViewPack: _openPackOf,
        onLibraryEdit: (edit) =>
            _feedback.showLibraryEdit(_dependencies.libraryShown.apply(edit)),
        onNotBuilt: _feedback.showNotBuilt,
        onMessageLogs: offersLogs ? _openLogs : null,
        onMediaAction: _media.actOn,
        onMediaSave: (messageId, items, entry) => _files.saves.save(
          messageId,
          items,
          entry,
          source: items.length > 1 ? ChatSaveSource.album : ChatSaveSource.menu,
        ),
        onRetry: (messageId) => unawaited(_messages.delivery.retry(messageId)),
        onDeleteUnsent: outbox.deleteOutgoingAt,
        onCancelSending: (messageId, item) =>
            outbox.cancelItemAt(messageId, item.id),
        onCancelEditing: outbox.cancelEditAt,
        onForwardItem: (_, _) => _feedback.showNotBuilt(NotBuilt.forward),
        onDeleteItem: _messages.deleteItem,
        onDenied: (actionId, messageId) =>
            _rights.protection.reportDenied(switch (actionId) {
              MessageMenuActionId.forward => CapabilityAction.forward,
              MessageMenuActionId.saveGif => CapabilityAction.save,
              _ => CapabilityAction.copy,
            }, messageId),
      ),
      protectionOf: _rights.protection.flagsOfAll,
      writeAccess: () => _rights.host.value.writeAccess,
      delivery: _messages.delivery,
      mediaOf: (id) => source.getMessage(id)?.media ?? const [],
      itemActionsOf: _menuItemActionsOf,
      saveEntryOf: _files.saves.entryFor,
      cardMediaOf: (id) => _cardMediaOf(source.getMessage(id)),
      linkPreviewUrlOf: (id) => _linkPreviewUrlOf(source.getMessage(id)),
      contentOf: (id) => switch (source.getMessage(id)?.text) {
        final text? => _menuContentOf(text),
        null => null,
      },
      emojiPacks: MessageEmojiPacks(
        of: (id) => switch (source.getMessage(id)?.text) {
          final text? => ChatPackTargets.emojiPacksOf(text, describe),
          null => const [],
        },
        source: _dependencies.packs,
      ),
    );
  }

  /// Opens the menu of [request]'s message at [context], for a primary tap
  /// and a secondary click (the request's gesture): the menu's policy says
  /// which of them open it on the running platform
  /// (`MessageMenuPolicy.outcomeOf`).
  Future<void> presentMenu(
    BuildContext context,
    ChatMessageMenuRequest request,
  ) async {
    // One menu at a time: a burst of taps on the error badge opens it once.
    if (_feedback.isClosed || menu.isPresenting) return;
    if (!menu.opensOn(context, request)) return;
    if (request.partId case FailedBadgePart(:final pointerKind)) {
      ChatDiagnostics.current.emit(
        ChatEventLevel.debug,
        ChatEventCategory.outbox,
        OutgoingRowOp.badgeMenuOpened,
        correlation: ChatCorrelation(
          chatId: _chat.chatId,
          clientMessageId: _chat.outbox.binding.clientMessageIdAt(
            request.messageId,
          ),
          scrollId: '${request.messageId}',
        ),
        fields: () => {'pointer': pointerKind.name},
      );
    }
    await menu.present(context, request);
  }

  /// Whether a long press on [request]'s message is the menu's, where the
  /// platform says so (a failed message); false when it is the viewport's
  /// selection.
  bool takesLongPress(BuildContext context, ChatMessageMenuRequest request) {
    if (_feedback.isClosed) return false;
    if (menu.isPresenting) return true;
    return menu.takesLongPress(context, request);
  }

  /// Opens the options of the item [part] names in the message [messageId]:
  /// the per-item rows over the item's [rect].
  void openItemMenu(
    BuildContext context,
    int messageId,
    MediaHitPart part,
    Rect rect,
  ) {
    if (_feedback.isClosed) return;
    unawaited(menu.presentItem(context, messageId, part, rect));
  }

  // The per-item rows the message menu offers on [item]: what protection
  // allows, and on a file only the rows of the platform's table
  // (`AppPlatformPolicy.fileRowActions`) that have a file to act on.
  Set<MediaItemAction> _menuItemActionsOf(int messageId, MediaItem item) =>
      MessageMenuMediaRows.offeredOf(
        item,
        _rights.itemActionsOf(messageId, item),
        fileRows: AppPlatformPolicy.current().fileRowActions,
        canShare: _files.actions.canShare,
        canReveal: _files.actions.canReveal(item),
      );

  // The sticker or GIF a message body is, for the message menu's rows.
  MessageMenuContent? _menuContentOf(String body) {
    final key = StickerMessageBody.keyOf(body);
    if (key == null) return null;
    final library = _dependencies.library;
    return switch (_dependencies.describe(key)) {
      ContentDescriptor(semanticKind: SemanticKind.sticker, :final pack) =>
        MessageMenuContent.sticker(
          key: key,
          pack: pack,
          packInstalled:
              pack != null &&
              library.installStateOf(pack) == PackInstallState.installed,
          favourite: library.favouriteStickers.value.contains(key),
        ),
      ContentDescriptor(semanticKind: SemanticKind.gif) =>
        MessageMenuContent.gif(key: key),
      _ => null,
    };
  }

  // The address of [message]'s link preview card: the page's, else the
  // sender's options'.
  static Uri? _linkPreviewUrlOf(IChatMessage? message) => switch (message) {
    UserChatMessage(:final payload) => switch (LinkPreviewWire.readLinkPreview(
      payload,
    )) {
      final preview? => preview.page?.url ?? preview.options.url,
      null => null,
    },
    _ => null,
  };

  // The media item of [message]'s link preview card, as the card's layout
  // names it, or null when the card shows none (or the message carries no
  // page: a page the receiver looked up is not here).
  static MediaItem? _cardMediaOf(IChatMessage? message) => switch (message) {
    UserChatMessage(:final id, :final payload) =>
      switch (LinkPreviewWire.readLinkPreview(payload)?.page) {
        final page? => switch (LinkPreviewMediaSizeRule.mediaOf(page)) {
          (:final descriptor, :final slot) => MediaItem(
            id: MediaItemId.linkPreviewOf('$id', slot: slot),
            descriptor: descriptor,
            kind: slot == LinkPreviewMediaSlot.photo
                ? MediaItemKind.photo
                : null,
          ),
          null => null,
        },
        null => null,
      },
    _ => null,
  };

  // Opens the Logs screen on the events of the message [messageId]. An
  // outgoing message's records follow its client message id, which stays the
  // same while its row moves.
  void _openLogs(int messageId) => _surfaces.openLogs(switch (_chat
      .outbox
      .binding
      .clientMessageIdAt(messageId)) {
    final clientMessageId? => JournalFilter.ofOutgoing(clientMessageId),
    null => JournalFilter.ofMessage('$messageId'),
  }, capabilities: _rights.host.capabilities);

  // --- The selected messages -------------------------------------------------

  /// Copies what is selected, the text or the messages, and says so.
  void copySelected() {
    if (_selection.isTextSelectionActive) {
      unawaited(_selection.copyTextSelection());
      return;
    }
    // A protected member refuses the copy; the facade reports it.
    if (_selection.refusesCopy(_selection.selectedIds)) return;
    final copied = ChatMessagesCopyFormat.forPolicy(
      _selection.selectionPolicy,
    ).compose(ChatCopiedMessage.of(_selection.selectedIds, _chat.source));
    if (copied.isEmpty) return;
    unawaited(_dependencies.clipboard.write(copied));
    ChatCopyFeedback.endSelection(_selection);
    _showCopied(ChatCopyKind.messages, copied.plain);
  }

  /// Whether the message [messageId] may be edited: not a sticker or a GIF.
  bool canEdit(int messageId) {
    final message = _chat.source.getMessage(messageId);
    if (message == null) return false;
    final delivery = _messages.delivery;
    return MessageEditability.canEdit(
      message,
      delivery: switch (delivery) {
        _ when delivery.isFailed(messageId) => MessageMenuDelivery.failed,
        _ when delivery.isSending(messageId) => MessageMenuDelivery.sending,
        _ => MessageMenuDelivery.sent,
      },
    );
  }

  void _beginEdit(int messageId) {
    if (!canEdit(messageId)) return;
    final message = _chat.source.getMessage(messageId);
    final content = message?.text;
    if (message == null || content == null) return;
    _selection.clear();
    _composer.input.beginEdit(
      messageId,
      content,
      caption: MessageEditability.editsCaption(message),
    );
  }

  void _editSelected() {
    if (_selection.count != 1) return;
    _beginEdit(_selection.selectedIds.first);
  }

  void _selectText() {
    if (_selection.count != 1) return;
    _selection.enterTextSelection(_selection.selectedIds.first);
  }

  void _delete(Iterable<int> ids) {
    _messages.delete(ids);
    _selection.clear();
  }

  // --- A tap in a message ----------------------------------------------------

  /// What the user did in the viewport, and what it means here.
  void onInteraction(ChatSelectionInteraction interaction) {
    final l10n = _feedback.l10n;
    switch (interaction) {
      case ChatCopyRefused():
        _rights.protection.reportRefused(interaction);
      case ChatCopied(:final text, :final origin, :final gesture):
        if (gesture == ChatInlineGesture.longPress) {
          HapticFeedback.lightImpact();
        }
        _showCopied(switch (origin) {
          ChatCopyOrigin.textSelection => ChatCopyKind.textSelection,
          ChatCopyOrigin.messageSelection => ChatCopyKind.messages,
          ChatCopyOrigin.codeTap => ChatCopyKind.code,
        }, text);
      case ChatLinkActivated(:final title, :final url, :final gesture):
        switch (gesture) {
          case ChatInlineGesture.tap:
            _feedback.showLink(url);
          case ChatInlineGesture.longPress:
            _onLinkLongPress(title, url);
        }
      // The host decides what a mention means: a resolved one opens the user it
      // names; a username was only typed, so it is looked up by name first.
      case ChatResolvedMentionActivated(:final id, :final name):
        _feedback.showNotice(l10n.noticeUserProfileOf(name, id));
      case ChatUsernameMentionActivated(:final name):
        _feedback.showNotice(l10n.noticeResolvingUsername(name));
      case ChatHashtagActivated(:final tag):
        _feedback.showNotice(l10n.noticeSearchHashtag(tag));
      // A custom emoji in the text opens its pack's emoji sheet. A long press
      // is the message's.
      // The tapped emoji shows above the sheet.
      case ChatEmbedActivated(:final target, gesture: ChatInlineGesture.tap):
        _openPackOf(
          ChatPackTargets.ofEmbed(target, _dependencies.describe),
          previewEmoji: ContentKey.tryParse(target),
        );
      case ChatEmbedActivated(gesture: ChatInlineGesture.longPress):
        break;
      case ChatStickerActivated(:final content, :final gesture):
        // A tap on an emoji with an effect is a direct interaction, and the
        // body replays it. Otherwise a tap on a sticker or a custom emoji
        // opens its pack; a GIF or a sticker without a pack
        // opens nothing. A long press is message selection and the body's
        // own.
        if (!_bodies.takesInteraction(interaction) &&
            gesture == ChatInlineGesture.tap) {
          _openPackOf(
            ChatPackTargets.ofContent(content, _dependencies.describe),
          );
        }
      // A body part's activation is its body's own (the media cell); the demo
      // adds nothing on top.
      case ChatBodyPartActivated():
        break;
      case ChatCodeActivated(:final gesture):
        // Host-owned copy path only when [copyCodeOnClick] is false.
        if (gesture == ChatInlineGesture.longPress) {
          HapticFeedback.lightImpact();
        }
    }
  }

  void _onLinkLongPress(String title, String url) {
    if (_feedback.isClosed) return;
    HapticFeedback.lightImpact();
    _surfaces.openLinkActions(
      title: title,
      url: url,
      onOpen: () => _feedback.showLink(url),
      onCopied: (text) => _showCopied(ChatCopyKind.link, text),
    );
  }

  /// A tap on the avatar or the name of [sender].
  void openSender(String sender) =>
      _feedback.showNotice(_feedback.l10n.noticeUserProfile(sender));

  // A pack named by what was tapped in the chat, if any.
  void _openPackOf(PackId? id, {ContentKey? previewEmoji}) {
    if (id != null) {
      unawaited(_composer.openPack(id, previewEmoji: previewEmoji));
    }
  }

  void _showCopied(ChatCopyKind kind, String text) =>
      _feedback.showCopied(kind, text, policy: _selection.selectionPolicy);
}
